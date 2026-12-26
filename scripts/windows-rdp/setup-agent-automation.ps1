param(
  [string]$WatchdogFile = (Join-Path $PSScriptRoot "quota-recovery.ps1"),
  [string]$CheckpointFile = (Join-Path $PSScriptRoot "..\..\agent-kit\checkpoint.py"),
  [string]$RdpUser = "RDP",
  [string]$RdpPassword = $env:RDP_PASSWORD,
  [int]$AgentNumber = 1,
  [string]$Repo = $env:GITHUB_REPOSITORY,
  [string]$RunId = $env:GITHUB_RUN_ID,
  [string]$RunNumber = $env:GITHUB_RUN_NUMBER,
  [string]$Token = $env:GITHUB_TOKEN,
  [string]$WorkDir = "C:\agent-kit"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

if ($AgentNumber -lt 1 -or $AgentNumber -gt 20) {
  throw "AgentNumber must be between 1 and 20 (got $AgentNumber)."
}

$programDataDir = "C:\ProgramData\opencode"
$toolsDir = "C:\runner-tools"
$taskName = "OpenCodeAgentWatchdog"
$configPath = Join-Path $programDataDir "runner-config.json"
$startTaskName = "OpenCodeServiceStart"

New-Item -ItemType Directory -Force -Path $programDataDir, $toolsDir | Out-Null
try { & icacls.exe $programDataDir /grant "*S-1-5-11:(OI)(CI)M" /T /Q | Out-Null } catch {}

if (-not (Test-Path -LiteralPath $WatchdogFile)) {
  throw "Watchdog script not found: $WatchdogFile"
}
if (-not (Test-Path -LiteralPath $CheckpointFile)) {
  throw "Checkpoint helper not found: $CheckpointFile"
}

function Resolve-UserProfileDir {
  param([string]$UserName)
  try {
    $u = Get-LocalUser -Name $UserName -ErrorAction Stop
    $sid = $u.SID.Value
    $p = Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue | Where-Object { $_.SID -eq $sid -and $_.LocalPath } | Select-Object -First 1
    if ($p -and $p.LocalPath -and (Test-Path -LiteralPath ([string]$p.LocalPath))) { return [string]$p.LocalPath }
  } catch {}
  $fallback = Join-Path "C:\Users" $UserName
  if (Test-Path -LiteralPath $fallback) { return $fallback }
  throw "RDP profile directory not found for user '$UserName'; warm-up logon did not create the profile."
}

function Copy-TreeMirror {
  param([string]$Source, [string]$Destination)
  if (-not (Test-Path -LiteralPath $Source)) { return }
  New-Item -ItemType Directory -Force -Path $Destination | Out-Null
  & robocopy.exe $Source $Destination /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
}

# Remove any legacy VPN-era scheduled tasks/files.
foreach ($oldTask in @("VPNGateAuto", "OpenCodeQuotaRecovery", "OpenCodeServiceRestart")) {
  try { Unregister-ScheduledTask -TaskName $oldTask -Confirm:$false -ErrorAction SilentlyContinue | Out-Null } catch {}
}
foreach ($stale in @("vpngate-pool.json", "vpngate.ovpn", "rdp-tunnel-ip.txt", "quota-recovery-state.json", "shutdown-request.json")) {
  try { Remove-Item -Force -LiteralPath (Join-Path $programDataDir $stale) -ErrorAction SilentlyContinue } catch {}
}
foreach ($staleProgramData in @("C:\ProgramData\vpngate.ovpn", "C:\ProgramData\vpngate-openvpn.log")) {
  try { Remove-Item -Force -LiteralPath $staleProgramData -ErrorAction SilentlyContinue } catch {}
}
try {
  Get-Process -Name openvpn -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
} catch {}

$watchdogDest = Join-Path $toolsDir "quota-recovery.ps1"
$checkpointDest = Join-Path $toolsDir "checkpoint.py"
Copy-Item -LiteralPath $WatchdogFile -Destination $watchdogDest -Force
Copy-Item -LiteralPath $CheckpointFile -Destination $checkpointDest -Force

$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($watchdogDest, [ref]$null, [ref]$parseErrors)
if ($parseErrors -and $parseErrors.Count -gt 0) {
  throw ("Watchdog script has PowerShell syntax errors: " + (($parseErrors | ForEach-Object { $_.Message }) -join "; "))
}

$pythonExe = ""
try {
  $pyCmd = Get-Command python.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($pyCmd) { $pythonExe = $pyCmd.Source }
} catch {}
if (-not $pythonExe) {
  $candidates = @(
    "C:\hostedtoolcache\windows\Python\3.12.10\x64\python.exe",
    "C:\Python312\python.exe",
    "C:\Program Files\Python312\python.exe"
  )
  foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { $pythonExe = $c; break } }
}
if (-not $pythonExe) {
  $pyCmd = Get-Command python -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($pyCmd) { $pythonExe = $pyCmd.Source }
}
if (-not $pythonExe -or -not (Test-Path -LiteralPath $pythonExe)) {
  throw "Python interpreter not found; cannot configure checkpoints."
}

$userHome = Resolve-UserProfileDir -UserName $RdpUser
$rdpSid = ""
try { $rdpSid = (Get-LocalUser -Name $RdpUser -ErrorAction Stop).SID.Value } catch {}
$cfgDir = Join-Path $userHome ".config\opencode"
$stateDir = Join-Path $userHome ".local\state\opencode"
$shareDir = Join-Path $userHome ".local\share\opencode"
$downloadsDir = Join-Path $userHome "Downloads"
$checkpointStateDir = Join-Path $programDataDir "checkpoint"
New-Item -ItemType Directory -Force -Path $cfgDir, $stateDir, $shareDir, $downloadsDir, $checkpointStateDir | Out-Null

$config = [ordered]@{
  agent = $AgentNumber
  agentName = "agent-$AgentNumber"
  repo = [string]$Repo
  runId = [string]$RunId
  runNumber = [string]$RunNumber
  token = [string]$Token
  rdpUser = [string]$RdpUser
  rdpProfile = [string]$userHome
  workDir = [string]$WorkDir
  pythonExe = [string]$pythonExe
  checkpointScript = [string]$checkpointDest
  checkpointStateDir = [string]$checkpointStateDir
  opencodeDb = (Join-Path $shareDir "opencode.db")
  downloadsDir = [string]$downloadsDir
  model = "opencode/deepseek-v4.1-flash-free#high"
}
$json = $config | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($configPath, $json, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
try {
  & icacls.exe $configPath /inheritance:r /grant "*S-1-5-18:F" /grant "*S-1-5-32-544:F" /Q | Out-Null
} catch {}

function Set-Prop {
  param($Object, [string]$Name, $Value)
  if ($Object.PSObject.Properties[$Name]) {
    $Object.$Name = $Value
  } else {
    Add-Member -InputObject $Object -NotePropertyName $Name -NotePropertyValue $Value
  }
}

function Set-FullOpenCodePermissions {
  param([string]$ConfigPath)
  if (-not (Test-Path -LiteralPath $ConfigPath)) {
    [IO.File]::WriteAllText($ConfigPath, '{"$schema":"https://opencode.ai/config.json"}', (New-Object System.Text.UTF8Encoding -ArgumentList $false))
  }
  try {
    $doc = Get-Content -Raw -LiteralPath $ConfigPath -ErrorAction Stop | ConvertFrom-Json
  } catch {
    Write-Host "WARNING: could not parse OpenCode config at $ConfigPath"
    return $false
  }
  if (-not $doc) { $doc = New-Object psobject }
  if (-not $doc.PSObject.Properties['$schema']) {
    Set-Prop $doc '$schema' 'https://opencode.ai/config.json'
  }
  Set-Prop $doc 'model' 'opencode/deepseek-v4.1-flash-free#high'
  $rules = @(
    [pscustomobject]@{ action = "*"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "read"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "edit"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "shell"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "external_directory"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "webfetch"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "websearch"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "skill"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "subagent"; resource = "*"; effect = "allow" },
    [pscustomobject]@{ action = "question"; resource = "*"; effect = "allow" }
  )
  Set-Prop $doc 'permissions' $rules
  $agents = $null
  if ($doc.PSObject.Properties['agents'] -and $doc.agents) { $agents = $doc.agents }
  else { $agents = New-Object psobject; Set-Prop $doc 'agents' $agents }
  foreach ($agentName in @('build', 'plan')) {
    $agentObj = $null
    if ($agents.PSObject.Properties[$agentName] -and $agents.$agentName) { $agentObj = $agents.$agentName }
    else { $agentObj = New-Object psobject; Set-Prop $agents $agentName $agentObj }
    Set-Prop $agentObj 'model' 'opencode/deepseek-v4.1-flash-free#high'
  }
  $out = $doc | ConvertTo-Json -Depth 100
  [IO.File]::WriteAllText($ConfigPath, $out, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
  return $true
}

function Set-AutoAcceptCliConfig {
  param([string]$ConfigPath)
  $dir = Split-Path -Parent $ConfigPath
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $doc = $null
  if (Test-Path -LiteralPath $ConfigPath) {
    try { $doc = Get-Content -Raw -LiteralPath $ConfigPath -ErrorAction Stop | ConvertFrom-Json } catch { $doc = $null }
  }
  if (-not $doc) { $doc = New-Object psobject }
  if (-not $doc.PSObject.Properties['$schema']) {
    Set-Prop $doc '$schema' 'https://opencode.ai/v2/cli.json'
  }
  $session = $null
  if ($doc.PSObject.Properties['session'] -and $doc.session) {
    $session = $doc.session
  } else {
    $session = New-Object psobject
    Set-Prop $doc 'session' $session
  }
  Set-Prop $session 'permissions' 'autoaccept'
  $out = $doc | ConvertTo-Json -Depth 50
  [IO.File]::WriteAllText($ConfigPath, $out, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
}

# Configure both the global ProgramData configs and the RDP user's own profile
# (OpenCode runs as the RDP user; no interactive logon is needed for this).
$programDataCfg = Join-Path $programDataDir "opencode.json"
if (-not (Test-Path -LiteralPath $programDataCfg)) {
  [IO.File]::WriteAllText($programDataCfg, '{"$schema":"https://opencode.ai/config.json"}', (New-Object System.Text.UTF8Encoding -ArgumentList $false))
}
$rdpCfg = Join-Path $cfgDir "opencode.json"
if (-not (Test-Path -LiteralPath $rdpCfg)) {
  Copy-Item -LiteralPath $programDataCfg -Destination $rdpCfg -Force
}
if (Test-Path -LiteralPath (Join-Path $programDataDir "AGENTS.md")) {
  Copy-Item -LiteralPath (Join-Path $programDataDir "AGENTS.md") -Destination (Join-Path $cfgDir "AGENTS.md") -Force
}
Copy-TreeMirror -Source (Join-Path $programDataDir "skills") -Destination (Join-Path $cfgDir "skills")
Copy-TreeMirror -Source (Join-Path $programDataDir "files") -Destination (Join-Path $shareDir "files")
foreach ($cfg in @($programDataCfg, $rdpCfg)) {
  Set-FullOpenCodePermissions -ConfigPath $cfg | Out-Null
}
foreach ($cliCfg in @((Join-Path $programDataDir "cli.json"), (Join-Path $cfgDir "cli.json"))) {
  Set-AutoAcceptCliConfig -ConfigPath $cliCfg
}

# Diagnostic: tiny standalone free-model call as runneradmin on this exact runner
# VM/IP, before the RDP service is started. Tells IP-level free-limit apart from
# RDP-profile/service/session issues (timestamped in the workflow log).
try {
  $canaryExe = @(
    "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe",
    "C:\npm\prefix\opencode.exe"
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if ($canaryExe) {
    $canaryDir = Join-Path $programDataDir "canary"
    New-Item -ItemType Directory -Force -Path $canaryDir | Out-Null
    Push-Location $canaryDir
    $canaryOut = & $canaryExe run --standalone --model opencode/deepseek-v4.1-flash-free#high "Reply with exactly: SETUP_CANARY_OK" 2>&1 | Out-String
    Pop-Location
    $canaryOne = ($canaryOut -replace "\r?\n", " ").Trim()
    if ($canaryOne.Length -gt 400) { $canaryOne = $canaryOne.Substring(0, 400) }
    Write-Host "Setup standalone canary: $canaryOne"
  } else {
    Write-Host "Setup standalone canary: opencode.exe not found"
  }
# Diagnostic: tiny standalone free-model call as runneradmin on this exact runner
# VM/IP, before the RDP service is started. Tells IP-level free-limit apart from
# RDP-profile/service/session issues (timestamped in the workflow log).
try {
  $canaryExe = @(
    "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe",
    "C:\npm\prefix\opencode.exe"
  ) | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
  if ($canaryExe) {
    $canaryDir = Join-Path $programDataDir "canary"
    New-Item -ItemType Directory -Force -Path $canaryDir | Out-Null
    $cOut = Join-Path $canaryDir "setup-canary.out"
    $cErr = Join-Path $canaryDir "setup-canary.err"
    Remove-Item $cOut, $cErr -Force -ErrorAction SilentlyContinue
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $cp = Start-Process -FilePath $canaryExe -ArgumentList @("run","--standalone","--model","opencode/deepseek-v4.1-flash-free#high","Reply with exactly: SETUP_CANARY_OK") -WorkingDirectory $canaryDir -NoNewWindow -PassThru -RedirectStandardOutput $cOut -RedirectStandardError $cErr
    $cDone = $cp.WaitForExit(30000)
    if (-not $cDone) { try { $cp.Kill($true) } catch {} }
    $cSec = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    $cOutText = ""
    if (Test-Path -LiteralPath $cOut) { $cOutText = (((Get-Content -Raw -LiteralPath $cOut -ErrorAction SilentlyContinue) -replace "\x1b\[[0-9;]*[A-Za-z]","") -replace "\s+"," ").Trim() }
    $cErrText = ""
    if (Test-Path -LiteralPath $cErr) { $cErrText = (((Get-Content -Raw -LiteralPath $cErr -ErrorAction SilentlyContinue) -replace "\x1b\[[0-9;]*[A-Za-z]","") -replace "\s+"," ").Trim() }
    if ($cOutText.Length -gt 160) { $cOutText = $cOutText.Substring(0,160) }
    if ($cErrText.Length -gt 220) { $cErrText = $cErrText.Substring(0,220) }
    Write-Host "Setup standalone canary done=$cDone sec=$cSec OUT=$cOutText ERR=$cErrText"
  } else {
    Write-Host "Setup standalone canary: opencode.exe not found"
  }
} catch {
  Write-Host "Setup standalone canary error: $($_.Exception.Message)"
}
if ($rdpSid) {
  try { & icacls.exe $userHome /grant "*${rdpSid}:(OI)(CI)M" /T /Q | Out-Null } catch {}
}

# ---------------------------------------------------------------------------
# OpenCode service starter (runs as the RDP user; triggered by scheduled task)
# ---------------------------------------------------------------------------
$startHelperPath = Join-Path $toolsDir "start-opencode-service.ps1"
$startHelper = @'
$ErrorActionPreference = "Continue"
$logPath = "C:\ProgramData\opencode\service-start.log"
function Write-SvcLog {
  param([string]$Message)
  try {
    New-Item -ItemType Directory -Force -Path "C:\ProgramData\opencode" | Out-Null
    Add-Content -LiteralPath $logPath -Value ("$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message") -Encoding UTF8
  } catch {}
}
Write-SvcLog "service start task begin user=$env:USERNAME profile=$env:USERPROFILE pid=$PID"
$exe = $null
foreach ($c in @(
  "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe",
  "C:\npm\prefix\opencode.exe",
  "$env:APPDATA\npm\node_modules\@opencode\cli\bin\opencode.exe"
)) {
  if (Test-Path -LiteralPath $c) { $exe = $c; break }
}
if (-not $exe) {
  try {
    $cmd = Get-Command opencode.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { $exe = $cmd.Source }
  } catch {}
}
if (-not $exe) { Write-SvcLog "ERROR: opencode executable not found"; exit 1 }

# Refresh profile configs/skills/files from ProgramData (single source of truth).
try {
  $pd = "C:\ProgramData\opencode"
  $cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
  $shareDir = Join-Path $env:USERPROFILE ".local\share\opencode"
  $stateDir = Join-Path $env:USERPROFILE ".local\state\opencode"
  New-Item -ItemType Directory -Force -Path $cfgDir, $shareDir, $stateDir, (Join-Path $env:USERPROFILE "Downloads") | Out-Null
  foreach ($name in @("opencode.json", "cli.json", "AGENTS.md")) {
    $src = Join-Path $pd $name
    if (Test-Path -LiteralPath $src) { Copy-Item -Force -LiteralPath $src -Destination (Join-Path $cfgDir $name) }
  }
  if (Test-Path -LiteralPath (Join-Path $pd "skills")) {
    Get-ChildItem -LiteralPath (Join-Path $pd "skills") -Directory | ForEach-Object {
      $dest = Join-Path (Join-Path $cfgDir "skills") $_.Name
      New-Item -ItemType Directory -Force -Path $dest | Out-Null
      & robocopy.exe $_.FullName $dest /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
    }
  }
  if (Test-Path -LiteralPath (Join-Path $pd "files")) {
    $dest = Join-Path $shareDir "files"
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    & robocopy.exe (Join-Path $pd "files") $dest /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
  }
  Write-SvcLog "profile config refreshed from ProgramData"
} catch { Write-SvcLog "config refresh error: $($_.Exception.Message)" }

try {
  $so = & $exe service status 2>&1 | Out-String
  Write-SvcLog ("status before: " + ($so -replace "`r?`n", " ").Trim())
} catch {}
try {
  $out = & $exe service start 2>&1 | Out-String
  Write-SvcLog ("service start exit=$LASTEXITCODE out=" + ($out -replace "`r?`n", " ").Trim())
} catch { Write-SvcLog "service start error: $($_.Exception.Message)" }

$svcFile = Join-Path $env:USERPROFILE ".local\state\opencode\service.json"
$found = $false
for ($i = 0; $i -lt 30; $i++) {
  if (Test-Path -LiteralPath $svcFile) { $found = $true; break }
  Start-Sleep -Seconds 2
}
Write-SvcLog "service.json present=$found path=$svcFile"
'@
[IO.File]::WriteAllText($startHelperPath, $startHelper, (New-Object System.Text.UTF8Encoding -ArgumentList $false))

$psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"

# ---------------------------------------------------------------------------
# Visible live OpenCode terminal on the RDP desktop (user startup + shortcut)
# ---------------------------------------------------------------------------
$terminalHelperPath = Join-Path $toolsDir "open-agent-terminal.ps1"
$terminalHelperSrc = Join-Path $PSScriptRoot "open-agent-terminal.ps1"
if (-not (Test-Path -LiteralPath $terminalHelperSrc)) {
  throw "Terminal helper script not found: $terminalHelperSrc"
}
Copy-Item -LiteralPath $terminalHelperSrc -Destination $terminalHelperPath -Force

$terminalArgs = "-NoProfile -ExecutionPolicy Bypass -File `"$terminalHelperPath`" -AgentNumber $AgentNumber -WorkDir `"$WorkDir`""
# Public Desktop is visible in every session/profile, including the host-suffixed RDP
# profile (C:\Users\RDP.runnervm4wwbs) that the scheduler may only create after logon.
$desktopDirs = @("C:\Users\Public\Desktop")
foreach ($u in @(Get-ChildItem "C:\Users" -Directory -ErrorAction SilentlyContinue)) {
  $desktopDirs += (Join-Path $u.FullName "Desktop")
}
$desktopDirs += (Join-Path $userHome "Desktop")
$desktopDirs = @($desktopDirs | Sort-Object -Unique | Where-Object { Test-Path -LiteralPath $_ })

function Install-TerminalShortcut {
  param([string]$LnkPath)
  try {
    $lnkDir = Split-Path -Parent $LnkPath
    New-Item -ItemType Directory -Force -Path $lnkDir | Out-Null
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($LnkPath)
    $sc.TargetPath = $psExe
    $sc.Arguments = $terminalArgs
    $sc.WorkingDirectory = $WorkDir
    $sc.WindowStyle = 3
    $sc.Description = "OpenCode agent-$AgentNumber live task terminal"
    $sc.IconLocation = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe,0"
    $sc.Save()
    Write-Host "Terminal shortcut installed: $LnkPath"
  } catch {
    Write-Host "WARNING: could not create terminal shortcut ${LnkPath}: $($_.Exception.Message)"
  }
}

foreach ($d in $desktopDirs) {
  Install-TerminalShortcut (Join-Path $d "OpenCode Live Agent $AgentNumber.lnk")
  Install-TerminalShortcut (Join-Path $d "OpenCodeAgentTerminal.lnk")
}

# Auto-open the live TUI when the RDP user logs in (their session is separate from the
# runneradmin console session). Interactive task runs in whichever session RDP owns.
$rdpTaskName = "OpenCodeRdpTerminal"
try {
  $rdpAction = New-ScheduledTaskAction -Execute $psExe -Argument $terminalArgs -WorkingDirectory $WorkDir
  $rdpTrigger = New-ScheduledTaskTrigger -AtLogOn -User $RdpUser
  $rdpPrincipal = New-ScheduledTaskPrincipal -UserId $RdpUser -LogonType Interactive -RunLevel Highest
  $rdpSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  Register-ScheduledTask -TaskName $rdpTaskName -Action $rdpAction -Trigger $rdpTrigger -Principal $rdpPrincipal -Settings $rdpSettings -Force | Out-Null
  try { Start-ScheduledTask -TaskName $rdpTaskName } catch {}
  Write-Host "Visible RDP terminal task: $rdpTaskName (user=$RdpUser)"
} catch {
  Write-Host "WARNING: could not register visible RDP terminal task: $($_.Exception.Message)"
}

# Visible terminal on the active console desktop (runneradmin). The workflow runner
# and the user-facing screen live in the console session, while OpenCodeServiceStart
# logs the RDP account into a separate disconnected session; without this task the
# live TUI only appears in that off-screen session.
$consoleUser = ""
try {
  $consoleOwner = (Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue).UserName
  if ($consoleOwner) { $consoleUser = ($consoleOwner -split '\\')[-1] }
} catch {}
if (-not $consoleUser) { $consoleUser = $env:USERNAME }
$visibleTaskName = "OpenCodeVisibleTerminal"
try {
  $visibleAction = New-ScheduledTaskAction -Execute $psExe -Argument $terminalArgs
  $visiblePrincipal = New-ScheduledTaskPrincipal -UserId $consoleUser -LogonType Interactive -RunLevel Highest
  $visibleSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  Register-ScheduledTask -TaskName $visibleTaskName -Action $visibleAction -Principal $visiblePrincipal -Settings $visibleSettings -Force | Out-Null
  Start-ScheduledTask -TaskName $visibleTaskName
  Write-Host "Visible console terminal task: $visibleTaskName (user=$consoleUser)"
} catch {
  Write-Host "WARNING: could not register visible console terminal task: $($_.Exception.Message)"
}

$svcAction = New-ScheduledTaskAction -Execute $psExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$startHelperPath`""
$svcSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 10) -MultipleInstances IgnoreNew -RestartCount 2 -RestartInterval (New-TimeSpan -Minutes 1)
$registered = $false
if ($RdpPassword) {
  try {
    Register-ScheduledTask -TaskName $startTaskName -Action $svcAction -User $RdpUser -Password $RdpPassword -RunLevel Highest -Settings $svcSettings -Force | Out-Null
    $registered = $true
  } catch {
    Write-Host "WARNING: password-logon service task registration failed: $($_.Exception.Message)"
  }
}
if (-not $registered) {
  $svcPrincipal = New-ScheduledTaskPrincipal -UserId $RdpUser -LogonType Interactive -RunLevel Limited
  Register-ScheduledTask -TaskName $startTaskName -Action $svcAction -Principal $svcPrincipal -Settings $svcSettings -Force | Out-Null
}
try { Start-ScheduledTask -TaskName $startTaskName } catch {
  Write-Host "WARNING: could not start service task now: $($_.Exception.Message)"
}

# ---------------------------------------------------------------------------
# Watchdog task (SYSTEM)
# ---------------------------------------------------------------------------
$action = New-ScheduledTaskAction -Execute $psExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$watchdogDest`""
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 6) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName

# Wait briefly for the service to come up as the RDP user.
$svcFile = Join-Path $stateDir "service.json"
$svcReady = $false
for ($i = 0; $i -lt 45; $i++) {
  if (Test-Path -LiteralPath $svcFile) { $svcReady = $true; break }
  Start-Sleep -Seconds 2
}

Write-Host "Agent number: $AgentNumber (agent-$AgentNumber)"
Write-Host "RDP profile: $userHome"
Write-Host "Model variant: opencode/deepseek-v4.1-flash-free#high"
Write-Host "Legacy VPN automation removed; no-VPN watchdog installed and started (scheduled task $taskName)."
Write-Host "Service start task: $startTaskName (registered=$registered, service.json=$svcReady)"
Write-Host "Watchdog script: $watchdogDest"
Write-Host "Checkpoint helper: $checkpointDest"
Write-Host "Visible OpenCode terminal helper: $terminalHelperPath"
Write-Host "Terminal shortcuts: public + every user profile Desktop (OpenCode Live Agent $AgentNumber.lnk, OpenCodeAgentTerminal.lnk) plus RDP logon task $rdpTaskName"
