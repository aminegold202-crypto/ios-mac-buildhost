$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
$pubIp = ""
try { $pubIp = (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip; Write-Host "IP: $pubIp" } catch { Write-Host "IP err: $_" }

$prefix = "C:\npm\prefix"
$env:PATH = "$prefix;$env:PATH"
npm.cmd install -g --prefix $prefix "--allow-scripts=@opencode/cli" "@opencode/cli@2.6.7" 2>&1 | Select-Object -Last 2 | ForEach-Object { Write-Host "npm: $_" }
$exe = Join-Path $prefix "node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path $exe)) { $exe = (Get-ChildItem $prefix -Recurse -Filter opencode.exe -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Write-Host "exe=$exe"
if (-not $exe -or -not (Test-Path $exe)) { Write-Host "NO_EXE"; exit 1 }
& $exe --version 2>&1 | Select-Object -First 1 | ForEach-Object { Write-Host "version: $_" }

$cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfgJson = '{"$schema":"https://opencode.ai/config.json","model":"opencode/deepseek-v4.1-flash-free#high","permissions":[{"action":"*","resource":"*","effect":"allow"}]}'
[IO.File]::WriteAllText((Join-Path $cfgDir "opencode.json"), $cfgJson)
$cliDir = Join-Path $env:USERPROFILE ".config\opencode"
$cliJson = '{"$schema":"https://opencode.ai/v2/cli.json","session":{"permissions":"autoaccept"}}'
[IO.File]::WriteAllText((Join-Path $cliDir "cli.json"), $cliJson)

$work = Join-Path $env:RUNNER_TEMP "probe-work"
New-Item -ItemType Directory -Force -Path $work | Out-Null
Set-Location $work

function Run-Cli {
  param([string]$Model, [string]$Tag)
  $outFile = Join-Path $env:RUNNER_TEMP ("probe-" + $Tag + ".out")
  $errFile = Join-Path $env:RUNNER_TEMP ("probe-" + $Tag + ".err")
  Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model",$Model,"Reply with exactly: PROBE_OK") -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
  $done = $p.WaitForExit(30000)
  if (-not $done) { try { $p.Kill($true) } catch {} }
  $sec = [math]::Round($sw.Elapsed.TotalSeconds,1)
  $out = ""
  if (Test-Path $outFile) { $out = ((Get-Content -Raw $outFile -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','' -replace '\s+',' ').Trim() }
  $err = ""
  if (Test-Path $errFile) { $err = ((Get-Content -Raw $errFile -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','' -replace '\s+',' ').Trim() }
  if ($out.Length -gt 220) { $out = $out.Substring(0,220) }
  if ($err.Length -gt 260) { $err = $err.Substring(0,260) }
  Write-Host "CLI model=$Model done=$done sec=$sec"
  if ($out) { Write-Host "  OUT: $out" }
  if ($err) { Write-Host "  ERR: $err" }
}

Run-Cli "opencode/deepseek-v4.1-flash-free" "ds-free"
Run-Cli "opencode/deepseek-v4.1-flash-free#high" "ds-high"
Run-Cli "opencode/deepseek-v4.1-flash-free#max" "ds-max"
Run-Cli "opencode/big-pickle" "big-pickle"
Run-Cli "opencode/mimo-v2.6-flash-free" "mimo-free"
Run-Cli "opencode/muse-ember-1.1-free" "muse-free"
Run-Cli "opencode/hy4-flash-free" "hy4-free"
Run-Cli "opencode/nemotron-3.5-lightning-free" "nem-lightning-free"

# --- Service/API path like the agent watchdog ---
Write-Host "SERVICE_TEST begin"
try {
  $out = & $exe service start 2>&1 | Out-String
  Write-Host "service start: $($out.Trim())"
} catch { Write-Host "service start err: $_" }
$svcFile = Join-Path $env:USERPROFILE ".local\state\opencode\service.json"
for ($i = 0; $i -lt 20; $i++) { if (Test-Path -LiteralPath $svcFile) { break }; Start-Sleep -Milliseconds 500 }
if (-not (Test-Path -LiteralPath $svcFile)) { Write-Host "SERVICE no service.json"; exit 0 }
$svc = Get-Content -Raw -LiteralPath $svcFile | ConvertFrom-Json
Write-Host "SERVICE url=$($svc.url) pid=$($svc.pid)"
$token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$svc.password))
$headers = @{ Authorization = "Basic $token" }

function Test-ServiceSession {
  param([string]$Id, [string]$Provider, [string]$Variant, [string]$Tag)
  $modelObj = @{ id = $Id; providerID = $Provider }
  if ($Variant) { $modelObj.variant = $Variant }
  $body = @{ location = @{ directory = $work }; agent = "build"; model = $modelObj } | ConvertTo-Json -Depth 6 -Compress
  try {
    $r = Invoke-RestMethod -Uri ($svc.url + "/api/session") -Method Post -Headers $headers -ContentType "application/json" -Body $body -TimeoutSec 20
    $sid = [string]$r.data.id
    Write-Host "SVC $Tag session=$sid"
    $prompt = @{ text = "Reply with exactly: PROBE_SVC_OK" } | ConvertTo-Json -Compress
    $null = Invoke-RestMethod -Uri ($svc.url + "/api/session/$sid/prompt") -Method Post -Headers $headers -ContentType "application/json" -Body $prompt -TimeoutSec 20
    Start-Sleep -Seconds 12
    $msgs = Invoke-RestMethod -Uri ($svc.url + "/api/session/$sid/message?order=desc&limit=5") -Headers $headers -TimeoutSec 10
    $lines = @()
    foreach ($m in @($msgs.data)) {
      $e = ""
      if ($m.error) { $e = ($m.error | ConvertTo-Json -Compress -Depth 6) }
      $txt = ""
      if ($m.parts) { $txt = (($m.parts | ConvertTo-Json -Compress -Depth 5)) }
      if ($txt.Length -gt 120) { $txt = $txt.Substring(0,120) }
      if ($e.Length -gt 260) { $e = $e.Substring(0,260) }
      $lines += ("type=" + [string]$m.type + " outcome=" + [string]$m.outcome + " err=" + $e + " parts=" + $txt)
    }
    Write-Host ("SVC " + $Tag + " msgs: " + ($lines -join " || "))
  } catch {
    Write-Host "SVC $Tag ERROR: $($_.Exception.Message)"
  }
}

Test-ServiceSession -Id "deepseek-v4.1-flash-free" -Provider "opencode" -Variant "high" -Tag "ds-high"
Test-ServiceSession -Id "big-pickle" -Provider "opencode" -Variant "" -Tag "big-pickle"
Test-ServiceSession -Id "mimo-v2.6-flash-free" -Provider "opencode" -Variant "" -Tag "mimo-free"
Write-Host "PROBE_DONE"
