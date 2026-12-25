$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$root = "C:\runner-tools"
$logs = "$root\logs"
$npmPrefix = "$root\npm-global"
$log = "$logs\install-opencode.log"
New-Item -ItemType Directory -Force $root, $logs, $npmPrefix | Out-Null

function Show-InstallLog {
  if (Test-Path $log) {
    Get-Content -LiteralPath $log -Tail 40 -ErrorAction SilentlyContinue | ForEach-Object { Write-Host $_ }
  }
}

try {
  $nodeDir = Split-Path -Parent (Get-Command node).Source
  Set-Content -Path "$root\node-dir.txt" -Value $nodeDir -Encoding ascii
  $env:PATH = "$npmPrefix;$nodeDir;$env:PATH"

  $opencode = Join-Path $npmPrefix "opencode.cmd"
  $reaEntry = Join-Path $npmPrefix "node_modules\rea-agents\scripts\rea.mjs"
  $cached = (Test-Path $opencode) -and (Test-Path $reaEntry)

  if (-not $cached) {
    Write-Host "Installing OpenCode CLI and REA (first run; saved to cache for next runs)..."
    & npm.cmd config set prefix "$npmPrefix" 2>&1 | Out-File -LiteralPath $log -Append -Encoding utf8
    & npm.cmd config set "allow-scripts=@opencode/cli" --location=user 2>&1 | Out-File -LiteralPath $log -Append -Encoding utf8
    & npm.cmd install -g "--allow-scripts=@opencode/cli" "@opencode/cli@latest" "rea-agents@latest" 2>&1 | Out-File -LiteralPath $log -Append -Encoding utf8
    if ($LASTEXITCODE -ne 0) {
      Show-InstallLog
      throw "npm install OpenCode/REA failed (exit $LASTEXITCODE)"
    }
  } else {
    Write-Host "Restored OpenCode/REA from saved cache."
    & npm.cmd config set prefix "$npmPrefix" 2>&1 | Out-Null
  }

  if (-not (Test-Path $opencode)) {
    $alt = @(
      (Join-Path $npmPrefix "opencode.exe"),
      (Join-Path $npmPrefix "opencode.ps1"),
      (Join-Path $npmPrefix "node_modules\@opencode\cli\bin\opencode.exe")
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $alt) {
      Show-InstallLog
      throw "opencode executable not found under $npmPrefix"
    }
    $opencode = $alt
  }
  if (-not (Test-Path $reaEntry)) {
    Show-InstallLog
    throw "rea-agents entry not found at $reaEntry"
  }

  $version = (& $opencode --version 2>&1 | Out-String).Trim()
  if ($LASTEXITCODE -ne 0) {
    Show-InstallLog
    throw "opencode --version failed (exit $LASTEXITCODE)"
  }

  $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
  foreach ($p in @($nodeDir, $npmPrefix)) {
    if (($machinePath -split ';') -notcontains $p) { $machinePath = "$machinePath;$p" }
  }
  [Environment]::SetEnvironmentVariable("Path", $machinePath, "Machine")

  Write-Host "OpenCode $version + REA ready."
} catch {
  Show-InstallLog
  throw
}
