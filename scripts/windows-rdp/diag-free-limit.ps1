$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
$pubIp = ""
try { $pubIp = (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip } catch {}
Write-Host "DIAG IP: $pubIp"

$exe = "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path -LiteralPath $exe)) {
  $exe = (Get-ChildItem "C:\npm\prefix" -Recurse -Filter "opencode.exe" -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
}
Write-Host "DIAG exe=$exe"
& $exe --version 2>&1 | Select-Object -First 1 | ForEach-Object { Write-Host "DIAG version: $_" }

$nodeDir = ""
if (Test-Path -LiteralPath "C:\runner-tools\node-dir.txt") { $nodeDir = (Get-Content -Raw -LiteralPath "C:\runner-tools\node-dir.txt").Trim() }
$nodeExe = if ($nodeDir -and (Test-Path -LiteralPath (Join-Path $nodeDir "node.exe"))) { Join-Path $nodeDir "node.exe" } else { (Get-Command node).Source }
$reaEntry = "C:\npm\prefix\node_modules\rea-agents\scripts\rea.mjs"
Write-Host "DIAG node=$nodeExe rea=$reaEntry reaExists=$(Test-Path -LiteralPath $reaEntry)"
$javaHome = "C:\hostedtoolcache\windows\Java_Temurin-Hotspot_jdk\8.0.514-1\x64"
if (-not (Test-Path -LiteralPath $javaHome)) {
  $cand = Get-ChildItem "C:\hostedtoolcache\windows\Java_Temurin-Hotspot_jdk" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($cand) { $javaHome = $cand.FullName }
}
Write-Host "DIAG javaHome=$javaHome exists=$(Test-Path -LiteralPath $javaHome)"

$ws = "C:\agent-kit-diag"
robocopy.exe "$env:GITHUB_WORKSPACE\agent-kit" $ws /E /NFL /NDL /NJH /NJS /NP | Out-Null
New-Item -ItemType Directory -Force -Path "C:\ProgramData\opencode" | Out-Null
Copy-Item -LiteralPath "C:\agent-kit-diag\AGENTS_GLOBAL.md" -Destination "C:\ProgramData\opencode\AGENTS.md" -Force
$emptyDir = "C:\diag-empty"
New-Item -ItemType Directory -Force -Path $emptyDir | Out-Null
$cfgDir = Join-Path $env:USERPROFILE ".config\opencode"
New-Item -ItemType Directory -Force -Path $cfgDir | Out-Null
$cfgPath = Join-Path $cfgDir "opencode.json"

function Write-Cfg {
  param([bool]$WithMcp, [bool]$WithInstr)
  $doc = [ordered]@{
    '$schema' = 'https://opencode.ai/config.json'
    model = 'opencode/deepseek-v4.1-flash-free#high'
    default_agent = 'build'
    permissions = @(
      @{action='*';resource='*';effect='allow'},
      @{action='read';resource='*';effect='allow'},
      @{action='edit';resource='*';effect='allow'},
      @{action='shell';resource='*';effect='allow'},
      @{action='external_directory';resource='*';effect='allow'},
      @{action='webfetch';resource='*';effect='allow'},
      @{action='websearch';resource='*';effect='allow'},
      @{action='skill';resource='*';effect='allow'},
      @{action='subagent';resource='*';effect='allow'},
      @{action='question';resource='*';effect='allow'}
    )
    agents = [ordered]@{
      build = [ordered]@{ model = 'opencode/deepseek-v4.1-flash-free#high' }
      plan = [ordered]@{ model = 'opencode/deepseek-v4.1-flash-free#high' }
    }
  }
  if ($WithInstr) { $doc.instructions = @('C:/ProgramData/opencode/AGENTS.md') }
  if ($WithMcp) {
    $mcpEnv = [ordered]@{}
    if (Test-Path -LiteralPath $javaHome) { $mcpEnv['JAVA_HOME'] = $javaHome }
    $doc.mcp = [ordered]@{
      servers = [ordered]@{
        rea = [ordered]@{
          type = 'local'
          command = @($nodeExe, $reaEntry, 'mcp')
          protocol = 'legacy'
          environment = $mcpEnv
        }
      }
    }
  }
  $json = $doc | ConvertTo-Json -Depth 100
  [IO.File]::WriteAllText($cfgPath, $json, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "DIAG config wrote mcp=$WithMcp instr=$WithInstr bytes=$((Get-Item -LiteralPath $cfgPath).Length)"
}

function Start-Svc {
  param([string]$Tag)
  $svcFile = Join-Path $env:USERPROFILE ".local\state\opencode\service.json"
  try { & $exe service stop 2>&1 | Out-Null } catch {}
  if (Test-Path -LiteralPath $svcFile) {
    try {
      $old = Get-Content -Raw -LiteralPath $svcFile | ConvertFrom-Json
      if ($old.pid) { Stop-Process -Id ([int]$old.pid) -Force -ErrorAction SilentlyContinue }
    } catch {}
    Remove-Item -LiteralPath $svcFile -Force -ErrorAction SilentlyContinue
  }
  Get-Process -Name "opencode" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 800
  & $exe service start 2>&1 | ForEach-Object { Write-Host "DIAG $Tag service start: $_" }
  for ($i = 0; $i -lt 30; $i++) {
    if (Test-Path -LiteralPath $svcFile) { break }
    Start-Sleep -Milliseconds 500
  }
  if (-not (Test-Path -LiteralPath $svcFile)) { Write-Host "DIAG $Tag NO service.json"; return $null }
  $svc = Get-Content -Raw -LiteralPath $svcFile | ConvertFrom-Json
  Write-Host "DIAG $Tag svc url=$($svc.url) pid=$($svc.pid)"
  return $svc
}

function Run-SvcTest {
  param($Svc, [string]$Tag, [string]$Dir, [string]$Text, [string]$ModelId = "deepseek-v4.1-flash-free", [string]$Provider = "opencode", [string]$Variant = "high")
  $token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$Svc.password))
  $headers = @{ Authorization = "Basic $token" }
  $modelObj = @{ id = $ModelId; providerID = $Provider }
  if ($Variant) { $modelObj.variant = $Variant }
  $body = @{ location = @{ directory = $Dir }; agent = "build"; model = $modelObj } | ConvertTo-Json -Depth 6 -Compress
  try {
    $r = Invoke-RestMethod -Uri ($Svc.url + "/api/session") -Method Post -Headers $headers -ContentType "application/json" -Body $body -TimeoutSec 20
    $sid = [string]$r.data.id
    Write-Host "DIAG $Tag created session=$sid dir=$Dir"
    $prompt = @{ text = $Text } | ConvertTo-Json -Compress
    $null = Invoke-RestMethod -Uri ($Svc.url + "/api/session/$sid/prompt") -Method Post -Headers $headers -ContentType "application/json" -Body $prompt -TimeoutSec 20
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $final = $null
    for ($i = 0; $i -lt 15; $i++) {
      Start-Sleep -Seconds 2
      try {
        $msgs = Invoke-RestMethod -Uri ($Svc.url + "/api/session/$sid/message?order=desc&limit=5") -Headers $headers -TimeoutSec 10
        $final = $msgs
        $hasEnd = @($msgs.data | Where-Object { $_.type -eq 'idle' -or $_.outcome -eq 'failed' }).Count -gt 0
        if ($hasEnd -and $sw.Elapsed.TotalSeconds -ge 6) { break }
      } catch {}
    }
    $sec = [math]::Round($sw.Elapsed.TotalSeconds, 1)
    Write-Host "DIAG $Tag waited=$sec msgs:"
    foreach ($m in @($final.data)) {
      $err = ""
      if ($m.error) { $err = " errType=$($m.error.type) status=$($m.error.status) retry=$($m.error.retryAfterMs)" }
      $txt = ""
      if ($m.type -eq 'assistant' -and $m.content) {
        $txt = ((@($m.content) | ForEach-Object { if ($_ -is [string]) { $_ } elseif ($_.text) { $_.text } else { ($_ | ConvertTo-Json -Compress -Depth 4) } }) -join ' ')
      }
      if ($txt.Length -gt 140) { $txt = $txt.Substring(0, 140) }
      Write-Host "DIAG $Tag   msg type=$($m.type) outcome=$($m.outcome) finish=$($m.finish)$err text=$txt"
    }
    try {
      $sess = Invoke-RestMethod -Uri ($Svc.url + "/api/session/$sid") -Headers $headers -TimeoutSec 10
      $sd = $sess.data
      Write-Host "DIAG $Tag session tokens_in=$($sd.tokens_input) tokens_out=$($sd.tokens_output) title=$($sd.title)"
    } catch { Write-Host "DIAG $Tag session get err: $($_.Exception.Message)" }
  } catch {
    Write-Host "DIAG $Tag ERROR: $($_.Exception.Message)"
  }
}

$tiny = "Reply with exactly: PROBE_DIAG_OK"
$realPrompt = "New task assigned: unit UE01 - UE rewrite 01: core data, tables, localization. Read TASK.md first, follow AGENTS.md and ue/README_UE_REWRITE.md, complete the task in C:\agent-kit, and write the required report UE01_CORE_DATA_LOCALIZATION.md."

Write-Cfg -WithMcp $false -WithInstr $false
$svc = Start-Svc -Tag "A"
if ($svc) { Run-SvcTest -Svc $svc -Tag "A" -Dir $emptyDir -Text $tiny }

Write-Cfg -WithMcp $true -WithInstr $false
$svc = Start-Svc -Tag "B"
if ($svc) { Run-SvcTest -Svc $svc -Tag "B" -Dir $emptyDir -Text $tiny }

Write-Cfg -WithMcp $true -WithInstr $true
$svc = Start-Svc -Tag "C"
if ($svc) { Run-SvcTest -Svc $svc -Tag "C" -Dir $ws -Text $realPrompt }

Write-Cfg -WithMcp $false -WithInstr $true
$svc = Start-Svc -Tag "D"
if ($svc) { Run-SvcTest -Svc $svc -Tag "D" -Dir $ws -Text $realPrompt }

Write-Host "DIAG locating opencode logs..."
$found = Get-ChildItem (Join-Path $env:USERPROFILE ".local") -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'opencode.*\.log$|\.log$' -and $_.FullName -match 'opencode' } | Sort-Object LastWriteTime | Select-Object -Last 6
foreach ($f in $found) {
  Write-Host "DIAG === log $($f.FullName) size=$($f.Length)"
  Get-Content -LiteralPath $f.FullName -Tail 60 -ErrorAction SilentlyContinue | Where-Object { $_ -match 'mcp connected|Failed to drain|Free usage|ERROR' } | ForEach-Object { Write-Host ("DIAG log: " + $_.Substring(0, [Math]::Min(320, $_.Length))) }
}
Write-Host "FREE_DIAG_DONE"
