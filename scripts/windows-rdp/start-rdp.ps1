$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$event = Get-Content -Raw $env:GITHUB_EVENT_PATH | ConvertFrom-Json
$rdpUser = $event.inputs.username
$rdpPass = $event.inputs.password
if ([string]::IsNullOrWhiteSpace($rdpUser)) { $rdpUser = "RDP" }
if ([string]::IsNullOrWhiteSpace($rdpPass)) { throw "RDP password input is empty." }
Write-Output "::add-mask::$rdpPass"

$root = "C:\runner-tools"
$logs = "$root\logs"
New-Item -ItemType Directory -Force $root, $logs | Out-Null

function Write-Log {
  param([Parameter(Position=0, ValueFromRemainingArguments=$true)]$Message)
  try {
    $line = ($Message | ForEach-Object { "$_" }) -join " "
    Add-Content -LiteralPath "C:\runner-tools\logs\rdp.log" -Value ("$(Get-Date -Format o) $line")
  } catch {}
}

Write-Log "Configuring Windows RDP..."

$securePass = ConvertTo-SecureString $rdpPass -AsPlainText -Force
$existingUser = Get-LocalUser -Name $rdpUser -ErrorAction SilentlyContinue
try {
  if ($existingUser) {
    Set-LocalUser -Name $rdpUser -Password $securePass -PasswordNeverExpires $true
  } else {
    New-LocalUser -Name $rdpUser -Password $securePass -FullName $rdpUser -PasswordNeverExpires -AccountNeverExpires | Out-Null
  }
} catch {
  throw "Failed to create/update RDP account. Ensure the password meets Windows complexity requirements. $_"
}
Enable-LocalUser -Name $rdpUser | Out-Null
foreach ($group in @("Remote Desktop Users", "Administrators")) {
  try {
    Add-LocalGroupMember -Group $group -Member $rdpUser -ErrorAction Stop
  } catch {
    # Already a member or group unavailable.
  }
}

Set-ItemProperty `
  -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' `
  -Name 'fDenyTSConnections' `
  -Value 0

Set-ItemProperty `
  -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' `
  -Name 'UserAuthentication' `
  -Value 0

Set-Service -Name TermService -StartupType Automatic
try {
  Restart-Service -Name TermService -Force -ErrorAction Stop
} catch {
  Start-Service -Name TermService
}

Remove-NetFirewallRule `
  -DisplayName "Public RDP 3389" `
  -ErrorAction SilentlyContinue

New-NetFirewallRule `
  -DisplayName "Public RDP 3389" `
  -Direction Inbound `
  -Protocol TCP `
  -LocalPort 3389 `
  -Action Allow | Out-Null

$listening = $false
for ($i = 0; $i -lt 15; $i++) {
  $conn = Get-NetTCPConnection -LocalPort 3389 -State Listen -ErrorAction SilentlyContinue
  if ($conn) {
    $listening = $true
    break
  }
  Start-Sleep -Seconds 1
}
if (-not $listening) {
  throw "RDP listener did not start on port 3389."
}
Write-Log "RDP listener is up on port 3389."

Write-Log "Disabling sleep, display timeout, and screen lock..."
powercfg /change standby-timeout-ac 0
powercfg /change monitor-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
powercfg /change disk-timeout-ac 0
powercfg /hibernate off 2>$null

Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'ScreenSaveActive' -Value '0'
Set-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'ScreenSaveTimeOut' -Value '0'
try {
  New-Item -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Force -ErrorAction Stop | Out-Null
  Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'InactivityTimeoutSecs' -Value 0 -ErrorAction Stop
} catch {
  Write-Log "Machine inactivity policy update skipped (not fatal)."
}

$keepAwakeScript = @'
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class SleepGuard {
  [DllImport("kernel32.dll", SetLastError=true)]
  public static extern uint SetThreadExecutionState(uint esFlags);
  public static void KeepAwake() {
    SetThreadExecutionState(0x80000000 | 0x00000001 | 0x00000002);
  }
}
"@
while ($true) {
  [SleepGuard]::KeepAwake()
  Start-Sleep -Seconds 60
}
'@
Set-Content -Path "$root\keepawake.ps1" -Value $keepAwakeScript -Encoding ascii
$keepAwake = Start-Process `
  -FilePath "powershell" `
  -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$root\keepawake.ps1") `
  -PassThru `
  -WindowStyle Hidden
Write-Log "Keep-awake PID: $($keepAwake.Id)"

Write-Log "Configuring Command Prompt taskbar pin..."

$pinScript = @'
$ErrorActionPreference = "SilentlyContinue"
for ($i = 0; $i -lt 90; $i++) {
  if (Get-Process explorer -ErrorAction SilentlyContinue) { break }
  Start-Sleep -Seconds 1
}
Start-Sleep -Seconds 3
$pinDir = Join-Path $env:APPDATA "Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar"
New-Item -ItemType Directory -Force -Path $pinDir | Out-Null
$pinnedLnk = Join-Path $pinDir "Command Prompt.lnk"
if (-not (Test-Path $pinnedLnk)) {
  for ($try = 0; $try -lt 12; $try++) {
    $ws = New-Object -ComObject WScript.Shell
    $tmpLnk = Join-Path $env:TEMP ("cmd-pin-" + [guid]::NewGuid().ToString("N") + ".lnk")
    $lnk = $ws.CreateShortcut($tmpLnk)
    $lnk.TargetPath = "$env:SystemRoot\System32\cmd.exe"
    $lnk.WorkingDirectory = "%USERPROFILE%"
    $lnk.IconLocation = "$env:SystemRoot\System32\cmd.exe,0"
    $lnk.Description = "Command Prompt"
    $lnk.Save()
    $sh = New-Object -ComObject Shell.Application
    $item = $sh.Namespace((Split-Path $tmpLnk)).ParseName((Split-Path $tmpLnk -Leaf))
    if ($item) { $item.InvokeVerb("taskbarpin") }
    Remove-Item $tmpLnk -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 2
    if (Test-Path $pinnedLnk) { break }
    Start-Sleep -Seconds 3
  }
}
'@
Set-Content -Path "$root\pin-cmd.ps1" -Value $pinScript -Encoding ascii

$startupDir = "C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp"
New-Item -ItemType Directory -Force -Path $startupDir | Out-Null
$pinVbs = @'
Set sh = CreateObject("WScript.Shell")
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""C:\runner-tools\pin-cmd.ps1""", 0, False
'@
Set-Content -Path (Join-Path $startupDir "pin-cmd.vbs") -Value $pinVbs -Encoding ascii

try {
  Start-Process -FilePath "powershell" -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-File", "$root\pin-cmd.ps1") -WindowStyle Hidden | Out-Null
} catch {
  Write-Log "Immediate taskbar pin skipped (not fatal)."
}

Write-Log "Downloading OpenPort core..."
$coreExe = "$root\openport-core.exe"
Invoke-WebRequest `
  -Uri "https://openport.pw/client/openport-core.exe" `
  -OutFile $coreExe `
  -TimeoutSec 60 `
  -UseBasicParsing
Unblock-File -Path $coreExe -ErrorAction SilentlyContinue

try {
  $sums = (Invoke-WebRequest `
    -Uri "https://openport.pw/checksums.sha256" `
    -TimeoutSec 30 `
    -UseBasicParsing).Content
  $hashLine = ($sums -split "`r?`n" | Where-Object { $_ -match 'openport-core\.exe$' } | Select-Object -First 1)
  if (-not $hashLine) { throw "openport-core.exe checksum entry not found." }
  $expectedHash = (($hashLine.Trim() -split '\s+')[0]).ToLower()
  $actualHash = (Get-FileHash -Path $coreExe -Algorithm SHA256).Hash.ToLower()
  if ($expectedHash -ne $actualHash) { throw "openport-core.exe SHA-256 mismatch." }
  Write-Log "OpenPort core verified (SHA-256)."
} catch {
  Remove-Item -Force $coreExe -ErrorAction SilentlyContinue
  throw "Failed to verify OpenPort core: $_"
}

$openportApi = "https://openport.pw"

function Invoke-OpenPortApi {
  param([string]$Path, [string]$Body = "{}", [int]$TimeoutSec = 10)
  return Invoke-RestMethod `
    -Uri "$openportApi$Path" `
    -Method Post `
    -Body $Body `
    -ContentType "application/json; charset=utf-8" `
    -TimeoutSec $TimeoutSec
}

$clientId = $null
$clientToken = $null
$remotePort = $null
$serverHost = $null
$controlPort = $null

for ($attempt = 1; $attempt -le 5 -and -not $clientId; $attempt++) {
  try {
    $reg = Invoke-OpenPortApi -Path "/api/register" -Body "{}" -TimeoutSec 15
    if ($reg.status -eq "ok" -and $reg.client_id -and $reg.token -and $reg.remote_port) {
      $clientId = [string]$reg.client_id
      $clientToken = [string]$reg.token
      $remotePort = [int]$reg.remote_port
      Write-Output "::add-mask::$clientToken"
      Write-Log "OpenPort account registered (unique port $remotePort)."
    } else {
      Write-Log "OpenPort register attempt $attempt returned unexpected status: $($reg.status)"
    }
  } catch {
    Write-Log "OpenPort register attempt $attempt failed: $($_.Exception.Message)"
  }
  if (-not $clientId) { Start-Sleep -Seconds 3 }
}
if (-not $clientId) { throw "OpenPort registration failed." }

$connectBody = @{
  client_id = $clientId
  token = $clientToken
  protocol = "tcp"
  local_port = 3389
} | ConvertTo-Json -Compress
$connectAttempts = 0
while (-not $serverHost -and $connectAttempts -lt 5) {
  $connectAttempts++
  try {
    $conn = Invoke-OpenPortApi -Path "/api/connect" -Body $connectBody -TimeoutSec 15
    if ($conn.status -eq "ok" -and $conn.remote_port -and $conn.control_port) {
      $remotePort = [int]$conn.remote_port
      $controlPort = [int]$conn.control_port
      $serverHost = if ($conn.server_host) { [string]$conn.server_host } else { "openport.pw" }
    } else {
      Write-Log "OpenPort connect attempt $connectAttempts returned status: $($conn.status)"
    }
  } catch {
    Write-Log "OpenPort connect attempt $connectAttempts failed: $($_.Exception.Message)"
  }
  if (-not $serverHost) { Start-Sleep -Seconds 3 }
}
if (-not $serverHost) { throw "OpenPort connect failed." }

$configPath = "$root\openport-rdp.toml"
$configLines = @(
  '[client]',
  "remote_addr = `"$($serverHost):$($controlPort)`"",
  'heartbeat_timeout = 40',
  '',
  '[client.transport]',
  'type = "tcp"',
  '[client.transport.tcp]',
  'nodelay = true',
  'keepalive_secs = 20',
  'keepalive_interval = 5',
  '',
  "[client.services.$clientId]",
  'type = "tcp"',
  "token = `"$clientToken`"",
  'local_addr = "127.0.0.1:3389"',
  'nodelay = true'
)
Set-Content -Path $configPath -Value $configLines -Encoding ascii

$coreAttempt = 0
function Start-OpenPortCore {
  $script:coreAttempt++
  $coreOut = "$logs\openport-$($script:coreAttempt).out"
  $coreErr = "$logs\openport-$($script:coreAttempt).err"
  Remove-Item -Force $coreOut, $coreErr -ErrorAction SilentlyContinue
  $proc = Start-Process `
    -FilePath $coreExe `
    -ArgumentList @($configPath) `
    -PassThru `
    -WindowStyle Hidden `
    -RedirectStandardOutput $coreOut `
    -RedirectStandardError $coreErr
  return [pscustomobject]@{
    Process = $proc
    OutFile = $coreOut
    ErrFile = $coreErr
  }
}

function Show-CoreLogs {
  param($Core)
  foreach ($file in @($Core.OutFile, $Core.ErrFile)) {
    try {
      if (Test-Path $file) {
        $tail = Get-Content -Path $file -Tail 5 -ErrorAction SilentlyContinue
        if ($tail) {
          Write-Log "--- $file ---"
          Write-Log ($tail -join "`n")
        }
      }
    } catch {}
  }
}

function Test-PublicRdp {
  param([string]$HostName, [int]$Port)
  $client = $null
  try {
    $client = New-Object System.Net.Sockets.TcpClient
    $async = $client.BeginConnect($HostName, $Port, $null, $null)
    if (-not ($async.AsyncWaitHandle.WaitOne(4000) -and $client.Connected)) {
      return $false
    }
    $stream = $client.GetStream()
    $stream.ReadTimeout = 4000
    $stream.WriteTimeout = 4000
    $request = [byte[]]@(
      0x03, 0x00, 0x00, 0x13,
      0x0E, 0xE0, 0x00, 0x00, 0x00, 0x00, 0x00,
      0x01, 0x00, 0x08, 0x00, 0x03, 0x00, 0x00, 0x00
    )
    $stream.Write($request, 0, $request.Length)
    $stream.Flush()
    $buffer = New-Object byte[] 128
    $count = 0
    $deadline = (Get-Date).AddSeconds(4)
    while ($count -lt 4 -and (Get-Date) -lt $deadline) {
      $read = $stream.Read($buffer, $count, $buffer.Length - $count)
      if ($read -le 0) { break }
      $count += $read
    }
    if ($count -ge 4 -and $buffer[0] -eq 0x03) {
      $tpktLength = ([int]$buffer[2] -shl 8) -bor [int]$buffer[3]
      while ($count -lt $tpktLength -and $count -lt $buffer.Length -and (Get-Date) -lt $deadline) {
        $read = $stream.Read($buffer, $count, [Math]::Min($buffer.Length - $count, $tpktLength - $count))
        if ($read -le 0) { break }
        $count += $read
      }
      if ($tpktLength -ge 11 -and $count -ge 11 -and $buffer[5] -eq 0xD0) {
        $hex = ($buffer[0..([Math]::Min($count - 1, 23))] | ForEach-Object { $_.ToString("X2") }) -join " "
        Write-Log "RDP negotiation through public tunnel OK ($count bytes): $hex"
        return $true
      }
    }
    return $false
  } catch {
    return $false
  } finally {
    if ($client) { try { $client.Close() } catch {} }
  }
}

function Show-RdpReady {
  $address = "$($serverHost):$($remotePort)"
  Write-Log "PUBLIC WINDOWS RDP READY: $address (username: $rdpUser)"
  try {
    if ($env:GITHUB_TOKEN -and $env:GITHUB_REPOSITORY -and $env:GITHUB_RUN_ID -and $env:GITHUB_JOB) {
      $headers = @{
        Authorization = "Bearer $env:GITHUB_TOKEN"
        Accept = "application/vnd.github+json"
        "X-GitHub-Api-Version" = "2022-11-28"
      }
      $jobsResp = Invoke-RestMethod -Headers $headers -Uri "https://api.github.com/repos/$($env:GITHUB_REPOSITORY)/actions/runs/$($env:GITHUB_RUN_ID)/jobs?per_page=100" -TimeoutSec 15
      $job = $jobsResp.jobs | Where-Object { $_.status -eq "in_progress" -and $_.name -eq $env:GITHUB_JOB } | Select-Object -First 1
      if ($job) {
        $body = @{ output = @{ title = $address; summary = $address } } | ConvertTo-Json -Depth 5 -Compress
        Invoke-RestMethod -Method Patch -Headers $headers -Uri "https://api.github.com/repos/$($env:GITHUB_REPOSITORY)/check-runs/$($job.id)" -Body $body -ContentType "application/json" -TimeoutSec 15 | Out-Null
      }
    }
  } catch {}
  Write-Output "::notice::$address"
  try {
    if ($env:GITHUB_STEP_SUMMARY) {
      Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value $address
    }
  } catch {}
  Write-Output $address
}

function Test-RdpSessionActive {
  $lines = $null
  try {
    $lines = & $qwinsta 2>$null
  } catch {
    return $false
  }
  if (-not $lines) { return $false }
  foreach ($line in $lines) {
    if ($line -match '^\s*>?\s*(\S+)\s+(\S+)\s+(\d+)\s+(Active|Disc)\b') {
      $sessionName = $Matches[1]
      $sessionState = $Matches[4]
      if ($sessionName -like 'rdp-tcp#*' -and $sessionState -eq 'Active') {
        return $true
      }
    }
  }
  return $false
}

$qwinsta = "$env:SystemRoot\System32\qwinsta.exe"

Write-Log "Starting OpenPort tunnel..."
$core = $null
for ($attempt = 1; $attempt -le 5 -and -not $core; $attempt++) {
  $candidate = Start-OpenPortCore
  Start-Sleep -Seconds 2
  if ($candidate.Process.HasExited) {
    Write-Log "OpenPort core start attempt $attempt failed (exit $($candidate.Process.ExitCode))."
    Show-CoreLogs -Core $candidate
  } else {
    $core = $candidate
  }
}
if (-not $core) {
  try {
    $releaseBody = @{ client_id = $clientId; token = $clientToken } | ConvertTo-Json -Compress
    Invoke-OpenPortApi -Path "/api/release" -Body $releaseBody -TimeoutSec 4 | Out-Null
  } catch {}
  throw "OpenPort tunnel process failed to start."
}

$rdpReady = $false
for ($i = 0; $i -lt 15 -and -not $core.Process.HasExited; $i++) {
  if (Test-PublicRdp -HostName $serverHost -Port $remotePort) {
    $rdpReady = $true
    break
  }
  Start-Sleep -Seconds 1
}
if ($rdpReady) {
  Write-Log "Public RDP endpoint is reachable through the tunnel."
} else {
  Write-Log "Warning: public RDP check did not succeed yet; tunnel will keep retrying."
}
Show-RdpReady
$address = "$($serverHost):$($remotePort)"

$start = Get-Date
$lastLog = Get-Date
$lastHeartbeat = Get-Date
$lastAddressPrint = Get-Date
$rdpConnectedOnce = $false
$disconnectedSince = $null

try {
  while ($true) {
    Start-Sleep -Seconds 5
    $now = Get-Date

    if (($now - $lastAddressPrint).TotalSeconds -ge 30) {
      $lastAddressPrint = $now
      Write-Output $address
    }

    if (((Get-Date) - $lastHeartbeat).TotalSeconds -ge 15) {
      $lastHeartbeat = Get-Date
      try {
        $hbBody = @{ client_id = $clientId; token = $clientToken } | ConvertTo-Json -Compress
        Invoke-OpenPortApi -Path "/api/heartbeat" -Body $hbBody -TimeoutSec 4 | Out-Null
      } catch {}
    }

    if ($keepAwake.HasExited) {
      $keepAwake = Start-Process `
        -FilePath "powershell" `
        -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$root\keepawake.ps1") `
        -PassThru `
        -WindowStyle Hidden
      Write-Log "$($now.ToString('o')) Restarted keep-awake PID: $($keepAwake.Id)"
    }

    if (-not $core -or $core.Process.HasExited) {
      $exitCode = if ($core) { $core.Process.ExitCode } else { "none" }
      Write-Log "$($now.ToString('o')) OpenPort core exited (exit $exitCode). Restarting..."
      if ($core) { Show-CoreLogs -Core $core }
      try {
        $candidate = Start-OpenPortCore
        Start-Sleep -Seconds 2
        if ($candidate.Process.HasExited) {
          Write-Log "$((Get-Date).ToString('o')) OpenPort restart failed (exit $($candidate.Process.ExitCode))."
          Show-CoreLogs -Core $candidate
          $core = $candidate
        } else {
          $core = $candidate
          Write-Log "$((Get-Date).ToString('o')) OpenPort tunnel process restarted (PID $($core.Process.Id)); address unchanged: ${serverHost}:${remotePort}"
        }
      } catch {
        Write-Log "$((Get-Date).ToString('o')) OpenPort restart error: $($_.Exception.Message)"
        $core = $null
      }
    }

    $active = Test-RdpSessionActive
    if ($active) {
      if (-not $rdpConnectedOnce) {
        Write-Log "$((Get-Date).ToString('o')) RDP session connected."
        $rdpConnectedOnce = $true
      }
      $disconnectedSince = $null
    } elseif ($rdpConnectedOnce) {
      if (-not $disconnectedSince) {
        $disconnectedSince = Get-Date
        Write-Log "$((Get-Date).ToString('o')) RDP session is no longer active; waiting for reconnect or shutdown..."
      }
      if (((Get-Date) - $disconnectedSince).TotalSeconds -ge 30) {
        Write-Log "$((Get-Date).ToString('o')) RDP session closed; stopping job."
        break
      }
    }

    if (((Get-Date) - $lastLog).TotalSeconds -ge 120) {
      $lastLog = Get-Date
      $mins = [int]((Get-Date) - $start).TotalMinutes
      $state = if ($active) { "active" } elseif ($rdpConnectedOnce) { "disconnected-waiting" } else { "waiting-for-first-login" }
      Write-Log "$((Get-Date).ToString('o')) RDP alive ${mins}m; state: $state; address: ${serverHost}:${remotePort}; core PID: $($core.Process.Id)"
    }
  }
} finally {
  if ($core -and $core.Process -and -not $core.Process.HasExited) {
    try { Stop-Process -Id $core.Process.Id -Force -ErrorAction SilentlyContinue } catch {}
  }
  if ($keepAwake -and -not $keepAwake.HasExited) {
    try { Stop-Process -Id $keepAwake.Id -Force -ErrorAction SilentlyContinue } catch {}
  }
  try {
    $releaseBody = @{ client_id = $clientId; token = $clientToken } | ConvertTo-Json -Compress
    Invoke-OpenPortApi -Path "/api/release" -Body $releaseBody -TimeoutSec 4 | Out-Null
    Write-Log "OpenPort tunnel released."
  } catch {
    Write-Log "OpenPort release request failed (not fatal)."
  }
  Remove-Item -Force $configPath -ErrorAction SilentlyContinue
}

Write-Log "RDP session ended; workflow exiting."
exit 0
