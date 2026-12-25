$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$event = Get-Content -Raw $env:GITHUB_EVENT_PATH | ConvertFrom-Json
$rdpUser = [string]$event.inputs.username
$rdpPass = [string]$event.inputs.password
if ([string]::IsNullOrWhiteSpace($rdpUser)) { $rdpUser = "RDP" }
if ([string]::IsNullOrWhiteSpace($rdpPass)) { throw "RDP password input is empty." }
Write-Output "::add-mask::$rdpPass"
Write-Host "Configuring RDP user '$rdpUser'..."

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

# Warm up the user profile now so later steps can write into a real profile directory
# (Windows creates the profile on first logon; running a tiny password-logon task does that).
try {
  $u = Get-LocalUser -Name $rdpUser -ErrorAction Stop
  $sid = $u.SID.Value
  $existingProfile = Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue |
    Where-Object { $_.SID -eq $sid -and $_.LocalPath -and (Test-Path -LiteralPath $_.LocalPath) } |
    Select-Object -First 1
  if (-not $existingProfile) {
    $warmName = "InitRdpProfileWarmup"
    $warmAction = New-ScheduledTaskAction -Execute "$env:SystemRoot\System32\cmd.exe" -Argument "/c exit 0"
    try {
      Register-ScheduledTask -TaskName $warmName -Action $warmAction -User $rdpUser -Password $rdpPass -RunLevel Limited -Force | Out-Null
      Start-ScheduledTask -TaskName $warmName
      for ($w = 0; $w -lt 20; $w++) {
        Start-Sleep -Seconds 1
        $p = Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue |
          Where-Object { $_.SID -eq $sid -and $_.LocalPath -and (Test-Path -LiteralPath $_.LocalPath) } |
          Select-Object -First 1
        if ($p) { break }
      }
    } catch {
      Write-Host "Profile warm-up task skipped (non-fatal): $($_.Exception.Message)"
    } finally {
      try { Unregister-ScheduledTask -TaskName $warmName -Confirm:$false -ErrorAction SilentlyContinue | Out-Null } catch {}
    }
  }
  $prof = Get-CimInstance Win32_UserProfile -ErrorAction SilentlyContinue |
    Where-Object { $_.SID -eq $sid } | Select-Object -First 1
  if ($prof -and $prof.LocalPath) {
    Write-Host "RDP profile: $($prof.LocalPath)"
  } else {
    Write-Host "RDP profile not created yet (will resolve C:\Users\$rdpUser)."
  }
} catch {
  Write-Host "Profile warm-up skipped (non-fatal): $($_.Exception.Message)"
}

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

Remove-NetFirewallRule -DisplayName "Public RDP 3389" -ErrorAction SilentlyContinue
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
  Write-Host "Machine inactivity policy update skipped (not fatal)."
}

Write-Host "RDP user '$rdpUser' ready; RDP listener up on port 3389."
