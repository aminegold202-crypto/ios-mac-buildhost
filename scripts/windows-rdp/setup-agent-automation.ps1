param(
  [string]$PoolFile = (Join-Path $PSScriptRoot "vpngate-pool.json"),
  [string]$WatchdogFile = (Join-Path $PSScriptRoot "quota-recovery.ps1"),
  [string]$RdpUser = "RDP"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$programDataDir = "C:\ProgramData\opencode"
$toolsDir = "C:\runner-tools"
$openVpnExe = "C:\Program Files\OpenVPN\bin\openvpn.exe"
$chocoExe = "C:\ProgramData\chocolatey\bin\choco.exe"
$taskName = "OpenCodeQuotaRecovery"
$restartTaskName = "OpenCodeServiceRestart"
$restartHelperPath = Join-Path $toolsDir "oc-service-restart.ps1"

New-Item -ItemType Directory -Force -Path $programDataDir, $toolsDir | Out-Null

if (-not (Test-Path -LiteralPath $PoolFile)) {
  throw "VPN pool file not found: $PoolFile"
}
if (-not (Test-Path -LiteralPath $WatchdogFile)) {
  throw "Watchdog script not found: $WatchdogFile"
}

if (-not (Test-Path -LiteralPath $openVpnExe)) {
  if (-not (Test-Path -LiteralPath $chocoExe)) {
    throw "Chocolatey not found at $chocoExe; cannot install OpenVPN."
  }
  Write-Host "Installing OpenVPN via Chocolatey..."
  & $chocoExe install openvpn -y --no-progress --limit-output
  if ($LASTEXITCODE -ne 0) {
    throw "choco install openvpn failed (exit $LASTEXITCODE)"
  }
}
if (-not (Test-Path -LiteralPath $openVpnExe)) {
  throw "OpenVPN executable not found after install: $openVpnExe"
}

$watchdogDest = Join-Path $toolsDir "quota-recovery.ps1"
Copy-Item -LiteralPath $PoolFile -Destination (Join-Path $programDataDir "vpngate-pool.json") -Force
Copy-Item -LiteralPath $WatchdogFile -Destination $watchdogDest -Force

$parseErrors = $null
[void][System.Management.Automation.Language.Parser]::ParseFile($watchdogDest, [ref]$null, [ref]$parseErrors)
if ($parseErrors -and $parseErrors.Count -gt 0) {
  throw ("Watchdog script has PowerShell syntax errors: " + (($parseErrors | ForEach-Object { $_.Message }) -join "; "))
}

$restartHelper = @'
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
[IO.File]::WriteAllText($restartHelperPath, $restartHelper, (New-Object System.Text.UTF8Encoding($false)))

function Register-ServiceRestartTask {
  param([string]$UserName)
  try {
    $userExists = $false
    try { $userExists = [bool](Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue) } catch {}
    if (-not $userExists) {
      Write-Host "RDP user '$UserName' does not exist yet; watchdog will register the interactive restart task at runtime."
      return $false
    }
    $psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $action = New-ScheduledTaskAction -Execute $psExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$restartHelperPath`""
    $principal = New-ScheduledTaskPrincipal -UserId $UserName -LogonType Interactive -RunLevel Limited
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -MultipleInstances IgnoreNew
    Register-ScheduledTask -TaskName $restartTaskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null
    Write-Host "Registered interactive OpenCode service restart task '$restartTaskName' for user $UserName."
    return $true
  } catch {
    Write-Host "WARNING: could not register service restart task now: $($_.Exception.Message)"
    return $false
  }
}
[void](Register-ServiceRestartTask -UserName $RdpUser)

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
  if (-not (Test-Path -LiteralPath $ConfigPath)) { return $false }
  try {
    $doc = Get-Content -Raw -LiteralPath $ConfigPath -ErrorAction Stop | ConvertFrom-Json
  } catch {
    Write-Host "WARNING: could not parse OpenCode config at $ConfigPath"
    return $false
  }
  if (-not $doc) { return $false }
  if (-not $doc.PSObject.Properties['$schema']) {
    Set-Prop $doc '$schema' 'https://opencode.ai/config.json'
  }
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
  $json = $doc | ConvertTo-Json -Depth 100
  [IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding($false)))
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
  $json = $doc | ConvertTo-Json -Depth 50
  [IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding($false)))
}

Set-FullOpenCodePermissions -ConfigPath (Join-Path $programDataDir "opencode.json") | Out-Null
Set-AutoAcceptCliConfig -ConfigPath (Join-Path $programDataDir "cli.json")
Set-AutoAcceptCliConfig -ConfigPath (Join-Path $env:USERPROFILE ".config\opencode\cli.json")
$userConfigs = @()
$userConfigs += (Join-Path $env:USERPROFILE ".config\opencode\opencode.json")
if (Test-Path -LiteralPath "C:\Users\RDP") {
  $userConfigs += "C:\Users\RDP\.config\opencode\opencode.json"
}
if (Test-Path -LiteralPath ("C:\Users\" + $RdpUser)) {
  $userConfigs += ("C:\Users\" + $RdpUser + "\.config\opencode\opencode.json")
}
foreach ($cfg in @($userConfigs | Select-Object -Unique)) {
  Set-AutoAcceptCliConfig -ConfigPath (Join-Path (Split-Path -Parent $cfg) "cli.json")
  if (Test-Path -LiteralPath $cfg) {
    Set-FullOpenCodePermissions -ConfigPath $cfg | Out-Null
  }
}

$psExe = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
$action = New-ScheduledTaskAction -Execute $psExe -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$toolsDir\quota-recovery.ps1`""
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit (New-TimeSpan -Hours 12) -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew
Register-ScheduledTask -TaskName $taskName -Action $action -Principal $principal -Settings $settings -Force | Out-Null
Start-ScheduledTask -TaskName $taskName

Write-Host "OpenVPN ready: $openVpnExe"
Write-Host "OpenCode service restart helper: $restartHelperPath"
Write-Host "Quota recovery watchdog installed and started (scheduled task $taskName)."
Write-Host "VPN pool entries: $((Get-Content -Raw -LiteralPath (Join-Path $programDataDir 'vpngate-pool.json') | ConvertFrom-Json).servers.Count)"
