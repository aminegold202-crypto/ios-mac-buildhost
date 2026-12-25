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

$script:logSeq = 0
$script:currentRdpAddress = ""
$script:currentSshAddress = ""
$script:ownJobId = $null
$script:ownCheckRunUrl = $null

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

# ---------------------------------------------------------------------------
# OpenSSH Server (public SSH with RDP username/password + phone agent key)
# ---------------------------------------------------------------------------
function Configure-OpenSshServer {
  $sshdExe = "$env:SystemRoot\System32\OpenSSH\sshd.exe"
  if (-not (Test-Path $sshdExe)) {
    Write-Log "Installing OpenSSH Server capability..."
    Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0 | Out-Null
  }
  if (-not (Test-Path $sshdExe)) {
    throw "OpenSSH Server installation failed."
  }

  Set-Service -Name sshd -StartupType Automatic
  try {
    Start-Service -Name sshd -ErrorAction Stop
  } catch {
    Restart-Service -Name sshd -Force -ErrorAction SilentlyContinue
  }

  $cfg = "$env:ProgramData\ssh\sshd_config"
  if (-not (Test-Path $cfg)) { throw "sshd_config not found." }
  $lines = @(Get-Content -Path $cfg)
  $lines = $lines | ForEach-Object {
    if ($_ -match '^\s*#?\s*PasswordAuthentication\s+') { 'PasswordAuthentication yes' }
    elseif ($_ -match '^\s*#?\s*PubkeyAuthentication\s+') { 'PubkeyAuthentication yes' }
    else { $_ }
  }
  Set-Content -Path $cfg -Value $lines -Encoding ascii
  if (-not (Select-String -Path $cfg -Pattern '^\s*PasswordAuthentication\s+yes' -Quiet)) {
    Add-Content -Path $cfg -Value 'PasswordAuthentication yes' -Encoding ascii
  }
  if (-not (Select-String -Path $cfg -Pattern '^\s*PubkeyAuthentication\s+yes' -Quiet)) {
    Add-Content -Path $cfg -Value 'PubkeyAuthentication yes' -Encoding ascii
  }

  New-Item -Path 'HKLM:\SOFTWARE\OpenSSH' -Force | Out-Null
  New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell `
    -Value "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" `
    -PropertyType String -Force | Out-Null

  $authFile = "$env:ProgramData\ssh\administrators_authorized_keys"
  $keyLine = 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIE1joIgHWukkle7CD4tM65WJ5Dg5N5cPdpPK7+cYl9w1 opencode-rdp-agent'
  $existing = ""
  if (Test-Path $authFile) {
    $existing = Get-Content -Path $authFile -Raw -ErrorAction SilentlyContinue
  }
  if (-not $existing -or $existing -notlike "*$keyLine*") {
    Add-Content -Path $authFile -Value $keyLine -Encoding ascii
  }
  & icacls.exe $authFile /inheritance:r /grant "*S-1-5-18:F" /grant "*S-1-5-32-544:F" | Out-Null

  Restart-Service -Name sshd -Force
  Remove-NetFirewallRule -DisplayName "Public SSH 22" -ErrorAction SilentlyContinue
  New-NetFirewallRule -DisplayName "Public SSH 22" -Direction Inbound -Protocol TCP -LocalPort 22 -Action Allow | Out-Null

  $sshListening = $false
  for ($i = 0; $i -lt 15; $i++) {
    $conn = Get-NetTCPConnection -LocalPort 22 -State Listen -ErrorAction SilentlyContinue
    if ($conn) {
      $sshListening = $true
      break
    }
    Start-Sleep -Seconds 1
  }
  if (-not $sshListening) {
    throw "SSH listener did not start on port 22."
  }
  Write-Log "OpenSSH Server listener is up on port 22 (password + agent key enabled)."
}

Write-Log "Configuring OpenSSH Server..."
Configure-OpenSshServer

# ---------------------------------------------------------------------------
# GitHub check-run display / IP claim coordination
# ---------------------------------------------------------------------------
$backends = @{
  openport = @{ Name = "openport"; IP = "13.143.243.147" }
  tunel = @{ Name = "tunel"; IP = "3.0.93.23" }
  freefrp = @{ Name = "freefrp"; IP = "140.238.31.98" }
  pinggy = @{ Name = "pinggy"; IP = "213.109.192.63" }
}
$backendOrder = @("openport", "tunel", "freefrp", "pinggy")

$repo = $env:GITHUB_REPOSITORY
$runId = $env:GITHUB_RUN_ID
$jobName = $env:GITHUB_JOB
$ghHeaders = @{
  Authorization = "Bearer $($env:GITHUB_TOKEN)"
  Accept = "application/vnd.github+json"
  "X-GitHub-Api-Version" = "2022-11-28"
}

function Initialize-OwnJob {
  if (-not ($env:GITHUB_TOKEN -and $repo -and $runId)) { return $false }
  for ($attempt = 0; $attempt -lt 8 -and -not $script:ownJobId; $attempt++) {
    try {
      $jobsResp = Invoke-RestMethod -Headers $ghHeaders -Uri "https://api.github.com/repos/$repo/actions/runs/$runId/jobs?per_page=100" -TimeoutSec 20
      $jobs = @($jobsResp.jobs)
      $job = $jobs | Where-Object { $_.status -eq "in_progress" -and $jobName -and $_.name -eq $jobName } | Select-Object -First 1
      if (-not $job) { $job = $jobs | Where-Object { $_.status -eq "in_progress" } | Select-Object -First 1 }
      if ($job) {
        $script:ownJobId = [long]$job.id
        $script:ownCheckRunUrl = $job.check_run_url
        if (-not $script:ownCheckRunUrl) {
          $script:ownCheckRunUrl = "https://api.github.com/repos/$repo/check-runs/$($job.id)"
        }
        return $true
      }
    } catch {}
    Start-Sleep -Seconds 2
  }
  return $false
}

function Set-CheckRunOutput {
  param([string]$Title, [string]$Summary)
  if (-not $script:ownCheckRunUrl) { return }
  try {
    $body = @{ output = @{ title = $Title; summary = $Summary } } | ConvertTo-Json -Depth 5 -Compress
    Invoke-RestMethod -Method Patch -Headers $ghHeaders -Uri $script:ownCheckRunUrl -Body $body -ContentType "application/json" -TimeoutSec 15 | Out-Null
  } catch {
    Write-Log "Check-run update failed: $($_.Exception.Message)"
  }
}

function Get-UsedClaims {
  $claims = @()
  if (-not ($env:GITHUB_TOKEN -and $repo)) { return $claims }
  try {
    $runsResp = Invoke-RestMethod -Headers $ghHeaders -Uri "https://api.github.com/repos/$repo/actions/workflows/windows-rdp.yml/runs?status=in_progress&per_page=100" -TimeoutSec 20
  } catch {
    return $claims
  }
  foreach ($r in @($runsResp.workflow_runs)) {
    if (-not $r -or -not $r.id) { continue }
    try {
      $jobsResp = Invoke-RestMethod -Headers $ghHeaders -Uri "https://api.github.com/repos/$repo/actions/runs/$($r.id)/jobs?per_page=100" -TimeoutSec 20
      foreach ($j in @($jobsResp.jobs)) {
        if (-not $j -or $j.status -ne "in_progress") { continue }
        if ($j.name -notmatch "windows") { continue }
        $crUrl = $j.check_run_url
        if (-not $crUrl) { $crUrl = "https://api.github.com/repos/$repo/check-runs/$($j.id)" }
        try {
          $cr = Invoke-RestMethod -Headers $ghHeaders -Uri $crUrl -TimeoutSec 20
        } catch { continue }
        $raw = "$($cr.output.title)`n$($cr.output.summary)"
        $ips = @()
        foreach ($m in [regex]::Matches($raw, '\b(?:\d{1,3}\.){3}\d{1,3}\b')) {
          $parts = $m.Value.Split(".")
          $valid = $true
          foreach ($p in $parts) {
            if ([int]$p -lt 0 -or [int]$p -gt 255) { $valid = $false }
          }
          if ($valid -and $ips -notcontains $m.Value) { $ips += $m.Value }
        }
        if ($ips.Count -gt 0) {
          $claims += [pscustomobject]@{
            RunId = [long]$r.id
            JobId = [long]$j.id
            CheckRunUrl = $crUrl
            Ips = $ips
            Raw = $raw
          }
        }
      }
    } catch {}
  }
  return $claims
}

function Claim-PublicIp {
  param([string[]]$Failed = @())
  while ($true) {
    $used = @{}
    foreach ($c in @(Get-UsedClaims)) {
      if ($script:ownJobId -and $c.JobId -eq $script:ownJobId) { continue }
      foreach ($ip in $c.Ips) { $used[$ip] = $true }
    }

    $candidate = $null
    foreach ($name in $backendOrder) {
      $ip = $backends[$name].IP
      if ($Failed -contains $ip) { continue }
      if (-not $used.ContainsKey($ip)) { $candidate = $name; break }
    }
    if (-not $candidate) {
      Write-Log "All distinct public IPs are currently in use; waiting for a free backend..."
      Start-Sleep -Seconds 15
      continue
    }

    $candidateIp = $backends[$candidate].IP
    Set-CheckRunOutput $candidateIp $candidateIp
    if (-not $script:ownJobId) {
      return [pscustomobject]@{ Name = $candidate; IP = $candidateIp }
    }
    Start-Sleep -Seconds 6

    $conflict = $false
    foreach ($c in @(Get-UsedClaims)) {
      if ($c.JobId -eq $script:ownJobId) { continue }
      if ($c.Ips -contains $candidateIp) {
        if ($c.JobId -lt $script:ownJobId) { $conflict = $true }
      }
    }
    if ($conflict) {
      Write-Log "IP claim conflict for $candidateIp; selecting another backend."
      continue
    }
    return [pscustomobject]@{ Name = $candidate; IP = $candidateIp }
  }
}

# ---------------------------------------------------------------------------
# Tunnel helpers
# ---------------------------------------------------------------------------
$sshExe = "$env:SystemRoot\System32\OpenSSH\ssh.exe"

function Start-TrackedProcess {
  param([string]$FilePath, [string[]]$ArgumentList, [string]$Tag)
  $script:logSeq++
  $out = "$logs\$Tag-$($script:logSeq).out"
  $err = "$logs\$Tag-$($script:logSeq).err"
  Remove-Item -Force $out, $err -ErrorAction SilentlyContinue
  $proc = Start-Process `
    -FilePath $FilePath `
    -ArgumentList $ArgumentList `
    -PassThru `
    -WindowStyle Hidden `
    -RedirectStandardOutput $out `
    -RedirectStandardError $err
  return [pscustomobject]@{ Process = $proc; OutFile = $out; ErrFile = $err; StartedAt = Get-Date }
}

function Stop-TrackedProcess {
  param($Tracked)
  if ($Tracked -and $Tracked.Process -and -not $Tracked.Process.HasExited) {
    try {
      & taskkill.exe /T /F /PID $Tracked.Process.Id 2>$null | Out-Null
    } catch {}
    try { Stop-Process -Id $Tracked.Process.Id -Force -ErrorAction SilentlyContinue } catch {}
  }
}

function Get-TrackedOutput {
  param($Tracked)
  $txt = ""
  try { $txt += (Get-Content -Raw -Path $Tracked.OutFile -ErrorAction SilentlyContinue) } catch {}
  try { $txt += "`n" + (Get-Content -Raw -Path $Tracked.ErrFile -ErrorAction SilentlyContinue) } catch {}
  return $txt
}

function Test-TcpPublic {
  param([string]$HostName, [int]$Port, [int]$TimeoutMs = 4000)
  $client = $null
  try {
    $client = New-Object System.Net.Sockets.TcpClient
    $async = $client.BeginConnect($HostName, $Port, $null, $null)
    if (-not ($async.AsyncWaitHandle.WaitOne($TimeoutMs) -and $client.Connected)) {
      return $false
    }
    return $true
  } catch {
    return $false
  } finally {
    if ($client) { try { $client.Close() } catch {} }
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

function Test-PublicSsh {
  param([string]$HostName, [int]$Port)
  $client = $null
  try {
    $client = New-Object System.Net.Sockets.TcpClient
    $async = $client.BeginConnect($HostName, $Port, $null, $null)
    if (-not ($async.AsyncWaitHandle.WaitOne(5000) -and $client.Connected)) {
      return $false
    }
    $stream = $client.GetStream()
    $stream.ReadTimeout = 5000
    $stream.WriteTimeout = 5000
    $probe = [System.Text.Encoding]::ASCII.GetBytes("SSH-2.0-Probe`r`n")
    $stream.Write($probe, 0, $probe.Length)
    $stream.Flush()
    $buffer = New-Object byte[] 128
    $count = 0
    $deadline = (Get-Date).AddSeconds(5)
    while ($count -lt 4 -and (Get-Date) -lt $deadline) {
      $read = $stream.Read($buffer, $count, $buffer.Length - $count)
      if ($read -le 0) { break }
      $count += $read
    }
    $text = [System.Text.Encoding]::ASCII.GetString($buffer, 0, $count)
    return ($text -match '^SSH-')
  } catch {
    return $false
  } finally {
    if ($client) { try { $client.Close() } catch {} }
  }
}

function Test-TunnelEndpoints {
  param($Tunnel, [int]$Attempts = 15, [int]$DelaySec = 2)
  for ($i = 0; $i -lt $Attempts; $i++) {
    $rdpOk = Test-PublicRdp -HostName $Tunnel.RdpHost -Port $Tunnel.RdpPort
    $sshOk = Test-PublicSsh -HostName $Tunnel.SshHost -Port $Tunnel.SshPort
    if ($rdpOk -and $sshOk) {
      Write-Log "Public endpoints verified: RDP $($Tunnel.RdpHost):$($Tunnel.RdpPort), SSH $($Tunnel.SshHost):$($Tunnel.SshPort)"
      return $true
    }
    Start-Sleep -Seconds $DelaySec
  }
  return $false
}

# ---------------------------------------------------------------------------
# Backend: OpenPort (two accounts, same IP, separate RDP and SSH ports)
# ---------------------------------------------------------------------------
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

function Ensure-OpenPortCore {
  $coreExe = "$root\openport-core.exe"
  if (Test-Path $coreExe) { return $coreExe }
  Write-Log "Downloading OpenPort core..."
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
  return $coreExe
}

function Start-OpenPortAccountCore {
  param($Account)
  $coreExe = "$root\openport-core.exe"
  for ($attempt = 1; $attempt -le 5; $attempt++) {
    $tracked = Start-TrackedProcess -FilePath $coreExe -ArgumentList @($Account.ConfigPath) -Tag "openport-$($Account.Name)"
    Start-Sleep -Seconds 2
    if (-not $tracked.Process.HasExited) {
      $Account.Core = $tracked
      return $true
    }
    Write-Log "OpenPort $($Account.Name) core attempt $attempt exited (exit $($tracked.Process.ExitCode))."
    try {
      $tail = Get-TrackedOutput -Tracked $tracked
      if ($tail) { Write-Log ($tail.Substring(0, [Math]::Min(400, $tail.Length))) }
    } catch {}
  }
  return $false
}

function Initialize-OpenPort {
  $coreExe = Ensure-OpenPortCore
  $accounts = @()
  try {
    foreach ($spec in @(@{ Name = "rdp"; LocalPort = 3389 }, @{ Name = "ssh"; LocalPort = 22 })) {
      $clientId = $null
      $clientToken = $null
      $remotePort = $null
      for ($attempt = 1; $attempt -le 6 -and -not $clientId; $attempt++) {
        try {
          $reg = Invoke-OpenPortApi -Path "/api/register" -Body "{}" -TimeoutSec 15
          if ($reg.status -eq "ok" -and $reg.client_id -and $reg.token -and $reg.remote_port) {
            $clientId = [string]$reg.client_id
            $clientToken = [string]$reg.token
            $remotePort = [int]$reg.remote_port
            Write-Output "::add-mask::$clientToken"
            Write-Log "OpenPort $($spec.Name) account registered (port $remotePort)."
          } else {
            Write-Log "OpenPort $($spec.Name) register attempt $attempt returned status: $($reg.status)"
          }
        } catch {
          Write-Log "OpenPort $($spec.Name) register attempt $attempt failed: $($_.Exception.Message)"
        }
        if (-not $clientId) { Start-Sleep -Seconds 3 }
      }
      if (-not $clientId) { throw "OpenPort $($spec.Name) registration failed." }

      $serverHost = $null
      $controlPort = $null
      $connectBody = @{
        client_id = $clientId
        token = $clientToken
        protocol = "tcp"
        local_port = $spec.LocalPort
      } | ConvertTo-Json -Compress
      for ($attempt = 1; $attempt -le 6 -and -not $serverHost; $attempt++) {
        try {
          $conn = Invoke-OpenPortApi -Path "/api/connect" -Body $connectBody -TimeoutSec 15
          if ($conn.status -eq "ok" -and $conn.remote_port -and $conn.control_port) {
            $remotePort = [int]$conn.remote_port
            $controlPort = [int]$conn.control_port
            $serverHost = if ($conn.server_host) { [string]$conn.server_host } else { "openport.pw" }
          } else {
            Write-Log "OpenPort $($spec.Name) connect attempt $attempt returned status: $($conn.status)"
          }
        } catch {
          Write-Log "OpenPort $($spec.Name) connect attempt $attempt failed: $($_.Exception.Message)"
        }
        if (-not $serverHost) { Start-Sleep -Seconds 3 }
      }
      if (-not $serverHost) { throw "OpenPort $($spec.Name) connect failed." }

      $configPath = "$root\openport-$($spec.Name).toml"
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
        "local_addr = `"127.0.0.1:$($spec.LocalPort)`"",
        'nodelay = true'
      )
      Set-Content -Path $configPath -Value $configLines -Encoding ascii

      $account = [pscustomobject]@{
        Name = $spec.Name
        LocalPort = $spec.LocalPort
        ClientId = $clientId
        Token = $clientToken
        RemotePort = $remotePort
        ConfigPath = $configPath
        Core = $null
      }
      $accounts += $account
      if (-not (Start-OpenPortAccountCore -Account $account)) {
        throw "OpenPort $($spec.Name) tunnel process failed to start."
      }
    }

    $tunnel = @{
      Backend = "openport"
      IP = "13.143.243.147"
      RdpHost = "13.143.243.147"
      SshHost = "13.143.243.147"
      RdpPort = $accounts[0].RemotePort
      SshPort = $accounts[1].RemotePort
      Accounts = $accounts
      LastHeartbeat = Get-Date
    }
    if (-not (Test-TunnelEndpoints -Tunnel ([pscustomobject]$tunnel) -Attempts 15 -DelaySec 2)) {
      throw "OpenPort public endpoints did not become reachable."
    }
    return $tunnel
  } catch {
    foreach ($acc in $accounts) {
      Stop-TrackedProcess -Tracked $acc.Core
      try {
        $releaseBody = @{ client_id = $acc.ClientId; token = $acc.Token } | ConvertTo-Json -Compress
        Invoke-OpenPortApi -Path "/api/release" -Body $releaseBody -TimeoutSec 4 | Out-Null
      } catch {}
      Remove-Item -Force $acc.ConfigPath -ErrorAction SilentlyContinue
    }
    throw
  }
}

function Stop-OpenPortTunnel {
  param($Tunnel)
  foreach ($acc in @($Tunnel.Accounts)) {
    Stop-TrackedProcess -Tracked $acc.Core
    try {
      $releaseBody = @{ client_id = $acc.ClientId; token = $acc.Token } | ConvertTo-Json -Compress
      Invoke-OpenPortApi -Path "/api/release" -Body $releaseBody -TimeoutSec 4 | Out-Null
    } catch {}
    Remove-Item -Force $acc.ConfigPath -ErrorAction SilentlyContinue
  }
}

function Update-OpenPortTunnel {
  param($Tunnel)
  foreach ($acc in @($Tunnel.Accounts)) {
    if (-not $acc.Core -or $acc.Core.Process.HasExited) {
      $exitCode = if ($acc.Core) { $acc.Core.Process.ExitCode } else { "none" }
      Write-Log "OpenPort $($acc.Name) core exited (exit $exitCode). Restarting..."
      if (-not (Start-OpenPortAccountCore -Account $acc)) {
        Write-Log "OpenPort $($acc.Name) restart failed; will retry."
      } else {
        Write-Log "OpenPort $($acc.Name) core restarted (PID $($acc.Core.Process.Id))."
      }
    }
  }
  return $false
}

# ---------------------------------------------------------------------------
# Backend: tunel.live (sgp, single tunnel + local protocol demultiplexer)
# ---------------------------------------------------------------------------
function Ensure-ProtoDemux {
  $demuxCode = @'
using System;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Threading;

public class ProtoDemux {
  static TcpListener listener;
  public static void Start(int listenPort) {
    if (listener != null) return;
    listener = new TcpListener(IPAddress.Loopback, listenPort);
    listener.Start();
    Thread t = new Thread(AcceptLoop);
    t.IsBackground = true;
    t.Start();
  }
  static void AcceptLoop() {
    while (true) {
      try {
        TcpClient c = listener.AcceptTcpClient();
        ThreadPool.QueueUserWorkItem(Handle, c);
      } catch { break; }
    }
  }
  static void Handle(object state) {
    TcpClient client = (TcpClient)state;
    try {
      NetworkStream cs = client.GetStream();
      byte[] first = new byte[16];
      int n = 0;
      client.ReceiveTimeout = 10000;
      while (n < 4) {
        int r = cs.Read(first, n, first.Length - n);
        if (r <= 0) { client.Close(); return; }
        n += r;
        if (first[0] == 0x03) break;
        if (n >= 3 && first[0] == (byte)'S' && first[1] == (byte)'S' && first[2] == (byte)'H') break;
        if (n >= 4 && first[0] == (byte)'S') break;
      }
      int targetPort = 3389;
      if (n >= 3 && first[0] == (byte)'S' && first[1] == (byte)'S' && first[2] == (byte)'H') targetPort = 22;
      TcpClient target = new TcpClient();
      target.Connect(IPAddress.Loopback, targetPort);
      NetworkStream ts = target.GetStream();
      ts.Write(first, 0, n);
      ts.Flush();
      client.ReceiveTimeout = 0;
      Thread t1 = new Thread(delegate() { Copy(cs, ts); });
      Thread t2 = new Thread(delegate() { Copy(ts, cs); });
      t1.IsBackground = true;
      t2.IsBackground = true;
      t1.Start();
      t2.Start();
      t1.Join();
      t2.Join();
      try { client.Close(); } catch {}
      try { target.Close(); } catch {}
    } catch {
      try { client.Close(); } catch {}
    }
  }
  static void Copy(Stream src, Stream dst) {
    try {
      byte[] buf = new byte[16384];
      int r;
      while ((r = src.Read(buf, 0, buf.Length)) > 0) {
        dst.Write(buf, 0, r);
        dst.Flush();
      }
    } catch {}
    try { dst.Close(); } catch {}
  }
}
'@
  if (-not ("ProtoDemux" -as [type])) {
    Add-Type -TypeDefinition $demuxCode
  }
  [ProtoDemux]::Start(4000)
}

function Start-TunelSshProcess {
  param([int]$LocalPort = 4000, [string]$Tag = "demux")
  $sshArgs = @(
    "-N", "-T",
    "-o", "StrictHostKeyChecking=no",
    "-o", "UserKnownHostsFile=NUL",
    "-o", "BatchMode=yes",
    "-o", "ExitOnForwardFailure=yes",
    "-o", "ServerAliveInterval=20",
    "-o", "ServerAliveCountMax=3",
    "-o", "ConnectTimeout=15",
    "-p", "2200",
    "-R", "0:127.0.0.1:$LocalPort",
    "guest@sgp.tunel.live"
  )
  $tracked = Start-TrackedProcess -FilePath $sshExe -ArgumentList $sshArgs -Tag "tunel-$Tag"
  $pattern = 'Allocated port (\d+) for remote forward to 127\.0\.0\.1:' + $LocalPort
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Milliseconds 500
    $txt = Get-TrackedOutput -Tracked $tracked
    if ($txt -match $pattern) {
      $port = [int]$Matches[1]
      return [pscustomobject]@{ Listener = $tracked; Port = $port }
    }
    if ($tracked.Process.HasExited) { break }
  }
  Write-Log "tunel.live $Tag allocation failed."
  try {
    $tail = Get-TrackedOutput -Tracked $tracked
    if ($tail) { Write-Log ("tunel output: " + $tail.Substring(0, [Math]::Min(400, $tail.Length))) }
  } catch {}
  Stop-TrackedProcess -Tracked $tracked
  return $null
}

function Initialize-Tunel {
  $res = $null
  try {
    Ensure-ProtoDemux
    Write-Log "Starting tunel.live tunnel (multiplexed RDP+SSH)..."
    $res = Start-TunelSshProcess -LocalPort 4000 -Tag "demux"
    if (-not $res) { throw "tunel.live tunnel allocation failed." }
    $tunnel = @{
      Backend = "tunel"
      IP = "3.0.93.23"
      RdpHost = "3.0.93.23"
      SshHost = "3.0.93.23"
      RdpPort = $res.Port
      SshPort = $res.Port
      Listener = $res.Listener
    }
    if (-not (Test-TunnelEndpoints -Tunnel ([pscustomobject]$tunnel) -Attempts 15 -DelaySec 2)) {
      throw "tunel.live public endpoints did not become reachable."
    }
    return $tunnel
  } catch {
    if ($res) { Stop-TrackedProcess -Tracked $res.Listener }
    throw
  }
}

function Stop-ProcessTunnel {
  param($Tunnel)
  if ($Tunnel.Listener) { Stop-TrackedProcess -Tracked $Tunnel.Listener }
  if ($Tunnel.RdpListener) { Stop-TrackedProcess -Tracked $Tunnel.RdpListener }
  if ($Tunnel.SshListener) { Stop-TrackedProcess -Tracked $Tunnel.SshListener }
}

function Update-TunelTunnel {
  param($Tunnel)
  if (-not $Tunnel.Listener -or $Tunnel.Listener.Process.HasExited) {
    Write-Log "tunel.live listener exited. Reconnecting..."
    $res = Start-TunelSshProcess -LocalPort 4000 -Tag "demux"
    if ($res) {
      $Tunnel.Listener = $res.Listener
      $changed = ($res.Port -ne $Tunnel.RdpPort) -or ($res.Port -ne $Tunnel.SshPort)
      $Tunnel.RdpPort = $res.Port
      $Tunnel.SshPort = $res.Port
      Write-Log "tunel.live listener restarted on port $($res.Port)."
      return $changed
    }
    Write-Log "tunel.live reconnect failed; will retry."
  }
  return $false
}

# ---------------------------------------------------------------------------
# Backend: freefrp (freefrp.com public server, two TCP proxies, random ports)
# ---------------------------------------------------------------------------
$frpcExe = "$root\frp\frpc.exe"
$frpServer = "140.238.31.98"
$frpServerPort = 8000
$frpToken = "public.freefrp.com"

function Ensure-Frpc {
  if (Test-Path $frpcExe) { return }
  Write-Log "Downloading frpc 0.68.0..."
  $frpDir = "$root\frp"
  $extractDir = "$frpDir\extract"
  New-Item -ItemType Directory -Force $frpDir, $extractDir | Out-Null
  $zipPath = "$frpDir\frp_0.68.0_windows_amd64.zip"
  if (-not (Test-Path $zipPath)) {
    Invoke-WebRequest `
      -Uri "https://github.com/fatedier/frp/releases/download/v0.68.0/frp_0.68.0_windows_amd64.zip" `
      -OutFile $zipPath `
      -UseBasicParsing `
      -TimeoutSec 120
  }
  Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force
  $found = Get-ChildItem $extractDir -Recurse -Filter frpc.exe | Select-Object -First 1
  if (-not $found) { throw "frpc.exe not found after extraction." }
  Copy-Item -Force $found.FullName $frpcExe
  Write-Log "frpc ready at $frpcExe"
}

function Start-FreeFrpAttempt {
  $suffix = [guid]::NewGuid().ToString("N").Substring(0, 8)
  $rdpName = "r-$suffix"
  $sshName = "s-$suffix"
  $rand = New-Object System.Random
  for ($attempt = 1; $attempt -le 14; $attempt++) {
    $rdpPort = $rand.Next(10000, 60001)
    $sshPort = $rand.Next(10000, 60001)
    while ($sshPort -eq $rdpPort) { $sshPort = $rand.Next(10000, 60001) }
    $logPath = "$logs\frpc-$suffix-$attempt.log"
    Remove-Item -Force $logPath -ErrorAction SilentlyContinue
    $cfgLines = @(
      "serverAddr = `"$frpServer`"",
      "serverPort = $frpServerPort",
      'auth.method = "token"',
      "auth.token = `"$frpToken`"",
      "log.to = `"$($logPath -replace '\\', '/')`"",
      'log.level = "info"',
      '[[proxies]]',
      "name = `"$rdpName`"",
      'type = "tcp"',
      'localIP = "127.0.0.1"',
      'localPort = 3389',
      "remotePort = $rdpPort",
      '[[proxies]]',
      "name = `"$sshName`"",
      'type = "tcp"',
      'localIP = "127.0.0.1"',
      'localPort = 22',
      "remotePort = $sshPort"
    )
    $cfgPath = "$root\frp\frpc.toml"
    Set-Content -Path $cfgPath -Value $cfgLines -Encoding ascii
    $proc = Start-Process -FilePath $frpcExe -ArgumentList @("-c", $cfgPath) -PassThru -WindowStyle Hidden
    $ok = $false
    $rdpPat = [regex]::Escape("[$rdpName] start proxy success")
    $sshPat = [regex]::Escape("[$sshName] start proxy success")
    $rdpErrPat = [regex]::Escape("[$rdpName] start error")
    $sshErrPat = [regex]::Escape("[$sshName] start error")
    for ($wait = 0; $wait -lt 14; $wait++) {
      Start-Sleep -Milliseconds 500
      if ($proc.HasExited) { break }
      $logText = ""
      try { $logText = Get-Content -Path $logPath -Raw -ErrorAction SilentlyContinue } catch {}
      if ($logText) {
        $rdpOk = $logText -match $rdpPat
        $sshOk = $logText -match $sshPat
        $rdpErr = $logText -match $rdpErrPat
        $sshErr = $logText -match $sshErrPat
        if ($rdpOk -and $sshOk) { $ok = $true; break }
        if (($rdpErr -and $sshErr) -or ($rdpErr -and $sshOk) -or ($sshErr -and $rdpOk)) { break }
      }
    }
    if ($ok) {
      return [pscustomobject]@{
        Process = $proc
        RdpPort = $rdpPort
        SshPort = $sshPort
        ConfigPath = $cfgPath
        LogPath = $logPath
        RdpName = $rdpName
        SshName = $sshName
        StartedAt = Get-Date
      }
    }
    Write-Log "freefrp attempt $attempt failed (rdp=$rdpPort ssh=$sshPort)."
    if (-not $proc.HasExited) {
      try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch {}
    }
    Start-Sleep -Milliseconds 500
  }
  return $null
}

function Initialize-FreeFrp {
  Ensure-Frpc
  for ($outer = 1; $outer -le 3; $outer++) {
    Write-Log "Starting freefrp tunnel (attempt group $outer)..."
    $frp = Start-FreeFrpAttempt
    if (-not $frp) { continue }
    $tunnel = @{
      Backend = "freefrp"
      IP = "140.238.31.98"
      RdpHost = "140.238.31.98"
      SshHost = "140.238.31.98"
      RdpPort = $frp.RdpPort
      SshPort = $frp.SshPort
      FrpProcess = $frp.Process
      FrpConfig = $frp.ConfigPath
      FrpLog = $frp.LogPath
      FrpStarted = $frp.StartedAt
    }
    if (Test-TunnelEndpoints -Tunnel ([pscustomobject]$tunnel) -Attempts 12 -DelaySec 1) {
      Write-Log "freefrp proxy registered (rdp=$($frp.RdpPort), ssh=$($frp.SshPort))."
      return $tunnel
    }
    Write-Log "freefrp endpoints not reachable; retrying with new ports."
    if (-not $frp.Process.HasExited) {
      try { Stop-Process -Id $frp.Process.Id -Force -ErrorAction SilentlyContinue } catch {}
    }
    Start-Sleep -Seconds 2
  }
  throw "freefrp tunnel failed after multiple attempts."
}

function Stop-FreeFrpTunnel {
  param($Tunnel)
  if ($Tunnel.FrpProcess -and -not $Tunnel.FrpProcess.HasExited) {
    try { Stop-Process -Id $Tunnel.FrpProcess.Id -Force -ErrorAction SilentlyContinue } catch {}
  }
  Remove-Item -Force $Tunnel.FrpConfig -ErrorAction SilentlyContinue
}

function Update-FreeFrpTunnel {
  param($Tunnel)
  if (-not $Tunnel.FrpProcess -or $Tunnel.FrpProcess.HasExited) {
    $exitCode = if ($Tunnel.FrpProcess) { $Tunnel.FrpProcess.ExitCode } else { "none" }
    Write-Log "freefrp process exited (exit $exitCode). Reconnecting with new ports..."
    try {
      $newTunnel = Initialize-FreeFrp
      $Tunnel.RdpPort = $newTunnel.RdpPort
      $Tunnel.SshPort = $newTunnel.SshPort
      $Tunnel.FrpProcess = $newTunnel.FrpProcess
      $Tunnel.FrpConfig = $newTunnel.FrpConfig
      $Tunnel.FrpLog = $newTunnel.FrpLog
      $Tunnel.FrpStarted = $newTunnel.FrpStarted
      Write-Log "freefrp restarted (rdp=$($Tunnel.RdpPort), ssh=$($Tunnel.SshPort))."
      return $true
    } catch {
      Write-Log "freefrp reconnect failed: $($_.Exception.Message); will retry."
    }
  }
  return $false
}

# ---------------------------------------------------------------------------
# Backend: pinggy fallback (60-minute expiry, restarted before expiry)
# ---------------------------------------------------------------------------
function Start-PinggySshProcess {
  param([int]$LocalPort, [string]$Tag)
  $inner = "`"$sshExe`" -T -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o BatchMode=yes -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ConnectTimeout=15 -p 443 -R 0:127.0.0.1:$LocalPort tcp@free.pinggy.io < NUL"
  $tracked = Start-TrackedProcess -FilePath "$env:SystemRoot\System32\cmd.exe" -ArgumentList @("/c", "`"$inner`"") -Tag "pinggy-$Tag"
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Milliseconds 500
    $txt = Get-TrackedOutput -Tracked $tracked
    if ($txt -match 'tcp://[^\s]+?:(\d+)') {
      $port = [int]$Matches[1]
      return [pscustomobject]@{ Listener = $tracked; Port = $port }
    }
    if ($tracked.Process.HasExited) { break }
  }
  Write-Log "pinggy $Tag allocation failed."
  try {
    $tail = Get-TrackedOutput -Tracked $tracked
    if ($tail) { Write-Log ("pinggy output: " + $tail.Substring(0, [Math]::Min(400, $tail.Length))) }
  } catch {}
  Stop-TrackedProcess -Tracked $tracked
  return $null
}

function Initialize-Pinggy {
  $rdp = $null
  $ssh = $null
  try {
    Write-Log "Starting pinggy SSH tunnels (RDP and SSH)..."
    $rdp = Start-PinggySshProcess -LocalPort 3389 -Tag "rdp"
    if (-not $rdp) { throw "pinggy RDP allocation failed." }
    $ssh = Start-PinggySshProcess -LocalPort 22 -Tag "ssh"
    if (-not $ssh) { throw "pinggy SSH allocation failed." }
    $tunnel = @{
      Backend = "pinggy"
      IP = "213.109.192.63"
      RdpHost = "213.109.192.63"
      SshHost = "213.109.192.63"
      RdpPort = $rdp.Port
      SshPort = $ssh.Port
      RdpListener = $rdp.Listener
      SshListener = $ssh.Listener
    }
    if (-not (Test-TunnelEndpoints -Tunnel ([pscustomobject]$tunnel) -Attempts 15 -DelaySec 2)) {
      throw "pinggy public endpoints did not become reachable."
    }
    return $tunnel
  } catch {
    if ($rdp) { Stop-TrackedProcess -Tracked $rdp.Listener }
    if ($ssh) { Stop-TrackedProcess -Tracked $ssh.Listener }
    throw
  }
}

function Update-PinggyTunnel {
  param($Tunnel)
  $changed = $false
  $now = Get-Date
  $expireBefore = 3300 # restart before pinggy's 60-minute expiry

  $rdpRotate = (-not $Tunnel.RdpListener) -or $Tunnel.RdpListener.Process.HasExited -or (($now - $Tunnel.RdpListener.StartedAt).TotalSeconds -ge $expireBefore)
  if ($rdpRotate) {
    if ($Tunnel.RdpListener) { Stop-TrackedProcess -Tracked $Tunnel.RdpListener }
    Write-Log "pinggy RDP listener reconnecting..."
    $res = Start-PinggySshProcess -LocalPort 3389 -Tag "rdp"
    if ($res) {
      $Tunnel.RdpListener = $res.Listener
      if ($res.Port -ne $Tunnel.RdpPort) {
        $Tunnel.RdpPort = $res.Port
        $changed = $true
      }
      Write-Log "pinggy RDP listener restarted on port $($res.Port)."
    } else {
      $Tunnel.RdpListener = $null
      Write-Log "pinggy RDP reconnect failed; will retry."
    }
  }

  $sshRotate = (-not $Tunnel.SshListener) -or $Tunnel.SshListener.Process.HasExited -or (($now - $Tunnel.SshListener.StartedAt).TotalSeconds -ge $expireBefore)
  if ($sshRotate) {
    if ($Tunnel.SshListener) { Stop-TrackedProcess -Tracked $Tunnel.SshListener }
    Write-Log "pinggy SSH listener reconnecting..."
    $res = Start-PinggySshProcess -LocalPort 22 -Tag "ssh"
    if ($res) {
      $Tunnel.SshListener = $res.Listener
      if ($res.Port -ne $Tunnel.SshPort) {
        $Tunnel.SshPort = $res.Port
        $changed = $true
      }
      Write-Log "pinggy SSH listener restarted on port $($res.Port)."
    } else {
      $Tunnel.SshListener = $null
      Write-Log "pinggy SSH reconnect failed; will retry."
    }
  }
  return $changed
}

# ---------------------------------------------------------------------------
# Backend: Tailscale (private tailnet, unique 100.x IP per run, no expiry)
# ---------------------------------------------------------------------------
$script:tailscaleExe = "C:\Program Files\Tailscale\tailscale.exe"

function Ensure-TailscaleInstalled {
  if (Test-Path -LiteralPath $script:tailscaleExe) { return $true }
  $installer = Join-Path $env:TEMP "tailscale-setup.exe"
  Write-Log "Downloading Tailscale installer..."
  Invoke-WebRequest -Uri "https://pkgs.tailscale.com/stable/tailscale-setup-latest.exe" -OutFile $installer -UseBasicParsing -TimeoutSec 180
  $p = Start-Process -FilePath $installer -ArgumentList @("/quiet") -Wait -PassThru
  Write-Log "Tailscale installer exit=$($p.ExitCode)"
  Start-Sleep -Seconds 4
  if (-not (Test-Path -LiteralPath $script:tailscaleExe)) {
    $alt = Get-ChildItem "C:\Program Files*\Tailscale" -Recurse -Filter tailscale.exe -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($alt) { $script:tailscaleExe = $alt.FullName }
  }
  return (Test-Path -LiteralPath $script:tailscaleExe)
}

function Reset-TailscaleState {
  try { Stop-Service Tailscale -Force -ErrorAction SilentlyContinue } catch {}
  try { Get-Process tailscale-ipn, tailscaled -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } catch {}
  Start-Sleep -Seconds 2
  try {
    if (Test-Path -LiteralPath "C:\ProgramData\Tailscale\server-state.conf") {
      Remove-Item -Force -LiteralPath "C:\ProgramData\Tailscale\server-state.conf" -ErrorAction SilentlyContinue
    }
  } catch {}
  try {
    Get-ChildItem "C:\ProgramData\Tailscale" -Directory -Filter "profile-data*" -ErrorAction SilentlyContinue | ForEach-Object {
      Remove-Item -Recurse -Force -LiteralPath $_.FullName -ErrorAction SilentlyContinue
    }
  } catch {}
  try { Start-Service Tailscale -ErrorAction SilentlyContinue } catch {}
  Start-Sleep -Seconds 4
}

function Get-TailscaleInfo {
  try {
    $out = & $script:tailscaleExe status --json 2>$null | Out-String
    if (-not $out) { return $null }
    return ($out | ConvertFrom-Json)
  } catch {
    return $null
  }
}

function Initialize-Tailscale {
  param([string]$AuthKey, [string]$HostName = "")
  if (-not (Ensure-TailscaleInstalled)) { throw "Tailscale installation failed." }
  try { Get-Process tailscale-ipn -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } catch {}
  Reset-TailscaleState
  if (-not $HostName) {
    if ($env:GITHUB_RUN_ID) { $HostName = "rdp-$($env:GITHUB_RUN_ID)" } else { $HostName = "rdp-" + $env:COMPUTERNAME.ToLower() }
  }
  Write-Log "Joining Tailscale tailnet as $HostName..."
  $upOut = & $script:tailscaleExe up --unattended "--auth-key=$AuthKey" "--hostname=$HostName" "--accept-routes=false" "--accept-dns=false" 2>&1 | Out-String
  if ($upOut) {
    $flat = ($upOut -replace "`r?`n", " ").Trim()
    if ($flat.Length -gt 300) { $flat = $flat.Substring(0, 300) }
    Write-Log ("Tailscale up: " + $flat)
  }
  $ip = ""
  for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 2
    $o = & $script:tailscaleExe ip -4 2>$null
    $line = @($o | Where-Object { $_ -match '^100\.' }) | Select-Object -First 1
    if ($line) {
      $ip = $line.Trim()
      $info = Get-TailscaleInfo
      if ($info -and $info.BackendState -eq "Running" -and $info.Self -and $info.Self.Online) { break }
      if ($i -ge 12) { break }
    }
  }
  if (-not $ip) { throw "Tailscale did not assign an IPv4 address." }
  $tunnel = @{
    Backend = "tailscale"
    IP = $ip
    RdpHost = $ip
    SshHost = $ip
    RdpPort = 3389
    SshPort = 22
    HostName = $HostName
  }
  if (-not (Test-TunnelEndpoints -Tunnel ([pscustomobject]$tunnel) -Attempts 10 -DelaySec 2)) {
    throw "Tailscale endpoints did not become reachable."
  }
  return $tunnel
}

function Update-TailscaleTunnel {
  param($Tunnel)
  $info = Get-TailscaleInfo
  $ok = $info -and $info.BackendState -eq "Running" -and $info.Self -and $info.Self.Online
  if ($ok) {
    $curIp = @($info.Self.TailscaleIPs | Where-Object { $_ -match '^100\.' }) | Select-Object -First 1
    if ($curIp -and $curIp -ne $Tunnel.RdpHost) {
      $Tunnel.IP = $curIp
      $Tunnel.RdpHost = $curIp
      $Tunnel.SshHost = $curIp
      return $true
    }
    return $false
  }
  Write-Log "Tailscale disconnected; attempting reconnect..."
  try {
    $authKey = [string]$env:TAILSCALE_AUTHKEY
    if ($authKey) {
      try { Get-Process tailscale-ipn -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue } catch {}
      & $script:tailscaleExe up --unattended "--auth-key=$authKey" "--hostname=$($Tunnel.HostName)" "--accept-routes=false" "--accept-dns=false" 2>&1 | Out-Null
    } else {
      & $script:tailscaleExe up --unattended 2>&1 | Out-Null
    }
  } catch {}
  return $false
}

# ---------------------------------------------------------------------------
# Address publishing / main lifecycle
# ---------------------------------------------------------------------------
function Publish-Address {
  param($Tunnel, [switch]$Announce)
  $rdpAddr = "$($Tunnel.RdpHost):$($Tunnel.RdpPort)"
  $sshAddr = "$rdpUser@$($Tunnel.SshHost):$($Tunnel.SshPort)"
  $script:currentRdpAddress = $rdpAddr
  $script:currentSshAddress = $sshAddr
  Write-Log "PUBLIC WINDOWS RDP READY: $rdpAddr | SSH: $sshAddr"
  Set-CheckRunOutput "$rdpAddr | $sshAddr" "$rdpAddr`n$sshAddr"
  if ($Announce) {
    Write-Output "::notice::$rdpAddr | $sshAddr"
    try {
      if ($env:GITHUB_STEP_SUMMARY) {
        Add-Content -LiteralPath $env:GITHUB_STEP_SUMMARY -Value @($rdpAddr, $sshAddr)
      }
    } catch {}
  }
  Write-Output $rdpAddr
  Write-Output $sshAddr
}

function Stop-Tunnel {
  param($Tunnel)
  if (-not $Tunnel) { return }
  try {
    switch ($Tunnel.Backend) {
      "openport" { Stop-OpenPortTunnel -Tunnel $Tunnel }
      "tunel" { Stop-ProcessTunnel -Tunnel $Tunnel }
      "freefrp" { Stop-FreeFrpTunnel -Tunnel $Tunnel }
      "pinggy" { Stop-ProcessTunnel -Tunnel $Tunnel }
      "tailscale" { }
    }
  } catch {
    Write-Log "Tunnel cleanup error: $($_.Exception.Message)"
  }
}

function Update-Tunnel {
  param($Tunnel)
  switch ($Tunnel.Backend) {
    "openport" { return (Update-OpenPortTunnel -Tunnel $Tunnel) }
    "tunel" { return (Update-TunelTunnel -Tunnel $Tunnel) }
    "freefrp" { return (Update-FreeFrpTunnel -Tunnel $Tunnel) }
    "pinggy" { return (Update-PinggyTunnel -Tunnel $Tunnel) }
    "tailscale" { return (Update-TailscaleTunnel -Tunnel $Tunnel) }
  }
  return $false
}

function Send-OpenPortHeartbeats {
  param($Tunnel)
  if ($Tunnel.Backend -ne "openport") { return }
  foreach ($acc in @($Tunnel.Accounts)) {
    try {
      $hbBody = @{ client_id = $acc.ClientId; token = $acc.Token } | ConvertTo-Json -Compress
      Invoke-OpenPortApi -Path "/api/heartbeat" -Body $hbBody -TimeoutSec 4 | Out-Null
    } catch {}
  }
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

if (-not (Initialize-OwnJob)) {
  Write-Log "Warning: could not resolve current workflow job/check-run for IP claim coordination."
}

$tailscaleKey = [string]$env:TAILSCALE_AUTHKEY
$tunnel = $null
if ($tailscaleKey) {
  Write-Log "TAILSCALE_AUTHKEY present; using Tailscale backend for this run."
  try {
    $candidate = Initialize-Tailscale -AuthKey $tailscaleKey
    $tunnel = $candidate
    Write-Log "Selected backend 'tailscale' with IP $($tunnel.IP)."
  } catch {
    Write-Log "Tailscale backend initialization failed: $($_.Exception.Message); falling back to public tunnel pool."
    try { Stop-Tunnel -Tunnel $candidate } catch {}
    $candidate = $null
    $tunnel = $null
  }
}
$failedIps = @()
while (-not $tunnel) {
  $claim = Claim-PublicIp -Failed $failedIps
  Write-Log "Selected backend '$($claim.Name)' with public IP $($claim.IP)."
  try {
    switch ($claim.Name) {
      "openport" { $candidate = Initialize-OpenPort }
      "tunel" { $candidate = Initialize-Tunel }
      "freefrp" { $candidate = Initialize-FreeFrp }
      "pinggy" { $candidate = Initialize-Pinggy }
    }
    if (-not $candidate) { throw "Backend initialization returned nothing." }
    $tunnel = $candidate
  } catch {
    Write-Log "Backend '$($claim.Name)' initialization failed: $($_.Exception.Message)"
    try { Stop-Tunnel -Tunnel $candidate } catch {}
    Set-CheckRunOutput "" ""
    $failedIps += $claim.IP
    if ($failedIps.Count -ge $backendOrder.Count) {
      Write-Log "All backends failed; retrying after cooldown..."
      Start-Sleep -Seconds 30
      $failedIps = @()
    }
  }
}

try {
  $opencodeDataDir = "C:\ProgramData\opencode"
  New-Item -ItemType Directory -Force -Path $opencodeDataDir | Out-Null
  Set-Content -LiteralPath (Join-Path $opencodeDataDir "rdp-tunnel-ip.txt") -Value ([string]$tunnel.IP) -Encoding ascii
} catch {
  Write-Log "Could not record tunnel backend IP for VPN bypass: $($_.Exception.Message)"
}

Publish-Address -Tunnel $tunnel -Announce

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
      Write-Output $script:currentRdpAddress
      Write-Output $script:currentSshAddress
    }

    if (($now - $lastHeartbeat).TotalSeconds -ge 15) {
      $lastHeartbeat = $now
      Send-OpenPortHeartbeats -Tunnel $tunnel
    }

    if ($keepAwake.HasExited) {
      $keepAwake = Start-Process `
        -FilePath "powershell" `
        -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "$root\keepawake.ps1") `
        -PassThru `
        -WindowStyle Hidden
      Write-Log "$($now.ToString('o')) Restarted keep-awake PID: $($keepAwake.Id)"
    }

    try {
      if (Update-Tunnel -Tunnel $tunnel) {
        Write-Log "$($now.ToString('o')) Tunnel endpoint changed; republishing addresses."
        Publish-Address -Tunnel $tunnel
      }
    } catch {
      Write-Log "$($now.ToString('o')) Tunnel update error: $($_.Exception.Message)"
    }

    $active = Test-RdpSessionActive
    if ($active) {
      if (-not $rdpConnectedOnce) {
        Write-Log "$($now.ToString('o')) RDP session connected."
        $rdpConnectedOnce = $true
      }
      $disconnectedSince = $null
    } elseif ($rdpConnectedOnce) {
      if (-not $disconnectedSince) {
        $disconnectedSince = $now
        Write-Log "$($now.ToString('o')) RDP session is no longer active; keeping machine alive for reconnect until job timeout..."
      }
    }

    if (($now - $lastLog).TotalSeconds -ge 120) {
      $lastLog = $now
      $mins = [int](($now - $start).TotalMinutes)
      $state = if ($active) { "active" } elseif ($rdpConnectedOnce) { "disconnected-waiting" } else { "waiting-for-first-login" }
      Write-Log "$($now.ToString('o')) RDP alive ${mins}m; backend: $($tunnel.Backend); state: $state; rdp: $($script:currentRdpAddress); ssh: $($script:currentSshAddress)"
    }
  }
} finally {
  Stop-Tunnel -Tunnel $tunnel
  if ($keepAwake -and -not $keepAwake.HasExited) {
    try { Stop-Process -Id $keepAwake.Id -Force -ErrorAction SilentlyContinue } catch {}
  }
  Write-Log "RDP session ended; workflow exiting."
}

Write-Log "RDP session ended; workflow exiting."
exit 0
