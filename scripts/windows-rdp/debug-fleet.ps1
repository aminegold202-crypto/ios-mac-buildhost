$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
try { Write-Host "IP: $((Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip)" } catch {}

$prefix = "C:\npm\prefix"
$env:PATH = "$prefix;$env:PATH"
$exe = Join-Path $prefix "node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path $exe)) {
  npm.cmd install -g --prefix $prefix "--allow-scripts=@opencode/cli" "@opencode/cli@2.6.7" 2>&1 | Select-Object -Last 2 | ForEach-Object { Write-Host "npm: $_" }
}
Write-Host "exe=$exe"
& $exe --version 2>&1 | Select-Object -First 1 | ForEach-Object { Write-Host "version: $_" }

try { & $exe service stop 2>&1 | Out-Null } catch {}
Start-Sleep -Seconds 1

$repo = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$work = "C:\agent-debug"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
Copy-Item -Recurse -Force (Join-Path $repo "agent-kit") $work
$prompt = "New task assigned: unit UE01 - UE rewrite 01: core data, tables, localization. Read TASK.md first, follow AGENTS.md and ue/README_UE_REWRITE.md, complete the task in C:\agent-kit, and write the required report UE01_CORE_DATA_LOCALIZATION.md."

$cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
Copy-Item -Force (Join-Path $work "AGENTS.md") (Join-Path $cfgDir "AGENTS.md")
$skillsDst = Join-Path $cfgDir "skills"
if (Test-Path $skillsDst) { Remove-Item -Recurse -Force $skillsDst }
Copy-Item -Recurse -Force (Join-Path $work "skills") $skillsDst
$cfg = @{
  '$schema' = 'https://opencode.ai/config.json'
  model = 'opencode/deepseek-v4.1-flash-free#high'
  default_agent = 'build'
  instructions = @((Join-Path $work "AGENTS.md").Replace('\','/'))
  permissions = @(@{ action = "*"; resource = "*"; effect = "allow" })
  agents = @{ build = @{ model = 'opencode/deepseek-v4.1-flash-free#high' }; plan = @{ model = 'opencode/deepseek-v4.1-flash-free#high' } }
} | ConvertTo-Json -Depth 20
[IO.File]::WriteAllText((Join-Path $cfgDir "opencode.json"), $cfg, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
Write-Host "workdir=$work files=$((Get-ChildItem $work -Recurse -File -ErrorAction SilentlyContinue).Count)"

Set-Location $work
$outFile = Join-Path $env:RUNNER_TEMP "debug-cli.out"
$errFile = Join-Path $env:RUNNER_TEMP "debug-cli.err"
Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue
$sw = [Diagnostics.Stopwatch]::StartNew()
$p1 = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model","opencode/deepseek-v4.1-flash-free#high","Reply with exactly: DEBUG_CLI_OK") -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$done1 = $p1.WaitForExit(60000)
if (-not $done1) { try { $p1.Kill($true) } catch {} }
Write-Host "CLI short done=$done1 sec=$([math]::Round($sw.Elapsed.TotalSeconds,1)) rc=$($p1.ExitCode)"
$o1 = if (Test-Path $outFile) { (Get-Content -Raw $outFile) -replace '\x1b\[[0-9;]*[A-Za-z]','' } else { '' }
$e1 = if (Test-Path $errFile) { (Get-Content -Raw $errFile) -replace '\x1b\[[0-9;]*[A-Za-z]','' } else { '' }
Write-Host "CLI OUT: $((($o1 -replace '\s+',' ').Trim() + ' ' + ($e1 -replace '\s+',' ').Trim()))"
$db = Join-Path $env:USERPROFILE ".local\share\opencode\opencode.db"
Write-Host "db exists after cli=$([bool](Test-Path $db)) path=$db"
Get-ChildItem (Join-Path $env:USERPROFILE ".local\share\opencode") -ErrorAction SilentlyContinue | ForEach-Object { Write-Host "  share: $($_.Name) $($_.Length)" }

Write-Host "=== SERVICE API TEST ==="
$svcOut = Join-Path $env:RUNNER_TEMP "debug-service.out"
$svcErr = Join-Path $env:RUNNER_TEMP "debug-service.err"
$so = & $exe service start 2>&1 | Out-String
Write-Host "service start: $(($so -replace '\s+',' ').Trim())"
$svcJson = Join-Path $env:USERPROFILE ".local\state\opencode\service.json"
for ($i = 0; $i -lt 40; $i++) { if (Test-Path $svcJson) { break }; Start-Sleep -Milliseconds 500 }
try {
  $sj = Get-Content -Raw $svcJson | ConvertFrom-Json
  Write-Host "service url=$($sj.url) pid=$($sj.pid) hasPassword=$([bool]$sj.password)"
  $token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$sj.password))
  $hdr = @{ Authorization = "Basic $token" }
  $body = @{ location = @{ directory = $work }; agent = "build"; model = @{ id = "deepseek-v4.1-flash-free"; providerID = "opencode"; variant = "high" } } | ConvertTo-Json -Depth 6 -Compress
  $sr = Invoke-RestMethod -Method Post -Uri ($sj.url + "/api/session") -Headers $hdr -ContentType "application/json" -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 20
  $sid = [string]$sr.data.id
  Write-Host "created session=$sid"
  $pbody = @{ text = $prompt } | ConvertTo-Json -Compress
  try {
    $pr = Invoke-RestMethod -Method Post -Uri ($sj.url + "/api/session/$sid/prompt") -Headers $hdr -ContentType "application/json" -Body ([Text.Encoding]::UTF8.GetBytes($pbody)) -TimeoutSec 20
    $pjs = ($pr | ConvertTo-Json -Depth 4 -Compress)
    Write-Host "prompt POST ok len=$($pjs.Length): $($pjs.Substring(0,[Math]::Min(250,$pjs.Length)))"
  } catch {
    Write-Host "prompt POST ERR: $($_.Exception.Message) details=$($_.ErrorDetails.Message)"
  }
  for ($i = 0; $i -lt 14; $i++) {
    Start-Sleep -Seconds 3
    try {
      $mr = Invoke-RestMethod -Method Get -Uri ($sj.url + "/api/session/$sid/message?order=desc&limit=6") -Headers $hdr -TimeoutSec 10
      $js = $mr.data | ConvertTo-Json -Depth 10 -Compress
      if ($js.Length -gt 2200) { $js = $js.Substring(0,2200) }
      Write-Host "poll $i msgs: $js"
      if ($js -match 'free-limit|FreeUsageLimit') { break }
      if ($js -match '"type":"assistant"' -or $js -match '"type":"idle"') { break }
    } catch { Write-Host "poll $i ERR: $($_.Exception.Message) details=$($_.ErrorDetails.Message)" }
  }
  Write-Host "db exists after service=$([bool](Test-Path $db))"
} catch {
  Write-Host "SERVICE TEST ERR: $($_.Exception.Message) details=$($_.ErrorDetails.Message)"
}
$log = Join-Path $env:USERPROFILE ".local\share\opencode\log\opencode.log"
if (Test-Path $log) {
  Write-Host "=== opencode.log tail ==="
  Get-Content -Tail 30 -ErrorAction SilentlyContinue $log | ForEach-Object { $l = ($_ -replace '\s+',' '); if ($l.Length -gt 380) { $l = $l.Substring(0,380) }; Write-Host $l }
}
try { & $exe service stop 2>&1 | Out-Null } catch {}
Write-Host "DEBUG_DONE"
