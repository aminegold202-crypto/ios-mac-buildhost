param(
  [int]$AgentNumber = 0,
  [string]$WorkDir = "C:\agent-kit",
  [switch]$PrintStatusOnly
)

# Visible OpenCode terminal for the RDP desktop.
# Launched by a Startup shortcut on RDP logon (and by a Desktop shortcut on demand).
# It attaches the interactive OpenCode TUI to the live background-server session owned
# by the watchdog. It never creates a session and never sends a prompt by itself.
# Works both as the RDP user (own profile service.json) and as runneradmin on the
# active console desktop (service.json from the RDP profile via runner-config.json).
$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$stateDir = Join-Path $env:USERPROFILE ".local\state\opencode"
$serviceFile = Join-Path $stateDir "service.json"
$runnerConfig = "C:\ProgramData\opencode\runner-config.json"
$sessionFile = Join-Path $WorkDir ".agent\session.json"
$taskFile = Join-Path $WorkDir ".agent\current-task.json"
$queueFile = Join-Path $WorkDir ".agent\queue.json"
$watchdogLog = "C:\ProgramData\opencode\quota-recovery.log"
$terminalLog = "C:\ProgramData\opencode\terminal.log"

function Write-TerminalLog {
  param([string]$Message)
  try {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    Add-Content -LiteralPath $terminalLog -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue
  } catch {}
}

if (-not $AgentNumber -or $AgentNumber -lt 1) {
  try {
    $cfg = Get-Content -Raw -LiteralPath $runnerConfig -ErrorAction Stop | ConvertFrom-Json
    $AgentNumber = [int]$cfg.agent
  } catch {}
}

function Find-OpenCodeExe {
  $candidates = @(
    "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe",
    "C:\npm\prefix\opencode.exe",
    (Join-Path $env:APPDATA "npm\node_modules\@opencode\cli\bin\opencode.exe")
  )
  foreach ($c in $candidates) {
    if (Test-Path -LiteralPath $c) { return $c }
  }
  try {
    $cmd = Get-Command opencode.exe -ErrorAction Stop | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
  } catch {}
  return $null
}

function Get-ServiceFileCandidates {
  $seen = @{}
  $list = New-Object System.Collections.Generic.List[string]
  function Add-Candidate([string]$p) {
    if (-not $p) { return }
    $key = $p.ToLowerInvariant()
    if ($seen.ContainsKey($key)) { return }
    $seen[$key] = $true
    if (Test-Path -LiteralPath $p) { $list.Add($p) }
  }
  Add-Candidate $serviceFile
  try {
    if (Test-Path -LiteralPath $runnerConfig) {
      $cfg = Get-Content -Raw -LiteralPath $runnerConfig -ErrorAction Stop | ConvertFrom-Json
      if ($cfg.rdpProfile) {
        Add-Candidate (Join-Path ([string]$cfg.rdpProfile) ".local\state\opencode\service.json")
      }
    }
  } catch {}
  # Registered user profiles (the RDP account's profile folder can be host-suffixed, e.g. RDP.runnervm4wwbs).
  try {
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue | ForEach-Object {
      $p = (Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue).ProfileImagePath
      if ($p -and $p -like 'C:\Users\*') {
        Add-Candidate (Join-Path ([string]$p) ".local\state\opencode\service.json")
      }
    }
  } catch {}
  try {
    Get-ChildItem 'C:\Users' -Directory -ErrorAction SilentlyContinue | ForEach-Object {
      Add-Candidate (Join-Path $_.FullName ".local\state\opencode\service.json")
    }
  } catch {}
  return $list
}

function Get-OpenCodeService {
  foreach ($candidate in (Get-ServiceFileCandidates)) {
    try {
      $j = Get-Content -Raw -LiteralPath $candidate -ErrorAction Stop | ConvertFrom-Json
      if (-not $j.url -or -not $j.password) { continue }
      $token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$j.password))
      $headers = @{ Authorization = "Basic $token" }
      $null = Invoke-RestMethod -Uri ([string]$j.url + "/api/session?order=desc&limit=1") -Headers $headers -TimeoutSec 5
      return @{ Url = [string]$j.url; Password = [string]$j.password; Headers = $headers }
    } catch {
      continue
    }
  }
  return $null
}

function Get-CurrentSessionId {
  if (-not (Test-Path -LiteralPath $sessionFile)) { return "" }
  try {
    $j = Get-Content -Raw -LiteralPath $sessionFile -ErrorAction Stop | ConvertFrom-Json
    return [string]$j.sessionId
  } catch {
    return ""
  }
}

function Test-SessionReady {
  param($Svc, [string]$SessionId)
  if (-not $Svc -or -not $SessionId) { return $false }
  try {
    $null = Invoke-RestMethod -Uri ($Svc.Url + "/api/session/" + $SessionId + "/message?order=desc&limit=1") `
      -Headers $Svc.Headers -TimeoutSec 8
    return $true
  } catch {
    return $false
  }
}

function Show-AgentStatus {
  try { Clear-Host } catch {}
  Write-Host "========================================================================" -ForegroundColor Cyan
  Write-Host " OpenCode LIVE AGENT TASK" -ForegroundColor White
  if ($AgentNumber -ge 1) { Write-Host " Agent: agent-$AgentNumber   Workspace: $WorkDir   Desktop user: $env:USERNAME" -ForegroundColor Gray }
  Write-Host "========================================================================" -ForegroundColor Cyan

  if (Test-Path -LiteralPath $taskFile) {
    try {
      $t = Get-Content -Raw -LiteralPath $taskFile -ErrorAction Stop | ConvertFrom-Json
      Write-Host (" Unit:    {0} - {1}" -f ([string]$t.unit), ([string]$t.title))
      Write-Host (" Task:    {0}" -f ([string]$t.task))
      Write-Host (" Status:  {0}   Report: {1}" -f ([string]$t.status), ([string]$t.report))
      if ($t.assignedAt) { Write-Host (" Since:   {0}" -f ([string]$t.assignedAt)) }
    } catch {
      Write-Host " Task:    (current-task.json unreadable)" -ForegroundColor Yellow
    }
  } else {
    Write-Host " Task:    (no current-task.json yet)" -ForegroundColor Yellow
  }

  $sid = Get-CurrentSessionId
  if ($sid) { Write-Host (" Session: {0}" -f $sid) } else { Write-Host " Session: (waiting for watchdog)" -ForegroundColor Yellow }

  if (Test-Path -LiteralPath $queueFile) {
    try {
      $q = Get-Content -Raw -LiteralPath $queueFile -ErrorAction Stop | ConvertFrom-Json
      $items = @($q.queue)
      if ($items.Count -gt 0) { Write-Host (" Queue:   {0}" -f ($items -join ", ")) }
    } catch {}
  }

  Write-Host "------------------------------------------------------------------------" -ForegroundColor DarkGray
  Write-Host " Recent watchdog log:" -ForegroundColor DarkGray
  if (Test-Path -LiteralPath $watchdogLog) {
    try {
      $lines = @(Get-Content -LiteralPath $watchdogLog -Tail 12 -ErrorAction Stop)
      foreach ($ln in $lines) { Write-Host ("  " + $ln) }
    } catch {}
  } else {
    Write-Host "  (no watchdog log yet)"
  }
  Write-Host "========================================================================" -ForegroundColor Cyan
}

if ($PrintStatusOnly) {
  Show-AgentStatus
  exit 0
}

try { $Host.UI.RawUI.WindowTitle = "OpenCode agent-$AgentNumber - LIVE TASK" } catch {}
Write-TerminalLog "terminal helper start agent=$AgentNumber user=$env:USERNAME profile=$env:USERPROFILE"

$exe = Find-OpenCodeExe
$lastWaitStatus = [DateTime]::MinValue
$waitNotified = $false
Show-AgentStatus

while ($true) {
  if (-not $exe) {
    $exe = Find-OpenCodeExe
    if (-not $exe) {
      Write-Host "OpenCode executable not found yet; retrying..." -ForegroundColor Yellow
      Start-Sleep -Seconds 5
      continue
    }
  }

  $svc = $null
  $sid = ""
  $readySince = Get-Date
  while ($true) {
    $svc = Get-OpenCodeService
    $sid = Get-CurrentSessionId
    if ($svc -and $sid -and (Test-SessionReady -Svc $svc -SessionId $sid)) { break }
    $now = Get-Date
    if (-not $waitNotified -or ($now - $lastWaitStatus).TotalSeconds -ge 15) {
      $lastWaitStatus = $now
      $waitNotified = $true
      Show-AgentStatus
      Write-Host " Waiting for live OpenCode service/session (do not close this window)..." -ForegroundColor Yellow
    }
    Start-Sleep -Seconds 2
  }

  Show-AgentStatus
  Write-Host ""
  Write-Host " Attaching live OpenCode TUI to session $sid ..." -ForegroundColor Green
  Write-Host " (Watch-only recommended: keys or Enter typed here go to the live session.)" -ForegroundColor Yellow
  Write-Host ""
  Write-TerminalLog "attaching TUI agent=$AgentNumber user=$env:USERNAME session=$sid exe=$exe"
  Start-Sleep -Milliseconds 700

  try { $env:OPENCODE_PASSWORD = [string]$svc.Password } catch {}
  & $exe --server $svc.Url --session $sid $WorkDir
  $rc = $LASTEXITCODE
  Write-TerminalLog "TUI exited agent=$AgentNumber user=$env:USERNAME session=$sid rc=$rc"

  Show-AgentStatus
  Write-Host (" OpenCode TUI exited (code {0})." -f $rc) -ForegroundColor Yellow
  Write-Host " Press Enter to reconnect, or close this window." -ForegroundColor Yellow
  [void](Read-Host)
}
