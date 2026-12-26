param(
  [string]$KitDir = "",
  [string]$Repo = "aminegold202-crypto/ios-mac-buildhost",
  [string]$Ref = "main",
  [string]$RdpUser = "RDP",
  [string]$WorkDir = "C:\agent-kit"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$kitDest = $WorkDir
$programDataDir = "C:\ProgramData\opencode"
$toolsDir = "C:\runner-tools"
$loginScriptPath = Join-Path $toolsDir "rdp-agent-login.ps1"

function Resolve-RdpProfileDir {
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
  New-Item -ItemType Directory -Force -Path $Destination | Out-Null
  & robocopy.exe $Source $Destination /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
  if ($LASTEXITCODE -ge 8) { throw "robocopy failed (exit $LASTEXITCODE): $Source -> $Destination" }
}

function Resolve-KitDir {
  param([string]$Requested, [string]$Repository, [string]$Branch)
  if ($Requested -and (Test-Path (Join-Path $Requested "AGENTS_GLOBAL.md"))) {
    return (Resolve-Path -LiteralPath $Requested).Path
  }
  if ($env:GITHUB_WORKSPACE) {
    $candidate = Join-Path $env:GITHUB_WORKSPACE "agent-kit"
    if (Test-Path (Join-Path $candidate "AGENTS_GLOBAL.md")) { return $candidate }
  }
  Write-Host "Downloading agent kit from $Repository@$Branch ..."
  $zipPath = Join-Path $env:TEMP ("agent-kit-repo-" + [guid]::NewGuid().ToString("N") + ".zip")
  $extractDir = Join-Path $env:TEMP ("agent-kit-repo-" + [guid]::NewGuid().ToString("N"))
  Invoke-WebRequest -Uri "https://codeload.github.com/$Repository/zip/refs/heads/$Branch" -OutFile $zipPath -UseBasicParsing -TimeoutSec 120
  New-Item -ItemType Directory -Force -Path $extractDir | Out-Null
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  [System.IO.Compression.ZipFile]::ExtractToDirectory($zipPath, $extractDir)
  $kit = Get-ChildItem -Path $extractDir -Directory |
    ForEach-Object { Join-Path $_.FullName "agent-kit" } |
    Where-Object { Test-Path (Join-Path $_ "AGENTS_GLOBAL.md") } |
    Select-Object -First 1
  if (-not $kit) { throw "agent-kit folder not found in downloaded repository archive." }
  return $kit
}

function Set-Prop {
  param($Object, [string]$Name, $Value)
  if ($Object.PSObject.Properties[$Name]) {
    $Object.$Name = $Value
  } else {
    Add-Member -InputObject $Object -NotePropertyName $Name -NotePropertyValue $Value
  }
}

function Update-OpenCodeConfig {
  param([string]$ConfigPath, [string]$InstructionFile = "")
  $dir = Split-Path -Parent $ConfigPath
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $doc = $null
  if (Test-Path $ConfigPath) {
    try { $doc = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json } catch { $doc = $null }
  }
  if (-not $doc) { $doc = New-Object psobject }
  if (-not $doc.PSObject.Properties['$schema']) {
    Set-Prop $doc '$schema' 'https://opencode.ai/config.json'
  }
  if ($InstructionFile) {
    $target = $InstructionFile.Replace('\', '/')
    $list = @()
    if ($doc.PSObject.Properties['instructions']) {
      foreach ($entry in @($doc.instructions)) {
        $value = [string]$entry
        if ($value -and ($value -ne $target) -and ($value -ne $InstructionFile)) { $list += $value }
      }
    }
    $list += $target
    Set-Prop $doc 'instructions' $list
  }
  Set-Prop $doc 'model' 'opencode/deepseek-v4.1-flash-free#high'
  Set-Prop $doc 'default_agent' 'build'
  $permissionRules = @(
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
  Set-Prop $doc 'permissions' $permissionRules
  $agents = $null
  if ($doc.PSObject.Properties['agents'] -and $doc.agents) {
    $agents = $doc.agents
  } else {
    $agents = New-Object psobject
    Set-Prop $doc 'agents' $agents
  }
  foreach ($agentName in @('build', 'plan')) {
    $agentObj = $null
    if ($agents.PSObject.Properties[$agentName] -and $agents.$agentName) {
      $agentObj = $agents.$agentName
    } else {
      $agentObj = New-Object psobject
      Set-Prop $agents $agentName $agentObj
    }
    Set-Prop $agentObj 'model' 'opencode/deepseek-v4.1-flash-free#high'
  }
  $json = $doc | ConvertTo-Json -Depth 100
  [IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
}

function Update-OpenCodeCliConfig {
  param([string]$ConfigPath)
  $dir = Split-Path -Parent $ConfigPath
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  $doc = $null
  if (Test-Path $ConfigPath) {
    try { $doc = Get-Content -Raw -LiteralPath $ConfigPath | ConvertFrom-Json } catch { $doc = $null }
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
  [IO.File]::WriteAllText($ConfigPath, $json, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
}

$sourceKit = Resolve-KitDir -Requested $KitDir -Repository $Repo -Branch $Ref
Write-Host "Installing agent kit from $sourceKit ..."

if (-not (Test-Path -LiteralPath $kitDest)) {
  Copy-Item -LiteralPath $sourceKit -Destination $kitDest -Recurse -Force
} else {
  # robocopy mirror avoids failing when the kit directory is in use (e.g. OpenCode cwd).
  Copy-TreeMirror -Source $sourceKit -Destination $kitDest
}
Write-Host "Workspace directory: $kitDest"

# Keep the historical C:\agent-kit path working for docs/tasks that mention it,
# while OpenCode sessions run in the per-agent WorkDir (unique project ID).
$kitAlias = "C:\agent-kit"
if ($kitDest -ne $kitAlias) {
  try {
    $existingAlias = Get-Item -LiteralPath $kitAlias -Force -ErrorAction SilentlyContinue
    if ($existingAlias -and (($existingAlias.Attributes -band [IO.FileAttributes]::ReparsePoint) -ne 0)) {
      cmd.exe /c rmdir "$kitAlias" | Out-Null
    }
  } catch {}
  if (-not (Test-Path -LiteralPath $kitAlias)) {
    New-Item -ItemType Junction -Path $kitAlias -Target $kitDest -ErrorAction Stop | Out-Null
    Write-Host "Workspace alias: $kitAlias -> $kitDest"
  } else {
    Write-Host "WARNING: $kitAlias already exists and is not a junction; leaving it unchanged"
  }
}

# Stage the source snapshot at the workspace root ($kitDest\Sources + Resources/text|wb|data)
# so agents can work with the same relative paths as the Mac full workspace.
$nativeDir = Join-Path $kitDest "native"
if (Test-Path -LiteralPath $nativeDir) {
  if (Test-Path -LiteralPath (Join-Path $nativeDir "Sources")) {
    Copy-TreeMirror -Source (Join-Path $nativeDir "Sources") -Destination (Join-Path $kitDest "Sources")
  }
  foreach ($nf in @("Info.plist", "build.sh", "package.sh", "build_layout.py")) {
    $srcFile = Join-Path $nativeDir $nf
    if (Test-Path -LiteralPath $srcFile) { Copy-Item -LiteralPath $srcFile -Destination (Join-Path $kitDest $nf) -Force }
  }
  foreach ($sub in @("text", "wb", "data")) {
    $srcRes = Join-Path $nativeDir "Resources\$sub"
    if (Test-Path -LiteralPath $srcRes) {
      Copy-TreeMirror -Source $srcRes -Destination (Join-Path $kitDest "Resources\$sub")
    }
  }
}
try { & icacls.exe $kitDest /grant "*S-1-5-11:(OI)(CI)M" /T /Q | Out-Null } catch {}

New-Item -ItemType Directory -Force -Path $programDataDir, $toolsDir | Out-Null

$skillsSrc = Join-Path $kitDest "skills"
$skillsDst = Join-Path $programDataDir "skills"
if (Test-Path -LiteralPath $skillsSrc) {
  New-Item -ItemType Directory -Force -Path $skillsDst | Out-Null
  Get-ChildItem -LiteralPath $skillsSrc -Directory | ForEach-Object {
    Copy-TreeMirror -Source $_.FullName -Destination (Join-Path $skillsDst $_.Name)
  }
}

$filesSrc = Join-Path $kitDest "files"
$filesDst = Join-Path $programDataDir "files"
if (Test-Path -LiteralPath $filesSrc) {
  Copy-TreeMirror -Source $filesSrc -Destination $filesDst
}

Copy-Item -LiteralPath (Join-Path $kitDest "AGENTS_GLOBAL.md") -Destination (Join-Path $programDataDir "AGENTS.md") -Force
Update-OpenCodeConfig -ConfigPath (Join-Path $programDataDir "opencode.json") -InstructionFile (Join-Path $programDataDir "AGENTS.md")
Update-OpenCodeConfig -ConfigPath (Join-Path $env:USERPROFILE ".config\opencode\opencode.json") -InstructionFile (Join-Path $programDataDir "AGENTS.md")
Update-OpenCodeCliConfig -ConfigPath (Join-Path $programDataDir "cli.json")
Update-OpenCodeCliConfig -ConfigPath (Join-Path $env:USERPROFILE ".config\opencode\cli.json")

$rdpHome = Resolve-RdpProfileDir -UserName $RdpUser
$rdpCfgDir = Join-Path $rdpHome ".config\opencode"
New-Item -ItemType Directory -Force -Path $rdpCfgDir | Out-Null
$rdpCfgPath = Join-Path $rdpCfgDir "opencode.json"
if (-not (Test-Path -LiteralPath $rdpCfgPath)) {
  # Seed from ProgramData so the RDP user inherits the REA MCP config written by configure-rea.ps1.
  Copy-Item -LiteralPath (Join-Path $programDataDir "opencode.json") -Destination $rdpCfgPath -Force
}
Update-OpenCodeConfig -ConfigPath $rdpCfgPath -InstructionFile (Join-Path $programDataDir "AGENTS.md")
Update-OpenCodeCliConfig -ConfigPath (Join-Path $rdpCfgDir "cli.json")

$loginScript = @'
$ErrorActionPreference = "SilentlyContinue"
$programDataDir = "C:\ProgramData\opencode"
$homeDir = $env:USERPROFILE
if (-not $homeDir) { exit 0 }
$configDir = Join-Path $homeDir ".config\opencode"
$skillsDir = Join-Path $configDir "skills"
$userFilesDir = Join-Path $homeDir ".local\share\opencode\files"
New-Item -ItemType Directory -Force -Path $configDir, $skillsDir, $userFilesDir | Out-Null
if (Test-Path (Join-Path $programDataDir "AGENTS.md")) {
  Copy-Item -Force (Join-Path $programDataDir "AGENTS.md") (Join-Path $configDir "AGENTS.md")
}
if (Test-Path (Join-Path $programDataDir "opencode.json")) {
  Copy-Item -Force (Join-Path $programDataDir "opencode.json") (Join-Path $configDir "opencode.json")
}
if (Test-Path (Join-Path $programDataDir "cli.json")) {
  Copy-Item -Force (Join-Path $programDataDir "cli.json") (Join-Path $configDir "cli.json")
}
if (Test-Path (Join-Path $programDataDir "skills")) {
  Get-ChildItem -LiteralPath (Join-Path $programDataDir "skills") -Directory | ForEach-Object {
    $dest = Join-Path $skillsDir $_.Name
    $null = New-Item -ItemType Directory -Force -Path $dest
    & robocopy.exe $_.FullName $dest /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
  }
}
if (Test-Path (Join-Path $programDataDir "files")) {
  & robocopy.exe (Join-Path $programDataDir "files") $userFilesDir /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
}
'@
Set-Content -LiteralPath $loginScriptPath -Value $loginScript -Encoding ASCII

$startupDir = "C:\ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp"
New-Item -ItemType Directory -Force -Path $startupDir | Out-Null
$startupVbs = @'
Set sh = CreateObject("WScript.Shell")
sh.Run "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File ""C:\runner-tools\rdp-agent-login.ps1""", 0, False
'@
Set-Content -LiteralPath (Join-Path $startupDir "rdp-agent-kit.vbs") -Value $startupVbs -Encoding ASCII

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $loginScriptPath

$installedSkills = @()
if (Test-Path (Join-Path $programDataDir "skills")) {
  $installedSkills = Get-ChildItem -LiteralPath (Join-Path $programDataDir "skills") -Directory | ForEach-Object { $_.Name }
}
Write-Host "Agent kit installed: $kitDest"
Write-Host ("Global skills: " + ($installedSkills -join ", "))
Write-Host "Global instructions: C:\ProgramData\opencode\AGENTS.md (+ instructions entry in opencode.json)"
Write-Host "Auto-accept permissions: session.permissions=autoaccept (cli.json)"
if (Test-Path (Join-Path $programDataDir "files\memory\ACTIVE_TASK.md")) {
  Write-Host "Memory installed: C:\ProgramData\opencode\files\memory"
} else {
  Write-Host "WARNING: memory files missing under C:\ProgramData\opencode\files"
}
$userAgents = Join-Path $rdpCfgDir "AGENTS.md"
$userMemory = Join-Path $rdpHome ".local\share\opencode\files\memory\ACTIVE_TASK.md"
Write-Host "RDP profile configs: $rdpCfgDir (user=$RdpUser, profile=$rdpHome)"
if (Test-Path $userAgents) { Write-Host "User global instructions: $userAgents" } else { Write-Host "NOTE: RDP AGENTS.md will be copied by setup-agent-automation.ps1" }
if (Test-Path $userMemory) { Write-Host "User memory: $userMemory" } else { Write-Host "NOTE: RDP memory files will be copied by setup-agent-automation.ps1" }
