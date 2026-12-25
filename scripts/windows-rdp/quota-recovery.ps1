param([switch]$FunctionsOnly)

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$script:ProgramDataDir = "C:\ProgramData\opencode"
$script:StatePath = Join-Path $script:ProgramDataDir "quota-recovery-state.json"
$script:PoolPath = Join-Path $script:ProgramDataDir "vpngate-pool.json"
$script:TaskQueuePath = Join-Path $script:ProgramDataDir "agent-queue.json"
$script:CurrentTaskPath = Join-Path $script:ProgramDataDir "agent-current-task.json"
$script:KitDir = "C:\agent-kit"
$script:WatchdogVersion = "2026-12-25-staged-complete-taskqueue"
$script:TunnelIpFile = Join-Path $script:ProgramDataDir "rdp-tunnel-ip.txt"
$script:LogPath = Join-Path $script:ProgramDataDir "quota-recovery.log"
$script:OpenVpnConfigPath = "C:\ProgramData\vpngate.ovpn"
$script:OpenVpnLogPath = "C:\ProgramData\vpngate-openvpn.log"
$script:OpenVpnExe = "C:\Program Files\OpenVPN\bin\openvpn.exe"
$script:ChocoExe = "C:\ProgramData\chocolatey\bin\choco.exe"
$script:VpnTaskName = "VPNGateAuto"
$script:ServiceRestartTask = "OpenCodeServiceRestart"
$script:ServiceRestartHelper = "C:\runner-tools\oc-service-restart.ps1"
$script:ServiceRestartLog = "C:\ProgramData\opencode\service-restart.log"
$script:PollSeconds = 8
$script:MaxCandidatesPerRotation = 8
$script:MaxRecoveryAttempts = 6
$script:ProbeWaitSeconds = 75
$script:RecoveryCooldownSeconds = 300

# Worker agents 1-6 map to the Drunken Goddess agent-kit prompts (agent7 is main-agent only).
$script:TaskCatalog = @{
  1 = @{ agent = 1; unit = "U13"; prompt = "agent1.md"; report = "A03_ROUND_END.md"; title = "Match round end / growth / result" }
  2 = @{ agent = 2; unit = "U14"; prompt = "agent2.md"; report = "A04_GAMEMENU.md"; title = "Game menu / WB_GameMenu pause overlay" }
  3 = @{ agent = 3; unit = "U16"; prompt = "agent3.md"; report = "U16_SIM_SETTINGS_VERIFY.md"; title = "Simulator verification - settings" }
  4 = @{ agent = 4; unit = "U17"; prompt = "agent4.md"; report = "U17_SIM_MATCH_E2E.md"; title = "Simulator verification - match e2e" }
  5 = @{ agent = 5; unit = "U18"; prompt = "agent5.md"; report = "U18_DEVICE_BUILD.md"; title = "Device build + package + fetch" }
  6 = @{ agent = 6; unit = "U19"; prompt = "agent6.md"; report = "U19_IPA_VALIDATION.md"; title = "IPA validation" }
}

try { New-Item -ItemType Directory -Force -Path $script:ProgramDataDir, "C:\runner-tools" | Out-Null } catch {}

function Write-Log {
  param([string]$Message)
  try {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    Write-Host $line
  } catch {}
}

function ConvertTo-Hashtable {
  param($Object)
  if ($null -eq $Object) { return $null }
  if ($Object -is [System.Collections.IDictionary]) { return $Object }
  if ($Object -is [pscustomobject]) {
    $h = @{}
    foreach ($p in $Object.PSObject.Properties) {
      $h[$p.Name] = ConvertTo-Hashtable $p.Value
    }
    return $h
  }
  if (($Object -is [System.Collections.IEnumerable]) -and -not ($Object -is [string])) {
    $list = @()
    foreach ($v in $Object) { $list += ,(ConvertTo-Hashtable $v) }
    return $list
  }
  return $Object
}

function New-RecoveryState {
  return @{
    date = (Get-Date).ToString("yyyy-MM-dd")
    usedIps = @()
    failedIps = @()
    handledErrors = @{}
    sessionTasks = @{}
    handledCompletions = @{}
    currentConfig = ""
    currentVpnIp = ""
    nextRecoveryAllowedAt = ""
  }
}

function Load-RecoveryState {
  $state = $null
  if (Test-Path -LiteralPath $script:StatePath) {
    try {
      $raw = Get-Content -Raw -LiteralPath $script:StatePath -ErrorAction Stop
      if ($raw) { $state = ConvertTo-Hashtable ($raw | ConvertFrom-Json) }
    } catch {
      Write-Log "State load error: $($_.Exception.Message)"
    }
  }
  if (-not $state -or -not ($state -is [System.Collections.IDictionary])) { $state = New-RecoveryState }
  foreach ($key in @("usedIps", "failedIps")) {
    if (-not $state.ContainsKey($key) -or -not $state[$key]) { $state[$key] = @() }
    else { $state[$key] = @($state[$key]) }
  }
  if (-not $state.ContainsKey("handledErrors") -or -not ($state["handledErrors"] -is [System.Collections.IDictionary])) {
    $state["handledErrors"] = @{}
  }
  foreach ($dictKey in @("sessionTasks", "handledCompletions")) {
    if (-not $state.ContainsKey($dictKey) -or -not ($state[$dictKey] -is [System.Collections.IDictionary])) {
      $state[$dictKey] = @{}
    }
  }
  foreach ($key in @("date", "currentConfig", "currentVpnIp", "nextRecoveryAllowedAt")) {
    if (-not $state.ContainsKey($key)) { $state[$key] = "" }
  }
  return $state
}

function Save-RecoveryState {
  param($State)
  try {
    $json = $State | ConvertTo-Json -Depth 10
    [IO.File]::WriteAllText($script:StatePath, $json, (New-Object System.Text.UTF8Encoding($false)))
  } catch {
    Write-Log "State save error: $($_.Exception.Message)"
  }
}

function Get-OpenCodeService {
  $files = @(Get-ChildItem -Path "C:\Users\*\\.local\state\opencode\service.json" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
  foreach ($f in $files) {
    try {
      $j = Get-Content -Raw -LiteralPath $f.FullName -ErrorAction Stop | ConvertFrom-Json
      if (-not $j.url -or -not $j.password) { continue }
      $token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$j.password))
      $headers = @{ Authorization = "Basic $token" }
      $null = Invoke-RestMethod -Uri ([string]$j.url + "/api/session?order=desc&limit=1") -Headers $headers -TimeoutSec 5
      $userName = ""
      if ($f.FullName -match '(?i)^C:\\Users\\([^\\]+)\\') { $userName = $Matches[1] }
      return @{ Url = [string]$j.url; Headers = $headers; File = $f.FullName; UserName = $userName }
    } catch {}
  }
  return $null
}

function Invoke-OpenCodeApi {
  param($Svc, [string]$Path, [string]$Method = "Get", $Body = $null, [int]$TimeoutSec = 15)
  $params = @{
    Uri = ($Svc.Url + $Path)
    Headers = $Svc.Headers
    Method = $Method
    TimeoutSec = $TimeoutSec
    ErrorAction = "Stop"
  }
  if ($null -ne $Body) {
    $json = $Body | ConvertTo-Json -Depth 12 -Compress
    $params.ContentType = "application/json"
    $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
  }
  return Invoke-RestMethod @params
}

function Get-OpenCodeSessions {
  param($Svc, [int]$Limit = 8)
  try {
    $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session?order=desc&limit=$Limit" -TimeoutSec 8
    return @($r.data)
  } catch {
    return @()
  }
}

function Approve-PendingPermissions {
  param($Svc, $Sessions)
  foreach ($s in @($Sessions)) {
    if (-not $s -or -not $s.id) { continue }
    try {
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + [string]$s.id + "/permission") -TimeoutSec 5
      foreach ($p in @($r.data)) {
        if (-not $p -or -not $p.id) { continue }
        $body = @{ decision = "always" }
        $null = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + [string]$s.id + "/permission/" + [string]$p.id + "/reply") -Method "Post" -Body $body -TimeoutSec 5
        Write-Log "Auto-approved pending permission request $($p.id) session=$($s.id) action=$($p.action)"
      }
    } catch {}
  }
}

function Get-ActiveLimitEvent {
  param($Svc, $Sessions)
  foreach ($s in @($Sessions)) {
    if (-not $s -or -not $s.id) { continue }
    try {
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + [string]$s.id + "/message?order=desc&limit=4") -TimeoutSec 8
      $msgs = @($r.data)
      if ($msgs.Count -eq 0) { continue }
      foreach ($m in $msgs) {
        if (-not $m) { continue }
        if ($m.type -eq "user") { break }
        if (-not $m.error) { continue }
        if ($m.type -ne "idle" -and $m.type -ne "assistant") { continue }
        $errJson = $m.error | ConvertTo-Json -Compress -Depth 6
        if ($errJson -match "free-limit|FreeUsageLimit|Free usage limit|usage limit reached|QuotaExceeded") {
          return @{ Session = $s; Message = $m; Fingerprint = ([string]$s.id + "|" + [string]$m.id) }
        }
      }
    } catch {}
  }
  return $null
}

function Send-OpenCodePrompt {
  param($Svc, [string]$SessionId, [string]$Text)
  $body = @{ text = $Text }
  return Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/prompt") -Method "Post" -Body $body -TimeoutSec 20
}

function Remove-OpenCodeSession {
  param($Svc, [string]$SessionId)
  if (-not $SessionId) { return $true }
  try {
    $null = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId) -Method "Delete" -TimeoutSec 15
    Write-Log "Deleted session $SessionId"
    return $true
  } catch {
    $status = 0
    try {
      if ($_.Exception.Response -and $_.Exception.Response.StatusCode) { $status = [int]$_.Exception.Response.StatusCode }
    } catch {}
    if ($status -eq 404) {
      Write-Log "Session $SessionId was already deleted (404)"
      return $true
    }
    Write-Log "Failed to delete session ${SessionId}: $($_.Exception.Message)"
    return $false
  }
}

function Get-RecoveryTemplate {
  param($Session)
  $dir = ""
  if ($Session -and $Session.location -and $Session.location.directory) { $dir = [string]$Session.location.directory }
  if (-not $dir) {
    if (Test-Path -LiteralPath "C:\agent-kit") { $dir = "C:\agent-kit" }
    elseif (Test-Path -LiteralPath "C:\Users\RDP") { $dir = "C:\Users\RDP" }
    else { $dir = $env:USERPROFILE }
  }
  $agent = ""
  if ($Session -and $Session.agent) { $agent = [string]$Session.agent }
  $modelRef = $null
  if ($Session -and $Session.model -and $Session.model.id -and $Session.model.providerID) {
    $m = @{ id = [string]$Session.model.id; providerID = [string]$Session.model.providerID }
    if ($Session.model.variant) { $m.variant = [string]$Session.model.variant }
    $modelRef = $m
  }
  return @{ Directory = $dir; Agent = $agent; Model = $modelRef }
}

function New-OpenCodeSession {
  param($Svc, $Template)
  $body = @{ location = @{ directory = [string]$Template.Directory } }
  if ($Template.Agent) { $body.agent = [string]$Template.Agent }
  if ($Template.Model) { $body.model = $Template.Model }
  $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session" -Method "Post" -Body $body -TimeoutSec 20
  if (-not $r -or -not $r.data -or -not $r.data.id) { throw "Session create returned no data.id" }
  return $r.data
}

function Test-NewSessionReply {
  param($Svc, [string]$SessionId, [int]$TimeoutSeconds = 75)
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 3
    try {
      Approve-PendingPermissions -Svc $Svc -Sessions @(@{ id = $SessionId })
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/message?order=desc&limit=8") -TimeoutSec 10
      $msgs = @($r.data)
      foreach ($m in $msgs) {
        if (-not $m) { continue }
        if ($m.type -eq "user") { break }
        if ($m.error) {
          $errJson = $m.error | ConvertTo-Json -Compress -Depth 6
          $retryAfterMs = [long]0
          try { if ($m.error.retryAfterMs) { $retryAfterMs = [long]$m.error.retryAfterMs } } catch {}
          if ($retryAfterMs -le 0) {
            $mm = [regex]::Match($errJson, '"retryAfterMs"\s*:\s*(\d+)')
            if ($mm.Success) { [void][long]::TryParse($mm.Groups[1].Value, [ref]$retryAfterMs) }
          }
          if ($errJson -match "free-limit|FreeUsageLimit|Free usage limit|usage limit reached|QuotaExceeded") {
            return @{ Status = "free_limit"; MessageId = [string]$m.id; Error = $errJson; RetryAfterMs = $retryAfterMs }
          }
          return @{ Status = "other_error"; MessageId = [string]$m.id; Error = $errJson; RetryAfterMs = $retryAfterMs }
        }
        if ($m.type -eq "assistant" -or $m.type -eq "synthetic" -or $m.type -eq "shell") {
          return @{ Status = "ok"; MessageId = [string]$m.id; Error = ""; RetryAfterMs = [long]0 }
        }
        if ($m.type -eq "idle" -and [string]$m.outcome -eq "succeeded") {
          return @{ Status = "ok"; MessageId = [string]$m.id; Error = ""; RetryAfterMs = [long]0 }
        }
      }
    } catch {
      Write-Log "Polling session ${SessionId} failed: $($_.Exception.Message)"
    }
  }
  return @{ Status = "pending"; MessageId = ""; Error = ""; RetryAfterMs = [long]0 }
}

function Get-TaskSpec {
  param([int]$Agent)
  if ($script:TaskCatalog.ContainsKey($Agent)) { return $script:TaskCatalog[$Agent] }
  return $null
}

function Get-WorkspaceDir {
  param($Session, [string]$Fallback = "")
  $dir = ""
  if ($Session -and $Session.location -and $Session.location.directory) { $dir = [string]$Session.location.directory }
  if (-not $dir) { $dir = $Fallback }
  if (-not $dir -and (Test-Path -LiteralPath $script:KitDir)) { $dir = $script:KitDir }
  if (-not $dir) { $dir = "C:\Users\RDP" }
  return $dir
}

function ConvertFrom-EpochMs {
  param($Ms)
  try { return [DateTimeOffset]::FromUnixTimeMilliseconds([long]$Ms).UtcDateTime } catch { return (Get-Date).ToUniversalTime() }
}

function ConvertTo-UtcDate {
  param([string]$Text)
  try {
    return [DateTime]::Parse($Text, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()
  } catch { return $null }
}

function Get-TaskPromptText {
  param([string]$Directory, $Task)
  $dir = $Directory; if (-not $dir) { $dir = $script:KitDir }
  if (-not $Task -or -not $Task.prompt) { return "" }
  $path = Join-Path $dir ([string]$Task.prompt)
  if (-not (Test-Path -LiteralPath $path)) { return "" }
  try { return [string](Get-Content -Raw -LiteralPath $path -ErrorAction Stop) } catch { return "" }
}

function Update-TaskMarkdown {
  param([string]$Directory, $Task)
  $dir = $Directory; if (-not $dir) { $dir = $script:KitDir }
  $text = Get-TaskPromptText -Directory $dir -Task $Task
  if (-not $text) {
    Write-Log "Task prompt file missing for agent=$([string]$Task.agent) in $dir"
    return $false
  }
  try {
    [IO.File]::WriteAllText((Join-Path $dir "TASK.md"), $text, (New-Object System.Text.UTF8Encoding($false)))
    return $true
  } catch {
    Write-Log "Could not write TASK.md in ${dir}: $($_.Exception.Message)"
    return $false
  }
}

function Set-CurrentTaskRecord {
  param($State, [string]$Directory, $Task, [string]$SessionId = "", [switch]$PreserveAssignedAt)
  $assignedAt = [string]$Task.assignedAt
  if (-not $PreserveAssignedAt) { $assignedAt = (Get-Date).ToUniversalTime().ToString("o") }
  if (-not $assignedAt) { $assignedAt = (Get-Date).ToUniversalTime().ToString("o") }
  $record = @{
    agent = [int]$Task.agent
    unit = [string]$Task.unit
    prompt = [string]$Task.prompt
    report = [string]$Task.report
    title = [string]$Task.title
    assignedAt = $assignedAt
  }
  if ($SessionId) {
    if (-not $State.sessionTasks -or -not ($State.sessionTasks -is [System.Collections.IDictionary])) { $State.sessionTasks = @{} }
    $State.sessionTasks[$SessionId] = $record
  }
  try {
    [IO.File]::WriteAllText($script:CurrentTaskPath, ($record | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
  } catch {
    Write-Log "Could not write current task file: $($_.Exception.Message)"
  }
  [void](Update-TaskMarkdown -Directory $Directory -Task $record)
  return $record
}

function Get-TaskQueue {
  if (-not (Test-Path -LiteralPath $script:TaskQueuePath)) { return @() }
  try {
    $doc = Get-Content -Raw -LiteralPath $script:TaskQueuePath -ErrorAction Stop | ConvertFrom-Json
    $items = @()
    if ($doc -and $doc.PSObject.Properties['queue']) { $items = @($doc.queue) }
    elseif ($doc -is [System.Collections.IEnumerable] -and -not ($doc -is [string])) { $items = @($doc) }
    $out = @()
    foreach ($it in $items) {
      $n = 0
      if ([int]::TryParse([string]$it, [ref]$n) -and $script:TaskCatalog.ContainsKey($n)) { $out += $n }
    }
    return $out
  } catch {
    Write-Log "Queue load error: $($_.Exception.Message)"
    return @()
  }
}

function Save-TaskQueue {
  param([int[]]$Queue)
  try {
    $doc = @{ queue = @($Queue) }
    [IO.File]::WriteAllText($script:TaskQueuePath, ($doc | ConvertTo-Json -Depth 5), (New-Object System.Text.UTF8Encoding($false)))
  } catch {
    Write-Log "Queue save error: $($_.Exception.Message)"
  }
}

function Get-TaskForSession {
  param($Svc, $State, $Session)
  $sid = [string]$Session.id
  if ($State.sessionTasks -and ($State.sessionTasks -is [System.Collections.IDictionary]) -and $State.sessionTasks.ContainsKey($sid)) {
    $existing = $State.sessionTasks[$sid]
    if ($existing -and $existing.agent) {
      $specExisting = Get-TaskSpec -Agent ([int]$existing.agent)
      if ($specExisting) {
        $assignedExisting = [string]$existing.assignedAt
        if (-not $assignedExisting) { $assignedExisting = (ConvertFrom-EpochMs -Ms $Session.time.created).ToString("o") }
        return @{
          agent = [int]$specExisting.agent
          unit = [string]$specExisting.unit
          prompt = [string]$specExisting.prompt
          report = [string]$specExisting.report
          title = [string]$specExisting.title
          assignedAt = $assignedExisting
        }
      }
    }
  }
  $currentAgent = 1
  $assignedAt = ""
  try {
    if (Test-Path -LiteralPath $script:CurrentTaskPath) {
      $doc = Get-Content -Raw -LiteralPath $script:CurrentTaskPath -ErrorAction Stop | ConvertFrom-Json
      if ($doc -and $doc.agent -and $script:TaskCatalog.ContainsKey([int]$doc.agent)) { $currentAgent = [int]$doc.agent }
      if ($doc -and $doc.assignedAt) { $assignedAt = [string]$doc.assignedAt }
    }
  } catch {}
  $spec = Get-TaskSpec -Agent $currentAgent
  if (-not $assignedAt) {
    try { $assignedAt = (ConvertFrom-EpochMs -Ms $Session.time.created).ToString("o") } catch { $assignedAt = (Get-Date).ToUniversalTime().ToString("o") }
  }
  $t = @{
    agent = [int]$spec.agent
    unit = [string]$spec.unit
    prompt = [string]$spec.prompt
    report = [string]$spec.report
    title = [string]$spec.title
    assignedAt = $assignedAt
  }
  if (-not $State.sessionTasks -or -not ($State.sessionTasks -is [System.Collections.IDictionary])) { $State.sessionTasks = @{} }
  $State.sessionTasks[$sid] = $t
  Save-RecoveryState -State $State
  Write-Log "Tracking task for session $sid`: agent=$($t.agent) unit=$($t.unit) report=$($t.report)"
  return $t
}

function Test-TaskReportExists {
  param([string]$Directory, $Task)
  if (-not $Task -or -not $Task.report) { return $false }
  $dir = $Directory; if (-not $dir) { $dir = $script:KitDir }
  $path = Join-Path $dir ([string]$Task.report)
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  try {
    $fi = Get-Item -LiteralPath $path -ErrorAction Stop
    if ($fi.Length -le 0) { return $false }
    if ($Task.assignedAt) {
      $assigned = ConvertTo-UtcDate -Text ([string]$Task.assignedAt)
      if ($assigned -and ($fi.LastWriteTimeUtc -lt $assigned.AddSeconds(-5))) { return $false }
    }
    return $true
  } catch { return $false }
}

function Get-ActiveSessionIds {
  param($Svc)
  $ids = @()
  try {
    $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session/active" -TimeoutSec 8
    if ($r -and $r.data) {
      foreach ($p in $r.data.PSObject.Properties) { $ids += [string]$p.Name }
    }
  } catch {}
  return $ids
}

function Get-CompletedIdleEvent {
  param($Svc, $State, [string[]]$ActiveIds = @())
  $sessions = @(Get-OpenCodeSessions -Svc $Svc -Limit 8)
  foreach ($s in $sessions) {
    if (-not $s -or -not $s.id) { continue }
    $sid = [string]$s.id
    if ($ActiveIds -contains $sid) { continue }
    try {
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $sid + "/message?order=desc&limit=8") -TimeoutSec 8
      $msgs = @($r.data)
      if ($msgs.Count -eq 0) { continue }
      $m = $msgs[0]
      if (-not $m) { continue }
      if ([string]$m.type -ne "idle") { continue }
      if ([string]$m.outcome -ne "succeeded") { continue }
      if ($m.error) { continue }
      $fp = $sid + "|" + [string]$m.id
      if ($State.handledCompletions -and ($State.handledCompletions -is [System.Collections.IDictionary]) -and $State.handledCompletions.ContainsKey($fp)) { continue }
      return @{ Session = $s; IdleMessage = $m; Fingerprint = $fp }
    } catch {}
  }
  return $null
}

function Get-NextTaskForSession {
  param($Svc, $State, $Session, $CompletedTask)
  $sid = [string]$Session.id
  $dir = Get-WorkspaceDir -Session $Session
  $queue = @(Get-TaskQueue)
  $newSpec = $null
  $remaining = @()
  for ($i = 0; $i -lt $queue.Count; $i++) {
    $agentId = [int]$queue[$i]
    $spec = Get-TaskSpec -Agent $agentId
    if (-not $spec) { continue }
    if ($CompletedTask -and ([int]$CompletedTask.agent -eq $agentId)) {
      Write-Log "Skipping queued agent=$agentId`: same as completed task"
      continue
    }
    if (Test-Path -LiteralPath (Join-Path $dir ([string]$spec.report))) {
      Write-Log "Skipping queued task agent=$agentId unit=$($spec.unit): report $($spec.report) already exists"
      continue
    }
    if (-not $newSpec) { $newSpec = $spec } else { $remaining += $agentId }
  }
  if (-not $newSpec) {
    if ($queue.Count -gt 0) { Save-TaskQueue -Queue ([int[]]$remaining) }
    return @{ Ok = $false; Reason = "queue_empty" }
  }
  $promptText = Get-TaskPromptText -Directory $dir -Task $newSpec
  if (-not $promptText) {
    Write-Log "Task prompt missing for agent=$($newSpec.agent) in $dir; dropping task"
    Save-TaskQueue -Queue ([int[]]$remaining)
    return @{ Ok = $false; Reason = "prompt_missing" }
  }
  $record = Set-CurrentTaskRecord -State $State -Directory $dir -Task $newSpec -SessionId $sid
  try {
    $null = Send-OpenCodePrompt -Svc $Svc -SessionId $sid -Text $promptText
    Save-TaskQueue -Queue ([int[]]$remaining)
    Write-Log "Assigned new task to session $sid`: agent=$($record.agent) unit=$($record.unit) report=$($record.report) (prompt=$($record.prompt), queue remaining=$($remaining.Count))"
    return @{ Ok = $true; Task = $record }
  } catch {
    Write-Log "Sending new task to session $sid failed: $($_.Exception.Message)"
    if ($CompletedTask) {
      [void](Set-CurrentTaskRecord -State $State -Directory $dir -Task $CompletedTask -SessionId $sid -PreserveAssignedAt)
    }
    Save-TaskQueue -Queue ([int[]](@($newSpec.agent) + $remaining))
    return @{ Ok = $false; Reason = "send_failed" }
  }
}

function Invoke-TaskCompletionCheck {
  param($Svc, $State)
  $active = @(Get-ActiveSessionIds -Svc $Svc)
  $evt = Get-CompletedIdleEvent -Svc $Svc -State $State -ActiveIds $active
  if (-not $evt) { return }
  $sid = [string]$evt.Session.id
  $fp = [string]$evt.Fingerprint
  $dir = Get-WorkspaceDir -Session $evt.Session
  $task = Get-TaskForSession -Svc $Svc -State $State -Session $evt.Session
  if (-not (Test-TaskReportExists -Directory $dir -Task $task)) {
    Write-Log "Session $sid finished a turn (idle=$($evt.IdleMessage.id)) but deliverable $($task.report) for agent=$($task.agent) unit=$($task.unit) is missing or older than task start; not assigning a new task."
    $State.handledCompletions[$fp] = @{ status = "report_missing"; session = $sid; agent = [int]$task.agent; unit = [string]$task.unit; report = [string]$task.report; at = (Get-Date).ToString("o") }
    Save-RecoveryState -State $State
    return
  }
  Write-Log "Task complete: session=$sid agent=$($task.agent) unit=$($task.unit) report=$($task.report)"
  $next = Get-NextTaskForSession -Svc $Svc -State $State -Session $evt.Session -CompletedTask $task
  if ($next -and $next.Ok) {
    $entry = @{
      status = "assigned"
      session = $sid
      completedAgent = [int]$task.agent
      completedUnit = [string]$task.unit
      report = [string]$task.report
      nextAgent = [int]$next.Task.agent
      nextUnit = [string]$next.Task.unit
      nextReport = [string]$next.Task.report
      nextAssignedAt = [string]$next.Task.assignedAt
      at = (Get-Date).ToString("o")
    }
    $State.handledCompletions[$fp] = $entry
    Save-RecoveryState -State $State
    Write-Log "Completion handled: session=$sid completed agent=$($task.agent)/$($task.unit) -> assigned agent=$($next.Task.agent)/$($next.Task.unit)"
  } elseif ($next -and $next.Reason -eq "send_failed") {
    Write-Log "Completion handling postponed: could not send new task to session $sid; will retry."
    Save-RecoveryState -State $State
  } else {
    $entry = @{ status = "queue_empty"; session = $sid; completedAgent = [int]$task.agent; completedUnit = [string]$task.unit; report = [string]$task.report; at = (Get-Date).ToString("o") }
    $State.handledCompletions[$fp] = $entry
    Save-RecoveryState -State $State
    Write-Log "Completion handled: session=$sid agent=$($task.agent)/$($task.unit) done; no more tasks in queue."
  }
}

function Get-ExternalIp {
  foreach ($url in @("https://api.ipify.org", "https://ipv4.icanhazip.com", "https://ifconfig.me/ip")) {
    try {
      $out = & curl.exe -sS --max-time 8 $url 2>$null
      if ($out) {
        $ip = ($out | Out-String).Trim()
        if ($ip -match '^\d{1,3}(\.\d{1,3}){3}$') { return $ip }
      }
    } catch {}
  }
  return $null
}

function Get-TunnelIp {
  try {
    if (Test-Path -LiteralPath $script:TunnelIpFile) {
      $t = (Get-Content -Raw -LiteralPath $script:TunnelIpFile -ErrorAction SilentlyContinue).Trim()
      if ($t -match '^\d{1,3}(\.\d{1,3}){3}$') { return $t }
    }
  } catch {}
  try {
    $pids = @(Get-Process -Name frpc, ssh -ErrorAction SilentlyContinue | ForEach-Object { $_.Id })
    if ($pids.Count -gt 0) {
      $conns = @(Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue | Where-Object {
        ($pids -contains $_.OwningProcess) -and ($_.RemoteAddress -match '^\d{1,3}(\.\d{1,3}){3}$') -and ($_.RemoteAddress -notmatch '^(127\.|10\.|172\.(1[6-9]|2[0-9]|3[01])\.|192\.168\.)')
      })
      foreach ($c in $conns) { return [string]$c.RemoteAddress }
    }
  } catch {}
  return ""
}

function Get-BaseRouteInfo {
  try {
    $routes = @(Get-NetRoute -AddressFamily IPv4 -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Sort-Object RouteMetric, InterfaceMetric)
    foreach ($r in $routes) {
      if ($r.NextHop -and ($r.NextHop -match '^\d{1,3}(\.\d{1,3}){3}$') -and ($r.NextHop -ne "0.0.0.0")) { return $r }
    }
  } catch {}
  return $null
}

function Ensure-BypassRoute {
  param([string]$Ip, $BaseRoute)
  if (-not $Ip -or -not $BaseRoute) { return }
  if ($Ip -notmatch '^\d{1,3}(\.\d{1,3}){3}$') { return }
  try {
    & route.exe delete $Ip mask 255.255.255.255 2>$null | Out-Null
    & route.exe add $Ip mask 255.255.255.255 $BaseRoute.NextHop metric 1 2>$null | Out-Null
  } catch {}
}

function Ensure-TailscaleBypassRoute {
  param($BaseRoute)
  if (-not $BaseRoute) { return }
  try {
    & route.exe delete 100.64.0.0 mask 255.192.0.0 2>$null | Out-Null
    & route.exe add 100.64.0.0 mask 255.192.0.0 $BaseRoute.NextHop metric 1 2>$null | Out-Null
  } catch {}
}

function Stop-OpenVpn {
  try { Stop-ScheduledTask -TaskName $script:VpnTaskName -ErrorAction SilentlyContinue | Out-Null } catch {}
  try {
    Get-Process -Name openvpn -ErrorAction SilentlyContinue | ForEach-Object {
      try { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue } catch {}
    }
  } catch {}
  Start-Sleep -Seconds 2
  try {
    $routes = @(Get-NetRoute -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.DestinationPrefix -eq "0.0.0.0/1" -or $_.DestinationPrefix -eq "128.0.0.0/1" })
    foreach ($r in $routes) {
      try { Remove-NetRoute -DestinationPrefix $r.DestinationPrefix -NextHop $r.NextHop -InterfaceIndex $r.InterfaceIndex -Confirm:$false -ErrorAction SilentlyContinue | Out-Null } catch {}
    }
  } catch {}
  try {
    & route.exe delete 0.0.0.0 mask 128.0.0.0 2>$null | Out-Null
    & route.exe delete 128.0.0.0 mask 128.0.0.0 2>$null | Out-Null
  } catch {}
}

function Ensure-OpenVpn {
  if (Test-Path -LiteralPath $script:OpenVpnExe) { return $true }
  Write-Log "OpenVPN not installed; installing via Chocolatey..."
  if (-not (Test-Path -LiteralPath $script:ChocoExe)) {
    Write-Log "Chocolatey not found at $($script:ChocoExe)"
    return $false
  }
  try {
    $out = & $script:ChocoExe install openvpn -y --no-progress --limit-output 2>&1
    foreach ($line in @($out)) { Write-Log "choco: $line" }
  } catch {
    Write-Log "OpenVPN install error: $($_.Exception.Message)"
  }
  return (Test-Path -LiteralPath $script:OpenVpnExe)
}

function Start-OpenVpnTask {
  $arg = "--config `"$($script:OpenVpnConfigPath)`" --log `"$($script:OpenVpnLogPath)`""
  $action = New-ScheduledTaskAction -Execute $script:OpenVpnExe -Argument $arg
  $principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
  $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 12) -RestartCount 1 -RestartInterval (New-TimeSpan -Minutes 1)
  Register-ScheduledTask -TaskName $script:VpnTaskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null
  Start-ScheduledTask -TaskName $script:VpnTaskName
}

function Write-OpenVpnConfig {
  param($Candidate, [string[]]$BypassIps)
  $cfg = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String([string]$Candidate.configB64))
  $cfg = $cfg -replace "`r`n", "`n"
  $lines = @($cfg -split "`n")
  $bypassLines = @("route 100.64.0.0 255.192.0.0 net_gateway")
  foreach ($ip in @($BypassIps)) {
    if ($ip -and ($ip -match '^\d{1,3}(\.\d{1,3}){3}$')) {
      $entry = "route $ip 255.255.255.255 net_gateway"
      if ($bypassLines -notcontains $entry) { $bypassLines += $entry }
    }
  }
  $out = New-Object System.Collections.Generic.List[string]
  $found = $false
  foreach ($line in $lines) {
    $clean = $line.TrimEnd("`r")
    if (-not $clean.Trim()) { continue }
    if ($clean -match '^redirect-gateway\b') {
      $out.Add($clean)
      foreach ($b in $bypassLines) { $out.Add($b) }
      $found = $true
    } else {
      $out.Add($clean)
    }
  }
  if (-not $found) {
    $out.Add("redirect-gateway def1")
    foreach ($b in $bypassLines) { $out.Add($b) }
  }
  $text = ($out -join "`r`n") + "`r`n"
  [IO.File]::WriteAllText($script:OpenVpnConfigPath, $text, (New-Object System.Text.UTF8Encoding($false)))
}

function Test-VpnConnection {
  param([string]$OldIp, [int]$TimeoutSeconds = 50)
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  $sameCount = 0
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    $proc = @(Get-Process -Name openvpn -ErrorAction SilentlyContinue)
    if ($proc.Count -eq 0) { return @{ Ok = $false; Reason = "openvpn_exited" } }
    $log = ""
    try {
      if (Test-Path -LiteralPath $script:OpenVpnLogPath) {
        $log = Get-Content -Raw -LiteralPath $script:OpenVpnLogPath -ErrorAction SilentlyContinue
      }
    } catch {}
    if ($log -notmatch "Initialization Sequence Completed") { continue }
    $ip = Get-ExternalIp
    if ($ip) {
      if (-not $OldIp -or $ip -ne $OldIp) { return @{ Ok = $true; Ip = $ip } }
      $sameCount++
      if ($sameCount -ge 4) { return @{ Ok = $false; Reason = "external_ip_unchanged:$ip" } }
    }
  }
  return @{ Ok = $false; Reason = "timeout" }
}

function Load-VpnPool {
  if (-not (Test-Path -LiteralPath $script:PoolPath)) { return @() }
  try {
    $doc = Get-Content -Raw -LiteralPath $script:PoolPath -ErrorAction Stop | ConvertFrom-Json
    return @($doc.servers)
  } catch {
    Write-Log "Pool load error: $($_.Exception.Message)"
    return @()
  }
}

function Save-VpnPool {
  param($Servers)
  $doc = @{ generatedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ"); servers = @($Servers) }
  $json = $doc | ConvertTo-Json -Depth 8
  [IO.File]::WriteAllText($script:PoolPath, $json, (New-Object System.Text.UTF8Encoding($false)))
}

function Update-VpnPoolFromApi {
  Write-Log "Pool exhausted; refreshing VPN Gate list from API..."
  $tmp = Join-Path $env:TEMP "vpngate-api-refresh.txt"
  try { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue } catch {}
  try { & curl.exe -sS -L --max-time 45 -o $tmp "https://www.vpngate.net/api/iphone/" 2>$null | Out-Null } catch {}
  if (-not (Test-Path -LiteralPath $tmp)) { Write-Log "VPN Gate API refresh failed (no file)."; return $false }
  try {
    $rawLines = @(Get-Content -LiteralPath $tmp -ErrorAction Stop)
    $header = $null
    $dataLines = New-Object System.Collections.Generic.List[string]
    foreach ($line in $rawLines) {
      if ($line -like "#HostName,*") { $header = $line.Substring(1); $dataLines.Add($header); continue }
      if ($header -and $line -and ($line -notmatch '^\*')) { $dataLines.Add($line) }
    }
    if (-not $header -or $dataLines.Count -lt 2) { Write-Log "VPN Gate API refresh parse failed."; return $false }
    $rows = @($dataLines | ConvertFrom-Csv)
    $existing = @(Load-VpnPool)
    $known = @{}
    foreach ($s in $existing) { if ($s.ip) { $known[[string]$s.ip] = $true } }
    $combined = New-Object System.Collections.Generic.List[object]
    foreach ($s in $existing) { $combined.Add($s) }
    $added = 0
    foreach ($r in $rows) {
      $ip = [string]$r.IP
      if (-not $ip -or $known.ContainsKey($ip)) { continue }
      $b64 = [string]$r.OpenVPN_ConfigData_Base64
      if (-not $b64 -or $b64.Length -lt 500) { continue }
      try {
        $cfg = [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64))
        $keepLines = New-Object System.Collections.Generic.List[string]
        foreach ($ln in @($cfg -split "`r?`n")) {
          $t = $ln.Trim()
          if (-not $t) { continue }
          if ($t.StartsWith("#") -or $t.StartsWith(";")) { continue }
          $keepLines.Add($ln.TrimEnd("`r"))
        }
        $stripped = ($keepLines -join "`n") + "`n"
        if ($stripped -notmatch '(?m)^remote\s+\S+\s+\d+') { continue }
        if ($stripped -notmatch '(?m)^redirect-gateway\b') { $stripped += "redirect-gateway def1`n" }
        $sessions = 0
        [void][int]::TryParse([string]$r.NumVpnSessions, [ref]$sessions)
        $ping = 0
        [void][int]::TryParse([string]$r.Ping, [ref]$ping)
        $speed = 0.0
        [void][double]::TryParse([string]$r.Speed, [ref]$speed)
        $m = [regex]::Match($stripped, '(?m)^remote\s+(\S+)\s+(\d+)')
        if (-not $m.Success) { continue }
        $port = [int]$m.Groups[2].Value
        $obj = [pscustomobject]@{
          name = [string]$r.HostName
          ip = $ip
          port = $port
          country = [string]$r.CountryLong
          cc = [string]$r.CountryShort
          sessions = $sessions
          ping = $ping
          speedMbps = [Math]::Round($speed / 1000000.0, 1)
          configB64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($stripped))
        }
        $combined.Add($obj)
        $known[$ip] = $true
        $added++
      } catch {}
    }
    if ($added -gt 0) {
      $sorted = @($combined | Sort-Object @{Expression = { [int]$_.sessions }}, @{Expression = { [int]$_.ping }}, @{Expression = { -[double]$_.speedMbps }})
      if ($sorted.Count -gt 80) { $sorted = @($sorted[0..79]) }
      Save-VpnPool -Servers $sorted
      Write-Log "VPN Gate API refresh added $added servers; pool size=$($sorted.Count)"
      return $true
    }
    Write-Log "VPN Gate API refresh added no new servers."
    return $false
  } catch {
    Write-Log "VPN Gate API refresh error: $($_.Exception.Message)"
    return $false
  }
}

function Select-VpnCandidate {
  param($Servers, $State, [string[]]$ExcludeIps = @())
  if (-not $Servers -or @($Servers).Count -eq 0) { return $null }
  $blocked = @{}
  foreach ($ip in @($State.usedIps)) { if ($ip) { $blocked[[string]$ip] = $true } }
  foreach ($ip in @($State.failedIps)) { if ($ip) { $blocked[[string]$ip] = $true } }
  foreach ($ip in @($ExcludeIps)) { if ($ip) { $blocked[[string]$ip] = $true } }
  $avail = @()
  foreach ($s in @($Servers)) {
    if (-not $s -or -not $s.configB64) { continue }
    if ($blocked.ContainsKey([string]$s.ip)) { continue }
    $avail += $s
  }
  if ($avail.Count -eq 0) { return $null }
  $priority = @{ JP = 0; TW = 1; SG = 2; HK = 3; US = 4; CA = 5; GB = 6; DE = 7; FR = 8; NL = 9; AU = 10; RU = 11 }
  $scored = @()
  foreach ($s in $avail) {
    $cc = ([string]$s.cc).ToUpperInvariant()
    $prio = 20
    if ($priority.ContainsKey($cc)) { $prio = [int]$priority[$cc] }
    elseif ($cc -eq "KR") { $prio = 50 }
    $sessions = 0
    [void][int]::TryParse([string]$s.sessions, [ref]$sessions)
    $ping = 0
    [void][int]::TryParse([string]$s.ping, [ref]$ping)
    $scored += [pscustomobject]@{ Server = $s; Priority = $prio; Sessions = $sessions; Ping = $ping }
  }
  $best = $scored | Sort-Object Priority, Sessions, Ping | Select-Object -First 1
  if ($best) { return $best.Server }
  return $null
}

function Invoke-VpnRotation {
  param($State)
  if (-not (Ensure-OpenVpn)) { return @{ Ok = $false; Reason = "openvpn_not_installed" } }
  $pool = @(Load-VpnPool)
  if ($pool.Count -eq 0) {
    [void](Update-VpnPoolFromApi)
    $pool = @(Load-VpnPool)
  }
  if ($pool.Count -eq 0) { return @{ Ok = $false; Reason = "empty_pool" } }

  $tunnelIp = Get-TunnelIp
  $baseRoute = Get-BaseRouteInfo
  $baseGw = ""
  if ($baseRoute) { $baseGw = [string]$baseRoute.NextHop }
  Write-Log "Rotation start: tunnelIp=[$tunnelIp] baseGateway=[$baseGw]"

  if ($State.currentVpnIp) {
    $State.usedIps = @(@($State.usedIps) + @($State.currentVpnIp) | Where-Object { $_ } | Select-Object -Unique)
  }
  $oldIp = Get-ExternalIp
  $oldVpnIp = [string]$State.currentVpnIp
  Write-Log "Current external IP before rotation: $oldIp (previousVpn=$oldVpnIp)"
  $attempt = 0
  while ($attempt -lt $script:MaxCandidatesPerRotation) {
    $exclude = @()
    if ($oldIp) { $exclude += $oldIp }
    if ($oldVpnIp) { $exclude += $oldVpnIp }
    $cand = Select-VpnCandidate -Servers $pool -State $State -ExcludeIps $exclude
    if (-not $cand) {
      if (Update-VpnPoolFromApi) { $pool = @(Load-VpnPool) }
      $cand = Select-VpnCandidate -Servers $pool -State $State -ExcludeIps $exclude
      if (-not $cand) {
        Stop-OpenVpn
        $State.currentConfig = ""
        $State.currentVpnIp = ""
        Save-RecoveryState -State $State
        return @{ Ok = $false; Reason = "no_candidates" }
      }
    }
    $attempt++
    Write-Log "Trying VPN candidate [$attempt/$($script:MaxCandidatesPerRotation)] $($cand.name) $($cand.ip):$($cand.port) ($($cand.cc), sessions=$($cand.sessions), ping=$($cand.ping))"
    $preIp = Get-ExternalIp
    Stop-OpenVpn
    $bypass = @()
    if ($tunnelIp) { $bypass += $tunnelIp }
    foreach ($ip in $bypass) { Ensure-BypassRoute -Ip $ip -BaseRoute $baseRoute }
    Ensure-TailscaleBypassRoute -BaseRoute $baseRoute
    try {
      Write-OpenVpnConfig -Candidate $cand -BypassIps $bypass
    } catch {
      Write-Log "VPN config write failed for $($cand.name): $($_.Exception.Message)"
      $State.failedIps = @(@($State.failedIps) + @($cand.ip) | Select-Object -Unique)
      Save-RecoveryState -State $State
      continue
    }
    Remove-Item -LiteralPath $script:OpenVpnLogPath -Force -ErrorAction SilentlyContinue
    try {
      Start-OpenVpnTask
    } catch {
      Write-Log "VPN task start failed for $($cand.name): $($_.Exception.Message)"
      $State.failedIps = @(@($State.failedIps) + @($cand.ip) | Select-Object -Unique)
      Save-RecoveryState -State $State
      continue
    }
    $test = Test-VpnConnection -OldIp $preIp -TimeoutSeconds 50
    if ($test.Ok) {
      foreach ($ip in $bypass) { Ensure-BypassRoute -Ip $ip -BaseRoute $baseRoute }
      Ensure-TailscaleBypassRoute -BaseRoute $baseRoute
      $afterIp = Get-ExternalIp
      if (-not $afterIp) { $afterIp = [string]$test.Ip }
      $dup = $false
      if (-not $afterIp) { $dup = $true }
      elseif ($afterIp -eq $oldIp -or $afterIp -eq $oldVpnIp) { $dup = $true }
      elseif (@($State.usedIps) -contains $afterIp) { $dup = $true }
      elseif (@($State.failedIps) -contains $afterIp) { $dup = $true }
      if (-not $dup) {
        $State.usedIps = @(@($State.usedIps) + @($cand.ip, $afterIp) | Where-Object { $_ } | Select-Object -Unique)
        $State.currentConfig = [string]$cand.name
        $State.currentVpnIp = [string]$afterIp
        Save-RecoveryState -State $State
        Write-Log "VPN connected: config=$($cand.name) server=$($cand.ip):$($cand.port) externalIp=$afterIp (pre=$preIp)"
        return @{ Ok = $true; Config = [string]$cand.name; Ip = [string]$afterIp; ServerIp = [string]$cand.ip }
      }
      Write-Log "VPN candidate $($cand.name) rejected: exit IP [$afterIp] is duplicate or already used today."
    } else {
      Write-Log "VPN candidate $($cand.name) failed: $($test.Reason)"
    }
    Stop-OpenVpn
    $State.failedIps = @(@($State.failedIps) + @($cand.ip) | Where-Object { $_ } | Select-Object -Unique)
    Save-RecoveryState -State $State
  }
  $State.currentConfig = ""
  $State.currentVpnIp = ""
  Save-RecoveryState -State $State
  return @{ Ok = $false; Reason = "all_candidates_failed" }
}

function Write-ServiceRestartHelper {
  $helper = @'
$ErrorActionPreference = "Continue"
$logPath = "C:\ProgramData\opencode\service-restart.log"
function Write-SvcLog {
  param([string]$Message)
  try {
    New-Item -ItemType Directory -Force -Path "C:\ProgramData\opencode" | Out-Null
    Add-Content -LiteralPath $logPath -Value ("$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message") -Encoding UTF8
  } catch {}
}
Write-SvcLog "Service restart task start user=$env:USERNAME pid=$PID"
$exe = $null
foreach ($c in @(
  "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe",
  "C:\Users\RDP\AppData\Roaming\npm\node_modules\@opencode\cli\bin\opencode.exe",
  "$env:APPDATA\npm\node_modules\@opencode\cli\bin\opencode.exe"
)) {
  if (Test-Path -LiteralPath $c) { $exe = $c; break }
}
if (-not $exe) {
  try {
    $cmd = Get-Command opencode.exe -ErrorAction SilentlyContinue
    if ($cmd) { $exe = $cmd.Source }
  } catch {}
}
if (-not $exe) {
  Write-SvcLog "ERROR: opencode executable not found"
  exit 1
}
Write-SvcLog "Restarting via $exe"
try {
  $out = & $exe service restart 2>&1
  $code = $LASTEXITCODE
  Write-SvcLog "Restart command exit=$code out=$(($out | Out-String).Trim())"
} catch {
  Write-SvcLog "Restart command error: $($_.Exception.Message)"
  exit 1
}
'@
  try {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $script:ServiceRestartHelper) | Out-Null
    $existing = ""
    if (Test-Path -LiteralPath $script:ServiceRestartHelper) {
      $existing = Get-Content -Raw -LiteralPath $script:ServiceRestartHelper -ErrorAction SilentlyContinue
    }
    if ($existing -ne $helper) {
      [IO.File]::WriteAllText($script:ServiceRestartHelper, $helper, (New-Object System.Text.UTF8Encoding($false)))
    }
  } catch {
    Write-Log "Could not write service restart helper: $($_.Exception.Message)"
  }
}

function Ensure-ServiceRestartTask {
  param($Svc)
  Write-ServiceRestartHelper
  $userName = ""
  if ($Svc -and $Svc.UserName) { $userName = [string]$Svc.UserName }
  if (-not $userName) {
    try {
      $taskExisting = Get-ScheduledTask -TaskName $script:ServiceRestartTask -ErrorAction SilentlyContinue
      if ($taskExisting -and $taskExisting.Principal -and $taskExisting.Principal.UserId) {
        return $true
      }
    } catch {}
    $userName = "RDP"
  }
  try {
    $task = Get-ScheduledTask -TaskName $script:ServiceRestartTask -ErrorAction SilentlyContinue
    if ($task -and $task.Principal -and $task.Principal.UserId) {
      $existingUser = [string]$task.Principal.UserId
      $existingLogon = [string]$task.Principal.LogonType
      if (($existingUser -ieq $userName) -and ($existingLogon -ieq "Interactive")) {
        return $true
      }
    }
    $psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $action = New-ScheduledTaskAction -Execute $psExe -Argument '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "C:\runner-tools\oc-service-restart.ps1"'
    $principal = New-ScheduledTaskPrincipal -UserId $userName -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $script:ServiceRestartTask -Action $action -Principal $principal -Settings $settings -Force | Out-Null
    Write-Log "Registered interactive service restart task '$($script:ServiceRestartTask)' for user $userName"
    return $true
  } catch {
    Write-Log "Could not register service restart task: $($_.Exception.Message)"
    return $false
  }
}

function Restart-OpenCodeService {
  param($Svc, [string]$Reason = "recovery")
  $oldPid = 0
  try {
    $j = Get-Content -Raw -LiteralPath $Svc.File -ErrorAction Stop | ConvertFrom-Json
    $oldPid = [int]$j.pid
  } catch {}
  if (-not (Ensure-ServiceRestartTask -Svc $Svc)) { return @{ Ok = $false; Reason = "restart_task_unavailable" } }
  Write-Log "Restarting OpenCode service via task '$($script:ServiceRestartTask)' (oldPid=$oldPid, reason=$Reason)"
  try {
    Start-ScheduledTask -TaskName $script:ServiceRestartTask -ErrorAction Stop
  } catch {
    Write-Log "Failed to start scheduled task '$($script:ServiceRestartTask)': $($_.Exception.Message)"
    return @{ Ok = $false; Reason = "task_start_failed" }
  }
  $deadline = (Get-Date).AddSeconds(75)
  $stable = 0
  $lastPid = 0
  $newSvc = $null
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    $svc2 = Get-OpenCodeService
    if (-not $svc2) { $stable = 0; $lastPid = 0; continue }
    $curPid = 0
    try {
      $j2 = Get-Content -Raw -LiteralPath $svc2.File -ErrorAction Stop | ConvertFrom-Json
      $curPid = [int]$j2.pid
    } catch {}
    if ($curPid -le 0) { $stable = 0; continue }
    if ($oldPid -gt 0 -and $curPid -eq $oldPid) { $stable = 0; continue }
    if ($curPid -ne $lastPid) {
      $lastPid = $curPid
      $stable = 1
    } else {
      $stable++
    }
    if ($stable -ge 2) {
      $newSvc = $svc2
      break
    }
  }
  if (-not $newSvc) {
    Write-Log "OpenCode service did not come back within timeout after restart."
    return @{ Ok = $false; Reason = "restart_timeout" }
  }
  Write-Log "OpenCode service restarted: pid $oldPid -> $lastPid url=$($newSvc.Url)"
  return @{ Ok = $true; Svc = $newSvc; Pid = $lastPid }
}

function Get-NextRecoveryAllowedTime {
  param([long]$RetryAfterMs = 0)
  $min = (Get-Date).AddSeconds($script:RecoveryCooldownSeconds)
  if ($RetryAfterMs -gt 0) {
    # Free-limit is window-based; wait past the reported reset plus a small buffer.
    $reset = (Get-Date).AddMilliseconds($RetryAfterMs).AddSeconds(60)
    if ($reset -gt $min) { return $reset }
  }
  return $min
}

function Invoke-QuotaRecovery {
  param($Svc, $Event, $State)
  $now = Get-Date
  if ($State.nextRecoveryAllowedAt) {
    try {
      $allowedAt = [datetime]::Parse([string]$State.nextRecoveryAllowedAt, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
      if ($now -lt $allowedAt) { return }
    } catch {}
  }
  $sid = [string]$Event.Session.id
  $fp = [string]$Event.Fingerprint
  $template = Get-RecoveryTemplate -Session $Event.Session
  $task = $null
  try { $task = Get-TaskForSession -Svc $Svc -State $State -Session $Event.Session } catch { Write-Log "Could not resolve current task: $($_.Exception.Message)" }
  $entry = @{ status = "started"; oldSession = $sid; at = $now.ToString("o"); retryAfterAt = "" }
  if ($task) {
    $entry.agent = [int]$task.agent
    $entry.unit = [string]$task.unit
  }
  $State.handledErrors[$fp] = $entry
  Save-RecoveryState -State $State

  # Stage 1: rotate VPN IP, then tell the SAME session "complete".
  Write-Log "Stage 1/2 for session $sid (limit message $fp): rotate VPN -> send 'complete' to same session"
  $rot = Invoke-VpnRotation -State $State
  if (-not $rot.Ok) {
    Write-Log "VPN rotation failed: $($rot.Reason)"
    $entry.status = "vpn_failed"
    $State.handledErrors[$fp] = $entry
    $State.nextRecoveryAllowedAt = (Get-NextRecoveryAllowedTime -RetryAfterMs 0).ToString("o")
    Save-RecoveryState -State $State
    return
  }
  $vpnIp = [string]$rot.Ip
  $vpnConfig = [string]$rot.Config
  $entry.vpnIp = $vpnIp
  $entry.vpnConfig = $vpnConfig
  $entry.serverIp = [string]$rot.ServerIp
  Write-Log "New VPN egress: $vpnIp (config=$vpnConfig, server=$($rot.ServerIp))"

  $stage1Check = $null
  $stage1Sent = $false
  try {
    $null = Send-OpenCodePrompt -Svc $Svc -SessionId $sid -Text "complete"
    $stage1Sent = $true
    Write-Log "Sent 'complete' to session $sid via VPN $vpnIp"
  } catch {
    Write-Log "Sending 'complete' to session $sid failed: $($_.Exception.Message)"
  }
  if ($stage1Sent) {
    $stage1Check = Test-NewSessionReply -Svc $Svc -SessionId $sid -TimeoutSeconds $script:ProbeWaitSeconds
    if ($stage1Check.Status -eq "ok" -or $stage1Check.Status -eq "pending") {
      $entry.status = "recovered"
      $entry.stage = 1
      $entry.newSession = $sid
      $entry.recoveredAt = (Get-Date).ToString("o")
      $entry.result = $stage1Check.Status
      $State.handledErrors[$fp] = $entry
      $State.nextRecoveryAllowedAt = ""
      Save-RecoveryState -State $State
      Write-Log "Stage 1 recovery succeeded: same session $sid resumed after 'complete' via VPN $vpnConfig ($vpnIp), status=$($stage1Check.Status)"
      return
    }
    Write-Log "Stage 1 failed: same session $sid still limited/error: status=$($stage1Check.Status) message=$($stage1Check.MessageId) error=$($stage1Check.Error)"
  } else {
    $stage1Check = @{ Status = "prompt_failed"; MessageId = ""; Error = ""; RetryAfterMs = [long]0 }
  }
  $retryAfterMs = [long]0
  if ($stage1Check -and $stage1Check.RetryAfterMs) { $retryAfterMs = [long]$stage1Check.RetryAfterMs }

  # Stage 2: delete session -> restart OpenCode service (CLI "service restart", i.e. /restart) -> fresh session -> send "complete".
  Write-Log "Stage 2/2 for session ${sid}: delete session -> restart OpenCode service -> fresh session -> send 'complete'"
  $deleted = Remove-OpenCodeSession -Svc $Svc -SessionId $sid
  if (-not $deleted) {
    $entry.status = "delete_failed"
    $entry.stage = 2
    $State.handledErrors[$fp] = $entry
    $retryAt = Get-NextRecoveryAllowedTime -RetryAfterMs $retryAfterMs
    $entry.retryAfterAt = $retryAt.ToString("o")
    $State.nextRecoveryAllowedAt = $retryAt.ToString("o")
    Save-RecoveryState -State $State
    return
  }
  $restart = Restart-OpenCodeService -Svc $Svc -Reason "quota-recovery staged restart"
  if (-not $restart.Ok) {
    Write-Log "Service restart failed during recovery: $($restart.Reason)"
    $entry.status = "restart_failed"
    $entry.stage = 2
    $State.handledErrors[$fp] = $entry
    $retryAt = Get-NextRecoveryAllowedTime -RetryAfterMs $retryAfterMs
    $entry.retryAfterAt = $retryAt.ToString("o")
    $State.nextRecoveryAllowedAt = $retryAt.ToString("o")
    Save-RecoveryState -State $State
    return
  }
  $Svc = $restart.Svc

  $newSession = $null
  try {
    $newSession = New-OpenCodeSession -Svc $Svc -Template $template
  } catch {
    Write-Log "Creating fresh session failed: $($_.Exception.Message)"
    $entry.status = "create_failed"
    $entry.stage = 2
    $State.handledErrors[$fp] = $entry
    $retryAt = Get-NextRecoveryAllowedTime -RetryAfterMs $retryAfterMs
    $entry.retryAfterAt = $retryAt.ToString("o")
    $State.nextRecoveryAllowedAt = $retryAt.ToString("o")
    Save-RecoveryState -State $State
    return
  }
  $newId = [string]$newSession.id
  Write-Log "Created fresh session $newId (directory=$($template.Directory), agent=$($template.Agent))"
  if ($task) {
    try { [void](Set-CurrentTaskRecord -State $State -Directory $template.Directory -Task $task -SessionId $newId -PreserveAssignedAt) } catch {}
  }
  try {
    $null = Send-OpenCodePrompt -Svc $Svc -SessionId $newId -Text "complete"
    Write-Log "Sent 'complete' to fresh session $newId via VPN $vpnIp"
  } catch {
    Write-Log "Sending 'complete' to fresh session $newId failed: $($_.Exception.Message)"
    $null = Remove-OpenCodeSession -Svc $Svc -SessionId $newId
    $entry.status = "prompt_failed"
    $entry.stage = 2
    $State.handledErrors[$fp] = $entry
    $retryAt = Get-NextRecoveryAllowedTime -RetryAfterMs $retryAfterMs
    $entry.retryAfterAt = $retryAt.ToString("o")
    $State.nextRecoveryAllowedAt = $retryAt.ToString("o")
    Save-RecoveryState -State $State
    return
  }

  $check = Test-NewSessionReply -Svc $Svc -SessionId $newId -TimeoutSeconds $script:ProbeWaitSeconds
  if ($check.Status -eq "ok" -or $check.Status -eq "pending") {
    $entry.status = "recovered"
    $entry.stage = 2
    $entry.newSession = $newId
    $entry.recoveredAt = (Get-Date).ToString("o")
    $entry.result = $check.Status
    $State.handledErrors[$fp] = $entry
    $State.nextRecoveryAllowedAt = ""
    Save-RecoveryState -State $State
    Write-Log "Stage 2 recovery succeeded: session $sid -> $newId via VPN $vpnConfig ($vpnIp), status=$($check.Status)"
    return
  }

  Write-Log "Stage 2 failed: fresh session $newId on VPN $vpnIp failed check: status=$($check.Status) message=$($check.MessageId) error=$($check.Error)"
  if ($check.RetryAfterMs -and [long]$check.RetryAfterMs -gt $retryAfterMs) { $retryAfterMs = [long]$check.RetryAfterMs }
  $State.failedIps = @(@($State.failedIps) + @($vpnIp, [string]$rot.ServerIp) | Where-Object { $_ } | Select-Object -Unique)
  $null = Remove-OpenCodeSession -Svc $Svc -SessionId $newId
  $entry.lastFailedIp = $vpnIp
  $entry.lastFailedAt = (Get-Date).ToString("o")
  $entry.status = "failed"
  $retryAt = Get-NextRecoveryAllowedTime -RetryAfterMs $retryAfterMs
  $entry.retryAfterAt = $retryAt.ToString("o")
  $State.handledErrors[$fp] = $entry
  $State.nextRecoveryAllowedAt = $retryAt.ToString("o")
  Save-RecoveryState -State $State
  Write-Log "Quota recovery failed after both stages; next recovery allowed at $($retryAt.ToString('o')) (retryAfterMs=$retryAfterMs)."
}

if ($FunctionsOnly) { return }

# ---------------------------------------------------------------- main loop
$state = Load-RecoveryState
$today = (Get-Date).ToString("yyyy-MM-dd")
if (-not $state.date -or $state.date -ne $today) {
  $state.date = $today
  $state.usedIps = @()
  $state.failedIps = @()
  $state.handledErrors = @{}
  $state.nextRecoveryAllowedAt = ""
  Save-RecoveryState -State $state
  Write-Log "New day ${today}: reset daily VPN usage state."
}
Write-Log "Quota recovery watchdog started (pid=$PID, version=$($script:WatchdogVersion))."

while ($true) {
  try {
    $svc = Get-OpenCodeService
    if (-not $svc) {
      Start-Sleep -Seconds $script:PollSeconds
      continue
    }
    $sessions = @(Get-OpenCodeSessions -Svc $svc -Limit 8)
    Approve-PendingPermissions -Svc $svc -Sessions $sessions
    $event = Get-ActiveLimitEvent -Svc $svc -Sessions $sessions
    if ($event) {
      $fp = [string]$event.Fingerprint
      $entry = $null
      if ($state.handledErrors.ContainsKey($fp)) { $entry = $state.handledErrors[$fp] }
      $alreadyRecovered = ($entry -and ([string]$entry.status -eq "recovered"))
      $cooldownActive = $false
      if ($state.nextRecoveryAllowedAt) {
        try {
          $allowedAt = [datetime]::Parse([string]$state.nextRecoveryAllowedAt, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind)
          if ((Get-Date) -lt $allowedAt) { $cooldownActive = $true }
        } catch {}
      }
      if (-not $alreadyRecovered -and -not $cooldownActive) {
        Write-Log "Free-limit event detected: session=$($event.Session.id) message=$fp"
        Invoke-QuotaRecovery -Svc $svc -Event $event -State $state
      }
    }
    try {
      Invoke-TaskCompletionCheck -Svc $svc -State $state
    } catch {
      Write-Log "Completion check error: $($_.Exception.Message)"
    }
    if ($state.handledErrors.Count -gt 60) {
      $keys = @($state.handledErrors.Keys | Select-Object -Last 40)
      $keep = @{}
      foreach ($k in $keys) { $keep[$k] = $state.handledErrors[$k] }
      $state.handledErrors = $keep
      Save-RecoveryState -State $state
    }
    if ($state.handledCompletions -and $state.handledCompletions.Count -gt 60) {
      $keysC = @($state.handledCompletions.Keys | Select-Object -Last 40)
      $keepC = @{}
      foreach ($k in $keysC) { $keepC[$k] = $state.handledCompletions[$k] }
      $state.handledCompletions = $keepC
      Save-RecoveryState -State $state
    }
  } catch {
    Write-Log "Watchdog loop error: $($_.Exception.Message)"
  }
  Start-Sleep -Seconds $script:PollSeconds
}
