$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
try { Write-Host "IP: $((Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip)" } catch { Write-Host "IP err: $_" }

$prefix = "C:\npm\prefix"
$env:PATH = "$prefix;$env:PATH"
if (-not (Test-Path (Join-Path $prefix "node_modules\@opencode\cli\bin\opencode.exe"))) {
  npm.cmd install -g --prefix $prefix "--allow-scripts=@opencode/cli" "@opencode/cli@2.6.7" 2>&1 | Select-Object -Last 2 | ForEach-Object { Write-Host "npm: $_" }
}
$exe = Join-Path $prefix "node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path $exe)) { $exe = (Get-ChildItem $prefix -Recurse -Filter opencode.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Write-Host "exe=$exe"
if (-not $exe -or -not (Test-Path $exe)) { Write-Host "NO_EXE"; exit 1 }
& $exe --version 2>&1 | Select-Object -First 1 | ForEach-Object { Write-Host "version: $_" }

$cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
[IO.File]::WriteAllText((Join-Path $cfgDir "opencode.json"), '{"$schema":"https://opencode.ai/config.json","permissions":[{"action":"*","resource":"*","effect":"allow"}]}')

$work = Join-Path $env:RUNNER_TEMP "probe-work"
New-Item -ItemType Directory -Force -Path $work | Out-Null
Set-Location $work

$models = @(
  "opencode/big-pickle",
  "opencode/mimo-v2.6-flash-free",
  "opencode/muse-ember-1.1-free",
  "opencode/hy4-flash-free",
  "opencode/nemotron-3.5-super-vl-free",
  "opencode/flint-v1.1-free",
  "opencode/iceman-free",
  "opencode/nemotron-3.5-lightning-free",
  "opencode/deepseek-v4.1-flash-free"
)
foreach ($m in $models) {
  $tag = ($m -replace '^opencode/','' -replace '[^A-Za-z0-9._-]','_')
  $outFile = Join-Path $env:RUNNER_TEMP ("probe-" + $tag + ".out")
  $errFile = Join-Path $env:RUNNER_TEMP ("probe-" + $tag + ".err")
  Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model",$m,"Reply with exactly: PROBE_OK") -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
  $done = $p.WaitForExit(28000)
  if (-not $done) { try { $p.Kill($true) } catch {} }
  $sec = [math]::Round($sw.Elapsed.TotalSeconds,1)
  $out = ""
  if (Test-Path $outFile) { $out = ((Get-Content -Raw $outFile -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','' -replace '\s+',' ').Trim() }
  $err = ""
  if (Test-Path $errFile) { $err = ((Get-Content -Raw $errFile -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','' -replace '\s+',' ').Trim() }
  if ($out.Length -gt 260) { $out = $out.Substring(0,260) }
  if ($err.Length -gt 260) { $err = $err.Substring(0,260) }
  Write-Host "MODEL $($m.Substring(8)) done=$done sec=$sec"
  if ($out) { Write-Host "  OUT: $out" }
  if ($err) { Write-Host "  ERR: $err" }
}
Write-Host "PROBE_DONE"
