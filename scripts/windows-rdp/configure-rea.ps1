$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$root = "C:\runner-tools"
$npmPrefix = "$root\npm-global"
$logs = "$root\logs"
$log = "$logs\rea-setup.log"
$nodeDir = if (Test-Path "$root\node-dir.txt") { (Get-Content "$root\node-dir.txt" -Raw).Trim() } else { Split-Path -Parent (Get-Command node).Source }
$env:PATH = "$npmPrefix;$nodeDir;$env:PATH"
New-Item -ItemType Directory -Force -Path $logs | Out-Null

function Show-ReaLog {
  if (Test-Path $log) {
    Get-Content -LiteralPath $log -Tail 60 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ }
  }
}

function Normalize-ReaConfig {
  param([string]$ConfigPath)
  if (-not (Test-Path $ConfigPath)) { return $false }
  try { $doc = Get-Content -Raw -Path $ConfigPath | ConvertFrom-Json -AsHashtable } catch { return $false }
  if (-not ($doc -is [System.Collections.IDictionary])) { return $false }
  if (-not $doc.ContainsKey("mcp") -or -not ($doc["mcp"] -is [System.Collections.IDictionary])) { $doc["mcp"] = @{} }
  $mcp = $doc["mcp"]
  $rea = $null
  if ($mcp.ContainsKey("rea") -and ($mcp["rea"] -is [System.Collections.IDictionary])) {
    $rea = $mcp["rea"]
    $mcp.Remove("rea")
  }
  if (-not $mcp.ContainsKey("servers") -or -not ($mcp["servers"] -is [System.Collections.IDictionary])) { $mcp["servers"] = @{} }
  $servers = $mcp["servers"]
  if ($servers.ContainsKey("rea") -and ($servers["rea"] -is [System.Collections.IDictionary])) {
    if (-not $rea) { $rea = $servers["rea"] }
    elseif (-not [object]::ReferenceEquals($rea, $servers["rea"])) {
      foreach ($k in @($servers["rea"].Keys)) { $rea[$k] = $servers["rea"][$k] }
    }
  }
  if (-not $rea -or -not $rea.ContainsKey("command") -or -not $rea["command"] -or @($rea["command"]).Count -eq 0) { return $false }
  $entry = [ordered]@{}
  $entry["type"] = if ($rea.ContainsKey("type") -and $rea["type"]) { [string]$rea["type"] } else { "local" }
  $cmdList = @()
  foreach ($c in @($rea["command"])) { $cmdList += [string]$c }
  $entry["command"] = $cmdList
  $entry["protocol"] = if ($rea.ContainsKey("protocol") -and $rea["protocol"]) { [string]$rea["protocol"] } else { "legacy" }
  foreach ($key in @("cwd", "environment")) {
    if ($rea.ContainsKey($key) -and $rea[$key]) { $entry[$key] = $rea[$key] }
  }
  if (($rea.ContainsKey("enabled") -and $rea["enabled"] -eq $false) -or ($rea.ContainsKey("disabled") -and $rea["disabled"] -eq $true)) { $entry["disabled"] = $true }
  $servers["rea"] = $entry
  if (-not $doc.ContainsKey('$schema')) { $doc['$schema'] = "https://opencode.ai/config.json" }
  Set-Content -Path $ConfigPath -Value ($doc | ConvertTo-Json -Depth 100) -Encoding utf8
  return $true
}

try {
  $nodeExe = Join-Path $nodeDir "node.exe"
  if (-not (Test-Path $nodeExe)) { $nodeExe = (Get-Command node).Source }
  $reaEntry = Join-Path $npmPrefix "node_modules\rea-agents\scripts\rea.mjs"
  if (-not (Test-Path $reaEntry)) { throw "rea-agents entry not found at $reaEntry" }

  $reaExit = 1
  for ($attempt = 1; $attempt -le 3; $attempt++) {
    & $nodeExe $reaEntry setup --yes --client opencode --skill-client opencode 2>&1 | Out-File -LiteralPath $log -Append -Encoding utf8
    $reaExit = $LASTEXITCODE
    if ($reaExit -eq 0) { break }
    Write-Host "REA setup attempt $attempt failed (exit $reaExit); retrying..."
    Start-Sleep -Seconds 5
  }
  if ($reaExit -ne 0) {
    Show-ReaLog
    throw "rea-agents setup failed (exit $reaExit)"
  }

  $configCandidates = @()
  if ($env:OPENCODE_CONFIG) { $configCandidates += $env:OPENCODE_CONFIG }
  if ($env:OPENCODE_CONFIG_DIR) { $configCandidates += (Join-Path $env:OPENCODE_CONFIG_DIR "opencode.json") }
  $configCandidates += @(
    (Join-Path $env:USERPROFILE ".config\opencode\opencode.json"),
    (Join-Path $env:USERPROFILE ".config\opencode\opencode.jsonc"),
    (Join-Path $env:APPDATA "opencode\opencode.json")
  )
  $configPath = $configCandidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  if (-not $configPath) { throw "OpenCode config was not created by rea setup" }
  $normalized = Normalize-ReaConfig -ConfigPath $configPath
  if (-not $normalized) { throw "Failed to normalize REA OpenCode config at $configPath" }

  $systemDir = "C:\ProgramData\opencode"
  New-Item -ItemType Directory -Force -Path $systemDir | Out-Null
  Copy-Item -Force -Path $configPath -Destination (Join-Path $systemDir "opencode.json")

  $skillDest = Join-Path $systemDir "skills\reverse-engineer-anything"
  New-Item -ItemType Directory -Force -Path $skillDest | Out-Null
  $skillSources = @(
    (Join-Path $env:USERPROFILE ".config\opencode\skills\reverse-engineer-anything"),
    (Join-Path $env:USERPROFILE ".agents\skills\reverse-engineer-anything")
  )
  $skillCopied = $false
  foreach ($src in $skillSources) {
    if (Test-Path (Join-Path $src "SKILL.md")) {
      Copy-Item -Recurse -Force -Path (Join-Path $src "*") -Destination $skillDest
      $skillCopied = $true
      break
    }
  }
  if (-not $skillCopied -or -not (Test-Path (Join-Path $skillDest "SKILL.md"))) {
    throw "REA reverse-engineer-anything skill not found after setup"
  }

  Write-Host "REA ready for OpenCode (mcp.servers.rea + system skill)."
} catch {
  Show-ReaLog
  throw
}
