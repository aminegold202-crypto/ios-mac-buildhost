$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
$logPath = "C:\ProgramData\opencode\diag-rdp.log"
New-Item -ItemType Directory -Force -Path "C:\ProgramData\opencode" | Out-Null
try { Start-Transcript -Path $logPath -Force | Out-Null } catch {}
function Say { param([string]$m) Write-Host "DIAG $m" }
Say "whoami=$env:USERNAME profile=$env:USERPROFILE computer=$env:COMPUTERNAME"
try { Say ("ip=" + (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip) } catch { Say "ip err: $_" }

$exe = "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path -LiteralPath $exe)) { $exe = (Get-ChildItem "C:\npm\prefix" -Recurse -Filter "opencode.exe" -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Say "exe=$exe"
& $exe --version 2>&1 | Select-Object -First 1 | ForEach-Object { Say "version: $_" }

# Refresh profile config from ProgramData exactly like start-opencode-service.ps1 does
$pd = "C:\ProgramData\opencode"
$cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
$shareDir = Join-Path $env:USERPROFILE ".local\share\opencode"
$stateDir = Join-Path $env:USERPROFILE ".local\state\opencode"
New-Item -ItemType Directory -Force -Path $cfgDir, $shareDir, $stateDir, (Join-Path $env:USERPROFILE "Downloads") | Out-Null
foreach ($name in @("opencode.json", "cli.json", "AGENTS.md")) {
  $src = Join-Path $pd $name
  if (Test-Path -LiteralPath $src) { Copy-Item -Force -LiteralPath $src -Destination (Join-Path $cfgDir $name) }
}
if (Test-Path -LiteralPath (Join-Path $pd "skills")) {
  Get-ChildItem -LiteralPath (Join-Path $pd "skills") -Directory | ForEach-Object {
    $dest = Join-Path (Join-Path $cfgDir "skills") $_.Name
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    & robocopy.exe $_.FullName $dest /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
  }
}
if (Test-Path -LiteralPath (Join-Path $pd "files")) {
  $dest = Join-Path $shareDir "files"
  New-Item -ItemType Directory -Force -Path $dest | Out-Null
  & robocopy.exe (Join-Path $pd "files") $dest /E /XC /XN /XO /NFL /NDL /NJH /NJS /NP | Out-Null
}
Say "config refreshed; rdp cfg bytes=$((Get-Item -LiteralPath (Join-Path $cfgDir 'opencode.json')).Length)"

Say "profile files:"
foreach ($d in @($cfgDir, $shareDir, $stateDir, (Join-Path $shareDir "log"))) {
  if (Test-Path -LiteralPath $d) {
    Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue | Select-Object -First 25 | ForEach-Object { Say ("  " + $d + " :: " + $_.Name + " size=" + $_.Length) }
  } else { Say ("  missing " + $d) }
}

$work = "C:\agent-kit"
# Test 1: standalone canary as RDP user
$outFile = "C:\ProgramData\opencode\diag-rdp-standalone.out"
$errFile = "C:\ProgramData\opencode\diag-rdp-standalone.err"
Remove-Item $outFile, $errFile -Force -ErrorAction SilentlyContinue
$sw = [Diagnostics.Stopwatch]::StartNew()
$p = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model","opencode/deepseek-v4.1-flash-free#high","Reply with exactly: RDP_STANDALONE_OK") -WorkingDirectory $work -NoNewWindow -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile
$done = $p.WaitForExit(40000)
if (-not $done) { try { $p.Kill($true) } catch {} }
Say ("standalone done=$done sec=" + [math]::Round($sw.Elapsed.TotalSeconds,1))
if (Test-Path $outFile) { $o = ((Get-Content -Raw $outFile) -replace '\s+',' ').Trim(); if ($o.Length -gt 200) { $o = $o.Substring(0,200) }; Say "standalone OUT: $o" }
if (Test-Path $errFile) { $e = ((Get-Content -Raw $errFile) -replace '\s+',' ').Trim(); if ($e.Length -gt 300) { $e = $e.Substring(0,300) }; Say "standalone ERR: $e" }

# Test 2/3: service as RDP user
$svcFile = Join-Path $stateDir "service.json"
try { & $exe service status 2>&1 | ForEach-Object { Say "svc status before: $_" } } catch {}
try { & $exe service start 2>&1 | ForEach-Object { Say "svc start: $_" } } catch { Say "svc start err: $_" }
for ($i=0; $i -lt 30; $i++) { if (Test-Path -LiteralPath $svcFile) { break }; Start-Sleep -Milliseconds 500 }
if (-not (Test-Path -LiteralPath $svcFile)) { Say "NO service.json"; try { Stop-Transcript | Out-Null } catch {}; exit 0 }
$svc = Get-Content -Raw -LiteralPath $svcFile | ConvertFrom-Json
Say "svc url=$($svc.url) pid=$($svc.pid)"
$token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$svc.password))
$headers = @{ Authorization = "Basic $token" }

function Test-Session {
  param([string]$Tag, [string]$Dir, [string]$Text, [string]$ModelId = "deepseek-v4.1-flash-free", [string]$Variant = "high")
  $modelObj = @{ id = $ModelId; providerID = "opencode" }
  if ($Variant) { $modelObj.variant = $Variant }
  $body = @{ location = @{ directory = $Dir }; agent = "build"; model = $modelObj } | ConvertTo-Json -Depth 6 -Compress
  try {
    $r = Invoke-RestMethod -Uri ($svc.url + "/api/session") -Method Post -Headers $headers -ContentType "application/json" -Body $body -TimeoutSec 20
    $sid = [string]$r.data.id
    Say "$Tag session=$sid dir=$Dir model=$ModelId#$Variant"
    $prompt = @{ text = $Text } | ConvertTo-Json -Compress
    $null = Invoke-RestMethod -Uri ($svc.url + "/api/session/$sid/prompt") -Method Post -Headers $headers -ContentType "application/json" -Body $prompt -TimeoutSec 20
    $sw2 = [Diagnostics.Stopwatch]::StartNew()
    $final = $null
    for ($j=0; $j -lt 10; $j++) {
      Start-Sleep -Seconds 2
      try {
        $msgs = Invoke-RestMethod -Uri ($svc.url + "/api/session/$sid/message?order=desc&limit=5") -Headers $headers -TimeoutSec 10
        $final = $msgs
        $hasEnd = @($msgs.data | Where-Object { $_.type -eq 'idle' -or $_.outcome -eq 'failed' }).Count -gt 0
        if ($hasEnd -and $sw2.Elapsed.TotalSeconds -ge 4) { break }
      } catch {}
    }
    Say ("$Tag waited=" + [math]::Round($sw2.Elapsed.TotalSeconds,1))
    foreach ($m in @($final.data)) {
      $err = ""
      if ($m.error) { $err = " errType=$($m.error.type) status=$($m.error.status) retry=$($m.error.retryAfterMs)" }
      $txt = ""
      if ($m.type -eq 'assistant' -and $m.content) { $txt = ((@($m.content) | ForEach-Object { if ($_.text) { $_.text } else { ($_ | ConvertTo-Json -Compress -Depth 3) } }) -join ' ') }
      if ($txt.Length -gt 140) { $txt = $txt.Substring(0,140) }
      Say ("$Tag   msg type=$($m.type) outcome=$($m.outcome) finish=$($m.finish)$err text=$txt")
    }
  } catch { Say "$Tag ERROR: $($_.Exception.Message)" }
}

Test-Session -Tag "tiny" -Dir $work -Text "Reply with exactly: RDP_SVC_OK"
Test-Session -Tag "real" -Dir $work -Text "New task assigned: unit UE01 - UE rewrite 01: core data, tables, localization. Read TASK.md first, follow AGENTS.md and ue/README_UE_REWRITE.md, complete the task in C:\agent-kit, and write the required report UE01_CORE_DATA_LOCALIZATION.md."

# service log tail
$logFile = Join-Path $shareDir "log\opencode.log"
if (Test-Path -LiteralPath $logFile) {
  Say "=== service log matches"
  Get-Content -LiteralPath $logFile -Tail 80 | Where-Object { $_ -match 'mcp connected|Failed to drain|Free usage|ERROR' } | ForEach-Object { Say ("log: " + $_.Substring(0, [Math]::Min(260, $_.Length))) }
}
Say "RDP_DIAG_DONE"
try { Stop-Transcript | Out-Null } catch {}
