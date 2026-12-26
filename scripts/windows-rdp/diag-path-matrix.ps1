$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
function Say { param([string]$m) Write-Host "PATHM $m" }
$exe = "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path -LiteralPath $exe)) { $exe = (Get-ChildItem "C:\npm\prefix" -Recurse -Filter "opencode.exe" -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Say "ip=$(try { (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip } catch { 'ERR' }) exe=$exe"
function Run-Test {
  param([string]$Tag, [string]$Dir, [string]$Model = "opencode/deepseek-v4.1-flash-free#high", [int]$TimeoutSec = 45)
  if (-not (Test-Path -LiteralPath $Dir)) { Say "$Tag SKIP missing dir=$Dir"; return }
  $out = Join-Path $env:TEMP "path-$Tag.out"
  $err = Join-Path $env:TEMP "path-$Tag.err"
  Remove-Item $out, $err -Force -ErrorAction SilentlyContinue
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model",$Model,"Reply with exactly: PATHM_OK") -WorkingDirectory $Dir -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
  $done = $p.WaitForExit($TimeoutSec * 1000)
  if (-not $done) { try { $p.Kill($true) } catch {} }
  $sec = [math]::Round($sw.Elapsed.TotalSeconds,1)
  $ot = "";
  if (Test-Path -LiteralPath $out) { $ot = (((Get-Content -Raw -LiteralPath $out -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','') -replace '\s+',' ').Trim() }
  $et = "";
  if (Test-Path -LiteralPath $err) { $et = (((Get-Content -Raw -LiteralPath $err -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','') -replace '\s+',' ').Trim() }
  $ok = ($ot -match 'PATHM_OK') -and ($et -notmatch 'Free usage limit|free-limit|429')
  if ($ot.Length -gt 160) { $ot = $ot.Substring(0,160) }
  if ($et.Length -gt 220) { $et = $et.Substring(0,220) }
  Say "$Tag dir=$Dir done=$done sec=$sec PASS=$ok OUT=[$ot] ERR=[$et]"
}

$work = "C:\agent-kit"
$orig = "C:\agent-kit-orig"
if (Test-Path -LiteralPath $orig) { Remove-Item -Recurse -Force -LiteralPath $orig -ErrorAction SilentlyContinue }

Run-Test -Tag "U0_work" -Dir $work

Move-Item -LiteralPath $work -Destination $orig -Force
New-Item -ItemType Directory -Force -Path $work | Out-Null
Run-Test -Tag "U1_empty_samepath" -Dir $work

Run-Test -Tag "U2_orig_content_movedpath" -Dir $orig

$copy = "C:\diag-full-copy"
if (Test-Path -LiteralPath $copy) { Remove-Item -Recurse -Force -LiteralPath $copy -ErrorAction SilentlyContinue }
& robocopy.exe $orig $copy /E /NFL /NDL /NJH /NJS /NP | Out-Null
Run-Test -Tag "U3_fullcopy_newpath" -Dir $copy

$ue = "C:\agent-kit-ue"
if (Test-Path -LiteralPath $ue) { Remove-Item -Recurse -Force -LiteralPath $ue -ErrorAction SilentlyContinue }
Move-Item -LiteralPath $work -Destination "C:\agent-kit-empty-tmp" -Force
& robocopy.exe $orig $ue /E /NFL /NDL /NJH /NJS /NP | Out-Null
Run-Test -Tag "U4_agentkitue_newpath" -Dir $ue

# Restore original C:\agent-kit
Remove-Item -Recurse -Force -LiteralPath $work -ErrorAction SilentlyContinue
Move-Item -LiteralPath $orig -Destination $work -Force
Run-Test -Tag "U5_work_again" -Dir $work
Say "PATHM_DONE"
