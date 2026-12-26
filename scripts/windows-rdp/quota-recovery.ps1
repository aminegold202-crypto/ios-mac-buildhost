param([switch]$FunctionsOnly)

# Drunken Goddess 5-agent Windows RDP watchdog (no-VPN workflow, 2026-12-25).
# - Ensures the runner has a task and an OpenCode session (prompt: "complete").
# - Periodically saves a checkpoint of the agent workspace + OpenCode DB to release "agent-state".
# - On free-limit: sends "complete" to the session first, saves a final checkpoint,
#   dispatches a replacement run for the same agent number, then lets the RDP shut down.
# - On task completion: saves checkpoint and immediately assigns the next queued task.
# Never deletes OpenCode sessions; never uses VPN/proxy rotation.

$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"

$script:ProgramDataDir = "C:\ProgramData\opencode"
$script:ConfigPath = Join-Path $script:ProgramDataDir "runner-config.json"
$script:LogPath = Join-Path $script:ProgramDataDir "quota-recovery.log"
$script:ShutdownRequestPath = Join-Path $script:ProgramDataDir "shutdown-request.json"
$script:WorkDir = "C:\agent-kit"
$script:AgentDir = Join-Path $script:WorkDir ".agent"
$script:StatePath = Join-Path $script:AgentDir "watchdog-state.json"
$script:CurrentTaskPath = Join-Path $script:AgentDir "current-task.json"
$script:QueuePath = Join-Path $script:AgentDir "queue.json"
$script:SessionPath = Join-Path $script:AgentDir "session.json"
$script:LegacyTaskPath = Join-Path $script:ProgramDataDir "agent-current-task.json"
$script:LegacyQueuePath = Join-Path $script:ProgramDataDir "agent-queue.json"
$script:WatchdogVersion = "2026-12-26-ue20-max-g33"
# Wave id intentionally stays g31: existing agents 1-13 checkpoints carry this marker.
# Changing it would force a wave switch/reset on restart; new agents 14-20 have no marker
# and therefore switch immediately to their AgentInitialTask entries.
$script:UeWaveId = "ue13-high-2026-12-26-g31"
$script:PollSeconds = 8
$script:ProbeWaitSeconds = 18
$script:CheckpointIntervalSeconds = 120

$script:TaskCatalog = @{
  "U15" = @{ unit = "U15"; task = "U15_version_text_verify.md"; report = "U15_VERSION_TEXT_VERIFY.md"; title = "1.2 version / text verification" }
  "U14" = @{ unit = "U14"; task = "U14_game_menu_pause.md"; report = "A04_GAMEMENU.md"; title = "Game menu / WB_GameMenu pause overlay" }
  "U16" = @{ unit = "U16"; task = "U16_sim_verify_settings.md"; report = "U16_SIM_SETTINGS_VERIFY.md"; title = "Simulator verification - settings" }
  "U17" = @{ unit = "U17"; task = "U17_sim_verify_match_e2e.md"; report = "U17_SIM_MATCH_E2E.md"; title = "Simulator verification - match e2e" }
  "U20" = @{ unit = "U20"; task = "U20_final_audit_delivery.md"; report = "U20_FINAL_AUDIT.md"; title = "Final audit + delivery" }
  "F01" = @{ unit = "F01"; task = "F01_famrule_gaps.md"; report = "F01_FAMRULE_GAPS.md"; title = "FamRule disclosure closure (post-20 follow-up)" }
  "F02" = @{ unit = "F02"; task = "F02_bar_disclosures.md"; report = "F02_BAR_DISCLOSURES.md"; title = "Bar/souls disclosures (post-20 follow-up)" }
  "F03" = @{ unit = "F03"; task = "F03_matchworld_vfx.md"; report = "F03_MATCHWORLD_VFX.md"; title = "MatchWorld special-effect gating (post-20 follow-up)" }
  "F04" = @{ unit = "F04"; task = "F04_match_gaps.md"; report = "F04_MATCH_GAPS.md"; title = "Match widget gaps audit (post-20 follow-up)" }
  "F05" = @{ unit = "F05"; task = "F05_final_audit_refresh.md"; report = "F05_FINAL_AUDIT_REFRESH.md"; title = "Final audit refresh (post-20 follow-up)" }
  "F06" = @{ unit = "F06"; task = "F06_pickglass_cancel_fix.md"; report = "F06_PICKGLASS_CANCEL_FIX.md"; title = "MatchUI pickGlass non-cancel outside-tap fix (post-20 follow-up)" }
  "F07" = @{ unit = "F07"; task = "F07_docs_sync_a.md"; report = "F07_DOCS_SYNC_A.md"; title = "Context docs sync A: SESSION_CONTEXT/status/release notes (post-20 follow-up)" }
  "F08" = @{ unit = "F08"; task = "F08_docs_sync_b.md"; report = "F08_DOCS_SYNC_B.md"; title = "Context docs sync B: unit plan/evidence ledger (post-20 follow-up)" }
  "F09" = @{ unit = "F09"; task = "F09_gap_register.md"; report = "F09_GAP_REGISTER.md"; title = "Stub/log-only gap register refresh (post-20 follow-up)" }
  "F10" = @{ unit = "F10"; task = "F10_text_key_audit.md"; report = "F10_TEXT_KEY_AUDIT.md"; title = "Text key/localization integrity audit (post-20 follow-up)" }
  "F11" = @{ unit = "F11"; task = "F11_match_rules_effects_audit.md"; report = "F11_MATCH_RULES_EFFECTS_AUDIT.md"; title = "Match rules / special-effect coverage audit (post-20 follow-up)" }
  "F12" = @{ unit = "F12"; task = "F12_gamemenu_wiring_audit.md"; report = "F12_GAMEMENU_WIRING_AUDIT.md"; title = "WB_GameMenu button/pause wiring audit (post-20 follow-up)" }
  "F13" = @{ unit = "F13"; task = "F13_match_scenario_hooks.md"; report = "F13_MATCH_SCENARIO_HOOKS.md"; title = "U17 match scenario debug-hook matrix (post-20 follow-up)" }
  "F14" = @{ unit = "F14"; task = "F14_match_asset_audit.md"; report = "F14_MATCH_ASSET_AUDIT.md"; title = "Match asset/fallback integrity audit (post-20 follow-up)" }
  "G01" = @{ unit = "G01"; task = "G01_audio_fidelity.md"; report = "G01_AUDIO_FIDELITY.md"; title = "Overall fidelity: audio engine BGM/SE/voice + settings volumes" }
  "G02" = @{ unit = "G02"; task = "G02_search_scene.md"; report = "G02_SEARCH_SCENE.md"; title = "Overall fidelity: Search mode 3D scene / player / interaction" }
  "G03" = @{ unit = "G03"; task = "G03_search_rules_ui.md"; report = "G03_SEARCH_RULES_UI.md"; title = "Overall fidelity: Search rules/UI + match-loop integration" }
  "G04" = @{ unit = "G04"; task = "G04_event_script_runtime.md"; report = "G04_EVENT_SCRIPT_RUNTIME.md"; title = "Overall fidelity: event-script runtime (DGScript/DGLua) + scripts" }
  "G05" = @{ unit = "G05"; task = "G05_endings_credits.md"; report = "G05_ENDINGS_CREDITS.md"; title = "Overall fidelity: endings, credits, staff roll + unlock persistence" }
  "G06" = @{ unit = "G06"; task = "G06_meta_screens_save.md"; report = "G06_META_SCREENS_SAVE.md"; title = "Overall fidelity: meta/progression screens + faithful save/continue" }
  "G07" = @{ unit = "G07"; task = "G07_match_asset_fidelity.md"; report = "G07_MATCH_ASSET_FIDELITY.md"; title = "Overall fidelity: match/asset fidelity residue" }
  "G08" = @{ unit = "G08"; task = "G08_intro_3d_fidelity.md"; report = "G08_INTRO_3D_FIDELITY.md"; title = "Overall fidelity: 3D intro/bar visual fidelity residue" }
  "G10" = @{ unit = "G10"; task = "G10_text_localization_fidelity.md"; report = "G10_TEXT_LOCALIZATION_FIDELITY.md"; title = "Overall fidelity: text/localization lookup + typography" }
  "G11" = @{ unit = "G11"; task = "G11_menu_comics_gallery.md"; report = "G11_MENU_COMICS_GALLERY.md"; title = "Overall fidelity: title/menu/comics gallery + transitions" }
  "G12" = @{ unit = "G12"; task = "G12_progression_mechanics.md"; report = "G12_PROGRESSION_MECHANICS.md"; title = "Overall fidelity: progression mechanics (difficulty/challenge/rewards/growth)" }
  "G13" = @{ unit = "G13"; task = "G13_match_hud_fidelity.md"; report = "G13_MATCH_HUD_FIDELITY.md"; title = "Overall fidelity: match HUD 2D layout/animations" }
  "G14" = @{ unit = "G14"; task = "G14_platform_input_lifecycle.md"; report = "G14_PLATFORM_INPUT_LIFECYCLE.md"; title = "Overall fidelity: platform input/lifecycle/device integration" }
  "H01" = @{ unit = "H01"; task = "H01_g04_script_coverage.md"; report = "H01_G04_SCRIPT_COVERAGE.md"; title = "Follow-up: G04 event script opcode/full-script coverage" }
  "H02" = @{ unit = "H02"; task = "H02_g01_audio_volume_audit.md"; report = "H02_G01_AUDIO_VOLUME_AUDIT.md"; title = "Follow-up: G01 audio settings volume/mute wiring audit" }
  "H03" = @{ unit = "H03"; task = "H03_g07_match_integration.md"; report = "H03_G07_MATCH_INTEGRATION.md"; title = "Follow-up: G07 match integration regression audit" }
  "H04" = @{ unit = "H04"; task = "H04_g06_static_compile_audit.md"; report = "H04_G06_STATIC_COMPILE_AUDIT.md"; title = "Follow-up: G06 static compile-hardening + save round-trip audit" }
  "H05" = @{ unit = "H05"; task = "H05_g02_search_input.md"; report = "H05_G02_SEARCH_INPUT.md"; title = "Follow-up: G02 search walk/look input + hooks audit" }
  "H06" = @{ unit = "H06"; task = "H06_g10_text_audit.md"; report = "H06_G10_TEXT_AUDIT.md"; title = "Follow-up: G10 new-screen localization audit" }
  "H07" = @{ unit = "H07"; task = "H07_g11_frontend_wiring.md"; report = "H07_G11_FRONTEND_WIRING.md"; title = "Follow-up: G11 front-end wiring audit after G05/G06" }
  "H08" = @{ unit = "H08"; task = "H08_g12_progression_save_audit.md"; report = "H08_G12_PROGRESSION_SAVE_AUDIT.md"; title = "Follow-up: G12 progression/save persistence audit" }
  "H09" = @{ unit = "H09"; task = "H09_g13_match_hud_audit.md"; report = "H09_G13_MATCH_HUD_AUDIT.md"; title = "Follow-up: G13 match HUD integration audit" }
  "H10" = @{ unit = "H10"; task = "H10_g14_touch_bridge.md"; report = "H10_G14_TOUCH_BRIDGE.md"; title = "Follow-up: G14 remote touch bridge fix + lifecycle audit" }
  "H11" = @{ unit = "H11"; task = "H11_g05_integration_debug.md"; report = "H11_G05_INTEGRATION_DEBUG.md"; title = "Follow-up: G05 endings/credits integration + credits debug hook" }
  "H12" = @{ unit = "H12"; task = "H12_g08_flow_lifecycle.md"; report = "H12_G08_FLOW_LIFECYCLE.md"; title = "Follow-up: G08 flow transitions / overlay lifecycle audit" }
  "UE01" = @{ unit = "UE01"; task = "UE01_core_data_localization.md"; report = "UE01_CORE_DATA_LOCALIZATION.md"; title = "UE rewrite 01: core data, tables, localization" }
  "UE02" = @{ unit = "UE02"; task = "UE02_bootstrap_settings_save.md"; report = "UE02_BOOTSTRAP_SETTINGS_SAVE.md"; title = "UE rewrite 02: bootstrap, settings, save, progression, platform" }
  "UE03" = @{ unit = "UE03"; task = "UE03_audio_movie_input.md"; report = "UE03_AUDIO_MOVIE_INPUT.md"; title = "UE rewrite 03: audio engine, movie player, input & remote control" }
  "UE04" = @{ unit = "UE04"; task = "UE04_match_rules.md"; report = "UE04_MATCH_RULES.md"; title = "UE rewrite 04: match rules v1.2 (Rules.swift)" }
  "UE05" = @{ unit = "UE05"; task = "UE05_wb_layout_widgets.md"; report = "UE05_WB_LAYOUT_WIDGETS.md"; title = "UE rewrite 05: WB layout model, animation, drawing widgets" }
  "UE06" = @{ unit = "UE06"; task = "UE06_wb_view_renderer.md"; report = "UE06_WB_VIEW_RENDERER.md"; title = "UE rewrite 06: WB tree view/renderer (WBView.swift)" }
  "UE07" = @{ unit = "UE07"; task = "UE07_frontend_screens.md"; report = "UE07_FRONTEND_SCREENS.md"; title = "UE rewrite 07: front-end boot/title/difficulty screens" }
  "UE08" = @{ unit = "UE08"; task = "UE08_game_flow.md"; report = "UE08_GAME_FLOW.md"; title = "UE rewrite 08: game flow, overlays, transitions, hooks" }
  "UE09" = @{ unit = "UE09"; task = "UE09_settings_ui_dialogs.md"; report = "UE09_SETTINGS_UI_DIALOGS.md"; title = "UE rewrite 09: settings UI, choice, help, tips, toast dialogs" }
  "UE10" = @{ unit = "UE10"; task = "UE10_meta_ui_screens.md"; report = "UE10_META_UI_SCREENS.md"; title = "UE rewrite 10: item/soul/trick/reward/dialogue meta UI" }
  "UE11" = @{ unit = "UE11"; task = "UE11_match_cards_flowui.md"; report = "UE11_MATCH_CARDS_FLOWUI.md"; title = "UE rewrite 11: match card model and choice/film/coin-flip UI" }
  "UE12" = @{ unit = "UE12"; task = "UE12_match_world.md"; report = "UE12_MATCH_WORLD.md"; title = "UE rewrite 12: match world scene (MatchWorld.swift)" }
  "UE13" = @{ unit = "UE13"; task = "UE13_match_ui_core.md"; report = "UE13_MATCH_UI_CORE.md"; title = "UE rewrite 13: match UI core loop A (MatchUI.swift 1-1754)" }
  "UE14" = @{ unit = "UE14"; task = "UE14_match_ui_flow.md"; report = "UE14_MATCH_UI_FLOW.md"; title = "UE rewrite 14: match UI flow B (MatchUI.swift 1755-3480)" }
  "UE15" = @{ unit = "UE15"; task = "UE15_script_runtime_event.md"; report = "UE15_SCRIPT_RUNTIME_EVENT.md"; title = "UE rewrite 15: script parser/runtime and event scene" }
  "UE16" = @{ unit = "UE16"; task = "UE16_endings_credits.md"; report = "UE16_ENDINGS_CREDITS.md"; title = "UE rewrite 16: endings and credits scenes" }
  "UE17" = @{ unit = "UE17"; task = "UE17_search_scene.md"; report = "UE17_SEARCH_SCENE.md"; title = "UE rewrite 17: search mode types and scene controller" }
  "UE18" = @{ unit = "UE18"; task = "UE18_search_renderer_hud.md"; report = "UE18_SEARCH_RENDERER_HUD.md"; title = "UE rewrite 18: search renderer, shaders, HUD and view host" }
  "UE19" = @{ unit = "UE19"; task = "UE19_bar_data_renderer.md"; report = "UE19_BAR_DATA_RENDERER.md"; title = "UE rewrite 19: bar data and scene renderer" }
  "UE20" = @{ unit = "UE20"; task = "UE20_bar_view_walk_shaders.md"; report = "UE20_BAR_VIEW_WALK_SHADERS.md"; title = "UE rewrite 20: bar shaders, bar view and walk controller" }
  "UE21" = @{ unit = "UE21"; task = "UE21_ue_build_ios_config.md"; report = "UE21_UE_BUILD_IOS_CONFIG.md"; title = "UE rewrite 21: UE 5.8 project build, module and iOS packaging configuration" }
  "UE22" = @{ unit = "UE22"; task = "UE22_game_data_staging_manifest.md"; report = "UE22_DATA_STAGING_MANIFEST.md"; title = "UE rewrite 22: original game data staging, manifest and verification tooling" }
  "UE23" = @{ unit = "UE23"; task = "UE23_debug_hooks_selftest.md"; report = "UE23_DEBUG_HOOKS_SELFTEST.md"; title = "UE rewrite 23: DG_* debug hooks, console variables and self-test registry" }
  "UE24" = @{ unit = "UE24"; task = "UE24_static_verification_harness.md"; report = "UE24_STATIC_VERIFICATION_HARNESS.md"; title = "UE rewrite 24: static verification harness for all UE rewrite units" }
  "UE25" = @{ unit = "UE25"; task = "UE25_asset_reference_registry.md"; report = "UE25_ASSET_REFERENCE_REGISTRY.md"; title = "UE rewrite 25: asset reference registry and PENDING ASSET gap ledger" }
  "UE26" = @{ unit = "UE26"; task = "UE26_integration_review.md"; report = "UE26_INTEGRATION_REVIEW.md"; title = "UE rewrite 26: independent cross-module integration review and API contract audit" }
  "UE27" = @{ unit = "UE27"; task = "UE27_debug_selftest_audit.md"; report = "UE27_DEBUG_SELFTEST_AUDIT.md"; title = "UE rewrite 27: debug hook, self-test and diagnostic readiness audit" }
}

$script:AgentInitialTask = @{
  1 = "UE01"
  2 = "UE02"
  3 = "UE03"
  4 = "UE04"
  5 = "UE05"
  6 = "UE06"
  7 = "UE07"
  8 = "UE08"
  9 = "UE09"
  10 = "UE10"
  11 = "UE11"
  12 = "UE12"
  13 = "UE13"
  14 = "UE21"
  15 = "UE22"
  16 = "UE23"
  17 = "UE24"
  18 = "UE25"
  19 = "UE26"
  20 = "UE27"
}

# Proven method extended to 20 agents: agents 1-13 take UE01-UE13 as primary
# tasks; seven of them pick up UE14-UE20 as queued second tasks after completing
# their primary task; agents 14-18 take the UE21-UE25 cross-cutting tasks
# (iOS build config, data staging, debug hooks, verification harness, asset
# registry); agents 19-20 take UE26-UE27 review/debug audit tasks as primaries.
$script:AgentFollowupQueue = @{
  1 = @("UE20")
  2 = @("UE15")
  3 = @("UE16")
  5 = @("UE18")
  10 = @("UE14")
  11 = @("UE17")
  12 = @("UE19")
}

try { New-Item -ItemType Directory -Force -Path $script:ProgramDataDir, "C:\runner-tools" | Out-Null } catch {}

function Write-Log {
  param([string]$Message)
  try {
    $line = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    Add-Content -LiteralPath $script:LogPath -Value $line -Encoding UTF8
    Write-Host $line
  } catch {}
}

function ConvertTo-Hashtable {
  param($Object)
  if ($null -eq $Object) { return $null }
  if ($Object -is [System.Collections.IDictionary]) { return $Object }
  if ($Object -is [pscustomobject]) {
    $h = @{}
    foreach ($p in $Object.PSObject.Properties) { $h[$p.Name] = ConvertTo-Hashtable $p.Value }
    return $h
  }
  if (($Object -is [System.Collections.IEnumerable]) -and -not ($Object -is [string])) {
    $list = @()
    foreach ($v in $Object) { $list += ,(ConvertTo-Hashtable $v) }
    return $list
  }
  return $Object
}

function Read-JsonFile {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  try {
    $raw = Get-Content -Raw -LiteralPath $Path -ErrorAction Stop
    if (-not $raw) { return $null }
    return (ConvertTo-Hashtable ($raw | ConvertFrom-Json))
  } catch {
    Write-Log "JSON read error ${Path}: $($_.Exception.Message)"
    return $null
  }
}

function Write-JsonFile {
  param([string]$Path, $Object)
  try {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    $json = $Object | ConvertTo-Json -Depth 16
    [IO.File]::WriteAllText($Path, $json, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
    return $true
  } catch {
    Write-Log "JSON write error ${Path}: $($_.Exception.Message)"
    return $false
  }
}

function Get-WatchdogConfig {
  $cfg = Read-JsonFile -Path $script:ConfigPath
  if (-not $cfg) { throw "Runner config missing: $($script:ConfigPath)" }
  foreach ($k in @("agent", "agentName", "repo", "runId", "runNumber", "token", "pythonExe", "checkpointScript", "checkpointStateDir", "opencodeDb", "downloadsDir", "workDir")) {
    if (-not $cfg.ContainsKey($k) -or -not $cfg[$k]) { throw "Runner config missing key: $k" }
  }
  return $cfg
}

function New-WatchdogState {
  return @{
    handledErrors = @{}
    handledCompletions = @{}
    shutdownRequested = $false
  }
}

function Load-WatchdogState {
  $state = $null
  try {
    if (Test-Path -LiteralPath $script:StatePath) {
      $raw = Get-Content -Raw -LiteralPath $script:StatePath -ErrorAction Stop
      if ($raw) { $state = ConvertTo-Hashtable ($raw | ConvertFrom-Json) }
    }
  } catch {
    Write-Log "State load error: $($_.Exception.Message)"
  }
  if (-not $state -or -not ($state -is [System.Collections.IDictionary])) { $state = New-WatchdogState }
  foreach ($key in @("handledErrors", "handledCompletions")) {
    if (-not $state.ContainsKey($key) -or -not ($state[$key] -is [System.Collections.IDictionary])) { $state[$key] = @{} }
  }
  if (-not $state.ContainsKey("shutdownRequested")) { $state["shutdownRequested"] = $false }
  if (-not $state.ContainsKey("replacementTimes") -or -not ($state["replacementTimes"] -is [System.Collections.IEnumerable]) -or ($state["replacementTimes"] -is [string])) { $state["replacementTimes"] = @() }
  return $state
}

function Save-WatchdogState {
  param($State)
  [void](Write-JsonFile -Path $script:StatePath -Object $State)
}

function Get-OpenCodeService {
  $files = @(Get-ChildItem -Path "C:\Users\*\.local\state\opencode\service.json" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
  foreach ($f in $files) {
    try {
      $j = Get-Content -Raw -LiteralPath $f.FullName -ErrorAction Stop | ConvertFrom-Json
      if (-not $j.url -or -not $j.password) { continue }
      $token = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("opencode:" + [string]$j.password))
      $headers = @{ Authorization = "Basic $token" }
      $null = Invoke-RestMethod -Uri ([string]$j.url + "/api/session?order=desc&limit=1") -Headers $headers -TimeoutSec 5
      return @{ Url = [string]$j.url; Headers = $headers; File = $f.FullName }
    } catch {}
  }
  return $null
}

function Invoke-OpenCodeApi {
  param($Svc, [string]$Path, [string]$Method = "Get", $Body = $null, [int]$TimeoutSec = 15)
  $params = @{
    Uri = ($Svc.Url + $Path)
    Headers = $Svc.Headers
    Method = $Method
    TimeoutSec = $TimeoutSec
    ErrorAction = "Stop"
  }
  if ($null -ne $Body) {
    $json = $Body | ConvertTo-Json -Depth 12 -Compress
    $params.ContentType = "application/json"
    $params.Body = [Text.Encoding]::UTF8.GetBytes($json)
  }
  return Invoke-RestMethod @params
}

function Get-OpenCodeSessions {
  param($Svc, [int]$Limit = 12)
  try {
    $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session?order=desc&limit=$Limit" -TimeoutSec 8
    return @($r.data)
  } catch {
    return @()
  }
}

function Test-SessionExists {
  param($Svc, [string]$SessionId)
  if (-not $SessionId) { return $false }
  try {
    $null = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/message?order=desc&limit=1") -TimeoutSec 8
    return $true
  } catch {
    return $false
  }
}

function Approve-PendingPermissions {
  param($Svc, $Sessions)
  foreach ($s in @($Sessions)) {
    if (-not $s -or -not $s.id) { continue }
    try {
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + [string]$s.id + "/permission") -TimeoutSec 5
      foreach ($p in @($r.data)) {
        if (-not $p -or -not $p.id) { continue }
        $body = @{ decision = "always" }
        $null = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + [string]$s.id + "/permission/" + [string]$p.id + "/reply") -Method "Post" -Body $body -TimeoutSec 5
        Write-Log "Auto-approved pending permission request $($p.id) session=$($s.id) action=$($p.action)"
      }
    } catch {}
  }
}

function Send-OpenCodePrompt {
  param($Svc, [string]$SessionId, [string]$Text)
  $body = @{ text = $Text }
  return Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/prompt") -Method "Post" -Body $body -TimeoutSec 20
}

function New-OpenCodeSession {
  param($Svc)
  $body = @{
    location = @{ directory = $script:WorkDir }
    agent = "build"
    model = @{ id = "deepseek-v4.1-flash-free"; providerID = "opencode"; variant = "max" }
  }
  $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session" -Method "Post" -Body $body -TimeoutSec 20
  if (-not $r -or -not $r.data -or -not $r.data.id) { throw "Session create returned no data.id" }
  return $r.data
}

function Test-SessionReply {
  param($Svc, [string]$SessionId, [int]$TimeoutSeconds = 18)
  $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
  while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 3
    try {
      Approve-PendingPermissions -Svc $Svc -Sessions @(@{ id = $SessionId })
      $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/message?order=desc&limit=8") -TimeoutSec 10
      foreach ($m in @($r.data)) {
        if (-not $m) { continue }
        if ($m.type -eq "user") { break }
        if ($m.error) {
          $errJson = $m.error | ConvertTo-Json -Compress -Depth 6
          $retryAfterMs = [long]0
          try { if ($m.error.retryAfterMs) { $retryAfterMs = [long]$m.error.retryAfterMs } } catch {}
          if ($errJson -match "free-limit|FreeUsageLimit|Free usage limit|usage limit reached|QuotaExceeded") {
            return @{ Status = "free_limit"; MessageId = [string]$m.id; Error = $errJson; RetryAfterMs = $retryAfterMs }
          }
          return @{ Status = "other_error"; MessageId = [string]$m.id; Error = $errJson; RetryAfterMs = $retryAfterMs }
        }
        if ($m.type -eq "assistant" -or $m.type -eq "synthetic" -or $m.type -eq "shell") {
          return @{ Status = "ok"; MessageId = [string]$m.id; Error = ""; RetryAfterMs = [long]0 }
        }
        if ($m.type -eq "idle" -and [string]$m.outcome -eq "succeeded") {
          return @{ Status = "ok"; MessageId = [string]$m.id; Error = ""; RetryAfterMs = [long]0 }
        }
      }
    } catch {
      Write-Log "Polling session ${SessionId} failed: $($_.Exception.Message)"
    }
  }
  return @{ Status = "pending"; MessageId = ""; Error = ""; RetryAfterMs = [long]0 }
}

function Get-TaskSpec {
  param([string]$Unit)
  if ($Unit -and $script:TaskCatalog.ContainsKey($Unit)) { return $script:TaskCatalog[$Unit] }
  return $null
}

function ConvertTo-UtcDate {
  param([string]$Text)
  try {
    return [DateTime]::Parse($Text, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind).ToUniversalTime()
  } catch { return $null }
}

function Update-TaskMarkdown {
  param($Task)
  $taskFile = ""
  if ($Task -and $Task.task) { $taskFile = [string]$Task.task }
  if (-not $taskFile) { return $false }
  $path = Join-Path (Join-Path $script:WorkDir "tasks") $taskFile
  if (-not (Test-Path -LiteralPath $path)) {
    Write-Log "Task spec file missing: $path"
    return $false
  }
  try {
    $text = Get-Content -Raw -LiteralPath $path -ErrorAction Stop
    [IO.File]::WriteAllText((Join-Path $script:WorkDir "TASK.md"), $text, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
    return $true
  } catch {
    Write-Log "Could not write TASK.md: $($_.Exception.Message)"
    return $false
  }
}

function New-TaskRecord {
  param([string]$Unit)
  $spec = Get-TaskSpec -Unit $Unit
  if (-not $spec) { return $null }
  $now = (Get-Date).ToUniversalTime().ToString("o")
  return @{
    agent = $script:AgentNumber
    agentName = $script:AgentName
    unit = [string]$spec.unit
    task = [string]$spec.task
    report = [string]$spec.report
    title = [string]$spec.title
    assignedAt = $now
    status = "assigned"
    sessionId = ""
  }
}

function Save-CurrentTask {
  param($Task)
  if (-not $Task) { return }
  $Task.updatedAt = (Get-Date).ToUniversalTime().ToString("o")
  [void](Write-JsonFile -Path $script:CurrentTaskPath -Object $Task)
  [void](Write-JsonFile -Path $script:LegacyTaskPath -Object $Task)
}

function Get-CurrentTask {
  $task = Read-JsonFile -Path $script:CurrentTaskPath
  if (-not $task) { $task = Read-JsonFile -Path $script:LegacyTaskPath }
  if ($task -and $task.unit -and (Get-TaskSpec -Unit ([string]$task.unit))) {
    $spec = Get-TaskSpec -Unit ([string]$task.unit)
    if (-not $task.ContainsKey("task") -or -not $task.task) { $task.task = [string]$spec.task }
    if (-not $task.ContainsKey("report") -or -not $task.report) { $task.report = [string]$spec.report }
    if (-not $task.ContainsKey("title") -or -not $task.title) { $task.title = [string]$spec.title }
    if (-not $task.ContainsKey("status") -or -not $task.status) { $task.status = "assigned" }
    if (-not $task.ContainsKey("assignedAt") -or -not $task.assignedAt) { $task.assignedAt = (Get-Date).ToUniversalTime().ToString("o") }
    return $task
  }
  return $null
}

function Get-TaskQueue {
  $doc = Read-JsonFile -Path $script:QueuePath
  if (-not $doc) { $doc = Read-JsonFile -Path $script:LegacyQueuePath }
  $items = @()
  if ($doc -is [System.Collections.IDictionary]) {
    if ($doc.ContainsKey("queue")) { $items = @($doc["queue"]) }
  } elseif ($doc -is [System.Collections.IEnumerable] -and -not ($doc -is [string])) {
    $items = @($doc)
  }
  $out = @()
  foreach ($it in $items) {
    $unit = ([string]$it).Trim().ToUpperInvariant()
    if ($script:TaskCatalog.ContainsKey($unit)) { $out += $unit }
  }
  return $out
}

function Save-TaskQueue {
  param([string[]]$Queue)
  $doc = @{ queue = @($Queue) }
  [void](Write-JsonFile -Path $script:QueuePath -Object $doc)
  [void](Write-JsonFile -Path $script:LegacyQueuePath -Object $doc)
}

function Test-TaskReportExists {
  param($Task)
  if (-not $Task -or -not $Task.report) { return $false }
  $path = Join-Path $script:WorkDir ([string]$Task.report)
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  try {
    $fi = Get-Item -LiteralPath $path -ErrorAction Stop
    if ($fi.Length -le 0) { return $false }
    $assigned = ConvertTo-UtcDate -Text ([string]$Task.assignedAt)
    if ($assigned -and ($fi.LastWriteTimeUtc -lt $assigned.AddSeconds(-5))) { return $false }
    return $true
  } catch { return $false }
}

function Invoke-CheckpointSave {
  param([string]$Reason, [int]$Retries = 2)
  $cfg = $script:Cfg
  $env:DG_REPO = [string]$cfg.repo
  $env:DG_CHECKPOINT_TOKEN = [string]$cfg.token
  $env:DG_RUN_ID = [string]$cfg.runId
  $env:DG_RUN_NUMBER = [string]$cfg.runNumber
  $env:DG_CHECKPOINT_STATE_DIR = [string]$cfg.checkpointStateDir
  $env:DG_OPENCODE_DB = [string]$cfg.opencodeDb
  $env:DG_DOWNLOADS_DIR = [string]$cfg.downloadsDir
  $python = [string]$cfg.pythonExe
  $scriptPath = [string]$cfg.checkpointScript
  $unit = ""
  $task = Get-CurrentTask
  if ($task) { $unit = [string]$task.unit }
  for ($attempt = 1; $attempt -le $Retries; $attempt++) {
    try {
      # PowerShell 5 drops an empty native-command argument, so omit --unit when unknown.
      $cliArgs = @($scriptPath, "save", "--work", $script:WorkDir, "--agent", $script:AgentName)
      if ($unit) { $cliArgs += @("--unit", $unit) }
      $cliArgs += "--final"
      $out = (& $python @cliArgs 2>&1 | Out-String).Trim()
      if ($LASTEXITCODE -eq 0) {
        Write-Log "Checkpoint saved ($Reason, attempt $attempt): $out"
        return $true
      }
      Write-Log "Checkpoint save failed ($Reason, attempt $attempt) rc=${LASTEXITCODE}: $out"
    } catch {
      Write-Log "Checkpoint save error ($Reason, attempt $attempt): $($_.Exception.Message)"
    }
    Start-Sleep -Seconds 4
  }
  return $false
}

function Get-GitHubHeaders {
  return @{
    Authorization = "Bearer $([string]$script:Cfg.token)"
    Accept = "application/vnd.github+json"
    "X-GitHub-Api-Version" = "2022-11-28"
    "User-Agent" = "dg-agent-watchdog"
  }
}

function Get-ActiveRunsForAgent {
  param([int]$AgentNum, [string]$ExcludeRunId = "")
  $runs = @()
  try {
    $resp = Invoke-RestMethod -Headers (Get-GitHubHeaders) -Uri "https://api.github.com/repos/$([string]$script:Cfg.repo)/actions/workflows/windows-rdp.yml/runs?per_page=50" -TimeoutSec 20
    $runs = @($resp.workflow_runs)
  } catch {
    Write-Log "Run list check failed: $($_.Exception.Message)"
    return @()
  }
  $out = @()
  foreach ($r in $runs) {
    if (-not $r) { continue }
    $id = [string]$r.id
    if ($ExcludeRunId -and ($id -eq $ExcludeRunId)) { continue }
    $st = [string]$r.status
    if ($st -notin @("queued", "in_progress", "waiting", "pending", "requested")) { continue }
    $title = [string]$r.display_title
    if ($title -match ("agent-" + $AgentNum + "\b")) { $out += $r }
  }
  return $out
}

function Request-ReplacementRun {
  $exclude = [string]$script:Cfg.runId
  $existing = @(Get-ActiveRunsForAgent -AgentNum $script:AgentNumber -ExcludeRunId $exclude)
  if ($existing.Count -gt 0) {
    Write-Log "Replacement already active/queued for agent-$($script:AgentNumber): run $($existing[0].id) ($($existing[0].status))"
    return $true
  }
  try {
    $body = @{ ref = "main"; inputs = @{ agent = [string]$script:AgentNumber } } | ConvertTo-Json -Depth 5 -Compress
    $headers = Get-GitHubHeaders
    $headers["Content-Type"] = "application/json"
    $null = Invoke-RestMethod -Method Post -Headers $headers -Uri "https://api.github.com/repos/$([string]$script:Cfg.repo)/actions/workflows/windows-rdp.yml/dispatches" -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 25
    Write-Log "Dispatched replacement windows-rdp run for agent-$($script:AgentNumber)."
    return $true
  } catch {
    Write-Log "Replacement dispatch failed: $($_.Exception.Message)"
    return $false
  }
}

function Request-Shutdown {
  param([string]$Reason)
  $doc = @{
    reason = $Reason
    agent = $script:AgentNumber
    agentName = $script:AgentName
    runId = [string]$script:Cfg.runId
    at = (Get-Date).ToUniversalTime().ToString("o")
  }
  [void](Write-JsonFile -Path $script:ShutdownRequestPath -Object $doc)
  Write-Log "Shutdown requested for agent-$($script:AgentNumber): $Reason"
}

function Get-MessageList {
  param($Svc, [string]$SessionId, [int]$Limit = 8)
  try {
    $r = Invoke-OpenCodeApi -Svc $Svc -Path ("/api/session/" + $SessionId + "/message?order=desc&limit=$Limit") -TimeoutSec 8
    return @($r.data)
  } catch {
    return @()
  }
}

function Test-LimitErrorText {
  param([string]$Text)
  return ($Text -match "free-limit|FreeUsageLimit|Free usage limit|usage limit reached|QuotaExceeded")
}

function Mark-PreexistingEventsHandled {
  param($Svc, [string]$SessionId, $State)
  foreach ($m in @(Get-MessageList -Svc $Svc -SessionId $SessionId -Limit 8)) {
    if (-not $m) { continue }
    if ($m.type -eq "user") { break }
    $fp = $SessionId + "|" + [string]$m.id
    if ($m.error) {
      $errJson = $m.error | ConvertTo-Json -Compress -Depth 6
      if (Test-LimitErrorText -Text $errJson) {
        $State.handledErrors[$fp] = @{ status = "pre_runner"; session = $SessionId; message = [string]$m.id; at = (Get-Date).ToUniversalTime().ToString("o") }
      }
    }
    if ([string]$m.type -eq "idle" -and [string]$m.outcome -eq "succeeded" -and -not $m.error) {
      $State.handledCompletions[$fp] = @{ status = "pre_runner"; session = $SessionId; at = (Get-Date).ToUniversalTime().ToString("o") }
    }
  }
  Save-WatchdogState -State $State
}

function Initialize-AgentSession {
  param($Svc, $State)
  $desiredUnit = $script:AgentInitialTask[$script:AgentNumber]
  $wavePath = Join-Path $script:AgentDir "task-wave.txt"
  $appliedWave = ""
  if (Test-Path -LiteralPath $wavePath) {
    try { $appliedWave = (Get-Content -Raw -LiteralPath $wavePath -ErrorAction Stop).Trim() } catch {}
  }
  $waveSwitch = ($desiredUnit -and ($appliedWave -ne $script:UeWaveId))
  $forceFreshSession = $false
  $promptText = "complete"
  $task = $null
  if ($waveSwitch) {
    $task = New-TaskRecord -Unit $desiredUnit
    if (-not $task) { Write-Log "No UE wave task mapped for agent-$($script:AgentNumber) (unit=$desiredUnit)"; return $false }
    $followups = @()
    if ($script:AgentFollowupQueue.ContainsKey($script:AgentNumber)) { $followups = @($script:AgentFollowupQueue[$script:AgentNumber]) }
    Save-TaskQueue -Queue ([string[]]$followups)
    Save-CurrentTask -Task $task
    [void](Update-TaskMarkdown -Task $task)
    try { Remove-Item -LiteralPath $script:SessionPath -Force -ErrorAction SilentlyContinue } catch {}
    $forceFreshSession = $true
    $promptText = "New task assigned: unit $($task.unit) - $($task.title). Read TASK.md first, follow AGENTS.md and ue/README_UE_REWRITE.md, complete the task in $($script:WorkDir), and write the required report $($task.report)."
    Write-Log "UE wave $($script:UeWaveId): assigned $($task.unit) to agent-$($script:AgentNumber) ($($task.title), report=$($task.report)); cleared old queue and session binding; forcing fresh #max session; followup_queue=$($followups -join ',')."
  } else {
    $task = Get-CurrentTask
    if (-not $task) {
      $task = New-TaskRecord -Unit $desiredUnit
      if (-not $task) { Write-Log "No initial task mapped for agent-$($script:AgentNumber)"; return $false }
      Save-CurrentTask -Task $task
      [void](Update-TaskMarkdown -Task $task)
      Write-Log "Assigned initial task to agent-$($script:AgentNumber): $($task.unit) ($($task.title), report=$($task.report))"
    } else {
      [void](Update-TaskMarkdown -Task $task)
      Write-Log "Loaded existing task for agent-$($script:AgentNumber): $($task.unit) status=$($task.status) assignedAt=$($task.assignedAt)"
    }
  }

  $sid = ""
  $createdFresh = $false
  if (-not $forceFreshSession) {
    $sess = Read-JsonFile -Path $script:SessionPath
    if ($sess -and $sess.sessionId) {
      $candidate = [string]$sess.sessionId
      if (Test-SessionExists -Svc $Svc -SessionId $candidate) {
        $sid = $candidate
        Write-Log "Reusing restored OpenCode session $sid"
      } else {
        Write-Log "Restored session $candidate not found; creating a fresh session."
      }
    }
  }
  if (-not $sid) {
    try {
      $newSession = New-OpenCodeSession -Svc $Svc
      $sid = [string]$newSession.id
      $createdFresh = $true
      Write-Log "Created fresh OpenCode session $sid (model=opencode/deepseek-v4.1-flash-free#max, dir=$($script:WorkDir))"
      [void](Write-JsonFile -Path $script:SessionPath -Object @{ sessionId = $sid; createdAt = (Get-Date).ToUniversalTime().ToString("o"); runId = [string]$script:Cfg.runId; model = "opencode/deepseek-v4.1-flash-free#max" })
    } catch {
      Write-Log "Session create failed: $($_.Exception.Message)"
      return $false
    }
  }

  Mark-PreexistingEventsHandled -Svc $Svc -SessionId $sid -State $State

  # A fresh session has no conversation history, so it must receive the real task
  # prompt even when the wave marker already matches (restored checkpoints keep
  # .agent/session.json but the runner's OpenCode DB is empty).
  $sendTaskPrompt = ($waveSwitch -or $createdFresh)
  $outgoingPrompt = $promptText
  if ($createdFresh -and -not $waveSwitch) {
    $outgoingPrompt = "Task: unit $($task.unit) - $($task.title). Read TASK.md first, follow AGENTS.md and ue/README_UE_REWRITE.md, complete the task in $($script:WorkDir), and write the required report $($task.report)."
  }
  try {
    $null = Send-OpenCodePrompt -Svc $Svc -SessionId $sid -Text $outgoingPrompt
    if ($sendTaskPrompt) {
      Write-Log "Sent task prompt to fresh session $sid (agent-$($script:AgentNumber), unit=$($task.unit))"
    } else {
      Write-Log "Sent 'complete' to session $sid (agent-$($script:AgentNumber), unit=$($task.unit))"
    }
  } catch {
    Write-Log "Sending prompt to session $sid failed: $($_.Exception.Message)"
    return $false
  }
  $task.sessionId = $sid
  Save-CurrentTask -Task $task
  if ($waveSwitch) {
    try {
      [IO.File]::WriteAllText($wavePath, $script:UeWaveId, (New-Object System.Text.UTF8Encoding -ArgumentList $false))
    } catch {
      Write-Log "Could not write task-wave marker: $($_.Exception.Message)"
    }
  }
  $script:CurrentSessionId = $sid
  return $true
}

function Get-ActiveSessionIds {
  param($Svc)
  $ids = @()
  try {
    $r = Invoke-OpenCodeApi -Svc $Svc -Path "/api/session/active" -TimeoutSec 8
    if ($r -and $r.data) {
      foreach ($p in $r.data.PSObject.Properties) { $ids += [string]$p.Name }
    }
  } catch {}
  return $ids
}

function Get-ActiveLimitEvent {
  param($Svc, $Sessions, $State)
  foreach ($s in @($Sessions)) {
    if (-not $s -or -not $s.id) { continue }
    $sid = [string]$s.id
    foreach ($m in @(Get-MessageList -Svc $Svc -SessionId $sid -Limit 4)) {
      if (-not $m) { continue }
      if ($m.type -eq "user") { break }
      if (-not $m.error) { continue }
      if ($m.type -ne "idle" -and $m.type -ne "assistant") { continue }
      $errJson = $m.error | ConvertTo-Json -Compress -Depth 6
      if (Test-LimitErrorText -Text $errJson) {
        $fp = $sid + "|" + [string]$m.id
        if ($State.handledErrors.ContainsKey($fp)) {
          $st = [string]$State.handledErrors[$fp].status
          if ($st -in @("recovered", "superseded", "shutdown_requested", "pre_runner")) { break }
        }
        return @{ Session = $s; Message = $m; Fingerprint = $fp }
      }
    }
  }
  return $null
}

function Invoke-TokenLimitShutdown {
  param($Svc, $Event, $State)
  $sid = [string]$Event.Session.id
  $fp = [string]$Event.Fingerprint
  $entry = $null
  if ($State.handledErrors.ContainsKey($fp)) { $entry = $State.handledErrors[$fp] }
  if (-not $entry) {
    $task = Get-CurrentTask
    $entry = @{ status = "detected"; session = $sid; message = [string]$Event.Message.id; at = (Get-Date).ToUniversalTime().ToString("o") }
    if ($task) { $entry.unit = [string]$task.unit }
    $State.handledErrors[$fp] = $entry
    Save-WatchdogState -State $State
    Write-Log "Free-limit detected: session=$sid message=$fp unit=$($entry.unit)"
  }
  if ([string]$entry.status -eq "shutdown_requested") { return }
  if ([string]$entry.status -eq "recovered") { return }

  if ([string]$entry.status -eq "detected") {
    # Capture diagnostics into the workspace so they are uploaded with the checkpoint.
    try {
      $diagDir = Join-Path $script:AgentDir "diag"
      New-Item -ItemType Directory -Force -Path $diagDir | Out-Null
      $Event.Message | ConvertTo-Json -Depth 14 | Out-File -LiteralPath (Join-Path $diagDir "limit-message.json") -Encoding utf8
      $sessMsgs = @(Get-MessageList -Svc $Svc -SessionId $sid -Limit 6)
      ($sessMsgs | ConvertTo-Json -Depth 14) | Out-File -LiteralPath (Join-Path $diagDir "session-messages.json") -Encoding utf8
      if (Test-Path -LiteralPath $script:LogPath) { Copy-Item -LiteralPath $script:LogPath -Destination (Join-Path $diagDir "quota-recovery.log") -Force }
      $rdpCfg = "C:\Users\RDP\.config\opencode\opencode.json"
      if (Test-Path -LiteralPath $rdpCfg) { Copy-Item -LiteralPath $rdpCfg -Destination (Join-Path $diagDir "rdp-opencode.json") -Force }
      $rdpCli = "C:\Users\RDP\.config\opencode\cli.json"
      if (Test-Path -LiteralPath $rdpCli) { Copy-Item -LiteralPath $rdpCli -Destination (Join-Path $diagDir "rdp-cli.json") -Force }
      $rdpLogs = "C:\Users\RDP\.local\share\opencode\log"
      if (Test-Path -LiteralPath $rdpLogs) { Copy-Item -Path (Join-Path $rdpLogs "*.log") -Destination (Join-Path $diagDir "rdp-opencode.log") -Force -ErrorAction SilentlyContinue }
      $svcLog = "C:\ProgramData\opencode\service-start.log"
      if (Test-Path -LiteralPath $svcLog) { Copy-Item -LiteralPath $svcLog -Destination (Join-Path $diagDir "service-start.log") -Force }
      $svcInfo = Get-ChildItem -Path "C:\Users\RDP\.local\state\opencode\service.json" -ErrorAction SilentlyContinue | ForEach-Object { Get-Content -Raw -LiteralPath $_.FullName }
      ($svcInfo | Out-String) | Out-File -LiteralPath (Join-Path $diagDir "service.json.txt") -Encoding utf8
      $dbInfo = @()
      foreach ($p in @("C:\Users\RDP\.local\share\opencode\opencode.db", "C:\Users\RDP\.local\share\opencode\opencode.db-wal")) { if (Test-Path -LiteralPath $p) { $fi = Get-Item -LiteralPath $p; $dbInfo += "$($fi.FullName) size=$($fi.Length)" } else { $dbInfo += "$p MISSING" } }
      ($dbInfo | Out-String) | Out-File -LiteralPath (Join-Path $diagDir "db-info.txt") -Encoding utf8
    } catch {
      Write-Log "Diag capture error: $($_.Exception.Message)"
    }
    # Rule: never delete a session without first sending "complete".
    try {
      $null = Send-OpenCodePrompt -Svc $Svc -SessionId $sid -Text "complete"
      Write-Log "Sent 'complete' to limited session $sid before checkpoint/shutdown"
    } catch {
      Write-Log "Sending 'complete' to limited session $sid failed: $($_.Exception.Message)"
    }
    $check = Test-SessionReply -Svc $Svc -SessionId $sid -TimeoutSeconds $script:ProbeWaitSeconds
    if ($check.Status -eq "ok" -or $check.Status -eq "pending") {
      $entry.status = "recovered"
      $entry.recoveredAt = (Get-Date).ToUniversalTime().ToString("o")
      $State.handledErrors[$fp] = $entry
      Save-WatchdogState -State $State
      Write-Log "Free-limit recovered for session $sid after 'complete' (status=$($check.Status)); no shutdown."
      return
    }
    $entry.status = "checkpointing"
    $entry.limitStatus = [string]$check.Status
    $State.handledErrors[$fp] = $entry
    Save-WatchdogState -State $State
    Write-Log "Session $sid still limited (status=$($check.Status)); saving final checkpoint before replacement."
  }

  # Replacement storm guard: on 2026-12-26 the free gateway rejected fresh runners
  # immediately, and each replacement spawned another replacement. Allow at most
  # 2 automatic replacements per agent per 30 minutes; after that just stop and
  # let the phone-side dispatcher decide when to retry. The counter is written
  # BEFORE the checkpoint so the next runner restores it.
  $nowUtc = (Get-Date).ToUniversalTime()
  $cutoff = $nowUtc.AddMinutes(-30)
  $recent = @()
  foreach ($t in @($State["replacementTimes"])) {
    if (-not $t) { continue }
    try {
      $dt = [datetime]::Parse([string]$t).ToUniversalTime()
      if ($dt -gt $cutoff) { $recent += $dt.ToString("o") }
    } catch {}
  }
  $allowReplace = ($recent.Count -lt 2)
  if ($allowReplace) { $recent += $nowUtc.ToString("o") }
  $State["replacementTimes"] = $recent
  Save-WatchdogState -State $State

  $saved = Invoke-CheckpointSave -Reason "token_limit" -Retries 3
  if (-not $saved) {
    Write-Log "Final checkpoint failed after retries; dispatching replacement anyway so the limited runner is not left stranded."
  }

  if ($allowReplace) {
    [void](Request-ReplacementRun)
  } else {
    Write-Log "Replacement storm guard: $($recent.Count) automatic replacements for agent-$($script:AgentNumber) in last 30m; NOT dispatching another."
  }
  $entry.status = "shutdown_requested"
  $entry.shutdownAt = (Get-Date).ToUniversalTime().ToString("o")
  $State.handledErrors[$fp] = $entry
  $State.shutdownRequested = $true
  Save-WatchdogState -State $State
  Request-Shutdown -Reason "token_limit"
  $script:StopWatchdog = $true
}

function Get-CompletedIdleEvent {
  param($Svc, $State, [string[]]$ActiveIds = @(), [string]$OnlySessionId = "")
  $sessions = @(Get-OpenCodeSessions -Svc $Svc -Limit 12)
  foreach ($s in $sessions) {
    if (-not $s -or -not $s.id) { continue }
    $sid = [string]$s.id
    if ($OnlySessionId -and ($sid -ne $OnlySessionId)) { continue }
    if ($ActiveIds -contains $sid) { continue }
    $msgs = @(Get-MessageList -Svc $Svc -SessionId $sid -Limit 8)
    if ($msgs.Count -eq 0) { continue }
    $m = $msgs[0]
    if (-not $m) { continue }
    if ([string]$m.type -ne "idle") { continue }
    if ([string]$m.outcome -ne "succeeded") { continue }
    if ($m.error) { continue }
    $fp = $sid + "|" + [string]$m.id
    if ($State.handledCompletions.ContainsKey($fp)) { continue }
    return @{ Session = $s; IdleMessage = $m; Fingerprint = $fp }
  }
  return $null
}

function Try-AssignNextQueuedTask {
  param($Svc, $State)
  $task = Get-CurrentTask
  if (-not $task) { return }
  if ([string]$task.status -ne "completed" -and [string]$task.status -ne "waiting") { return }
  $queue = @(Get-TaskQueue)
  if ($queue.Count -eq 0) { return }
  $nextUnit = ""
  $remaining = @()
  foreach ($unit in $queue) {
    if (-not $nextUnit -and ($unit -ne [string]$task.unit)) {
      $spec = Get-TaskSpec -Unit $unit
      if (-not $spec) { continue }
      if (Test-Path -LiteralPath (Join-Path $script:WorkDir ([string]$spec.report))) {
        Write-Log "Skipping queued ${unit}: report $($spec.report) already exists in workspace"
        continue
      }
      $nextUnit = $unit
    } else {
      $remaining += $unit
    }
  }
  if (-not $nextUnit) {
    Save-TaskQueue -Queue ([string[]]$remaining)
    return
  }
  $newTask = New-TaskRecord -Unit $nextUnit
  if (-not $newTask) { return }
  $sid = [string]$script:CurrentSessionId
  if ($task.sessionId) { $sid = [string]$task.sessionId }
  if (-not $sid) { Write-Log "Cannot assign next task: no session id"; return }
  if (-not (Update-TaskMarkdown -Task $newTask)) { return }
  $prompt = "u agent $($script:AgentNumber) - new task assigned: Unit $($newTask.unit) - $($newTask.title). Read TASK.md and begin; write the required report $($newTask.report)."
  try {
    $null = Send-OpenCodePrompt -Svc $Svc -SessionId $sid -Text $prompt
  } catch {
    Write-Log "Sending next-task prompt to session $sid failed: $($_.Exception.Message)"
    [void](Update-TaskMarkdown -Task $task)
    return
  }
  $newTask.sessionId = $sid
  Save-CurrentTask -Task $newTask
  Save-TaskQueue -Queue ([string[]]$remaining)
  Write-Log "Assigned next task to session $sid`: unit=$($newTask.unit) report=$($newTask.report) queue_remaining=$($remaining.Count)"
}

function Invoke-TaskCompletionCheck {
  param($Svc, $State)
  $task = Get-CurrentTask
  if (-not $task) { return }
  if ([string]$task.status -ne "assigned") {
    return
  }
  $active = @(Get-ActiveSessionIds -Svc $Svc)
  $only = [string]$script:CurrentSessionId
  $evt = Get-CompletedIdleEvent -Svc $Svc -State $State -ActiveIds $active -OnlySessionId $only
  if (-not $evt) { return }
  $sid = [string]$evt.Session.id
  $fp = [string]$evt.Fingerprint
  if (-not (Test-TaskReportExists -Task $task)) {
    if (-not $script:MissingReportLogged.ContainsKey($fp)) {
      $script:MissingReportLogged[$fp] = $true
      Write-Log "Session $sid finished its turn (idle=$($evt.IdleMessage.id)) but report $($task.report) for unit $($task.unit) is missing/older than assignedAt; waiting."
    }
    return
  }
  Write-Log "Task complete: session=$sid unit=$($task.unit) report=$($task.report)"
  $State.handledCompletions[$fp] = @{ status = "completed"; session = $sid; unit = [string]$task.unit; report = [string]$task.report; at = (Get-Date).ToUniversalTime().ToString("o") }
  $task.status = "completed"
  $task.completedAt = (Get-Date).ToUniversalTime().ToString("o")
  Save-CurrentTask -Task $task
  Save-WatchdogState -State $State
  [void](Invoke-CheckpointSave -Reason "task_complete:$($task.unit)" -Retries 2)
  Try-AssignNextQueuedTask -Svc $Svc -State $State
}

if ($FunctionsOnly) { return }

# ---------------------------------------------------------------- main loop
$script:Cfg = Get-WatchdogConfig
$script:AgentNumber = [int]$script:Cfg.agent
$script:AgentName = "agent-$($script:AgentNumber)"
if ($script:Cfg.workDir) {
  $script:WorkDir = [string]$script:Cfg.workDir
  $script:AgentDir = Join-Path $script:WorkDir ".agent"
  $script:StatePath = Join-Path $script:AgentDir "watchdog-state.json"
  $script:CurrentTaskPath = Join-Path $script:AgentDir "current-task.json"
  $script:QueuePath = Join-Path $script:AgentDir "queue.json"
  $script:SessionPath = Join-Path $script:AgentDir "session.json"
}
$script:CurrentSessionId = ""
$script:MissingReportLogged = @{}
$script:StopWatchdog = $false
$script:Initialized = $false

if (-not (Test-Path -LiteralPath $script:AgentDir)) {
  New-Item -ItemType Directory -Force -Path $script:AgentDir | Out-Null
  try { & icacls.exe $script:AgentDir /grant "*S-1-5-11:(OI)(CI)M" /T /Q | Out-Null } catch {}
}

if (Test-Path -LiteralPath $script:ShutdownRequestPath) {
  try {
    Remove-Item -LiteralPath $script:ShutdownRequestPath -Force -ErrorAction Stop
    Write-Log "Removed stale shutdown-request.json at watchdog startup."
  } catch {
    Write-Log "Could not remove stale shutdown-request.json: $($_.Exception.Message)"
  }
}
$state = Load-WatchdogState
$pubIp = ""
try { $pubIp = [string](Invoke-RestMethod -Uri "https://api.ipify.org?format=json" -TimeoutSec 8).ip } catch {}
Write-Log "Runner public IP: $pubIp"
Write-Log "Agent watchdog started (pid=$PID, version=$($script:WatchdogVersion), $($script:AgentName), model=opencode/deepseek-v4.1-flash-free#max, run=$($script:Cfg.runId), workDir=$($script:WorkDir))."

function Start-OpenCodeServiceTask {
  try {
    $task = Get-ScheduledTask -TaskName "OpenCodeServiceStart" -ErrorAction SilentlyContinue
    if (-not $task) { return $false }
    Start-ScheduledTask -TaskName "OpenCodeServiceStart" -ErrorAction Stop
    Write-Log "Triggered scheduled task OpenCodeServiceStart (user=$($task.Principal.UserId))."
    return $true
  } catch {
    Write-Log "Could not trigger OpenCodeServiceStart: $($_.Exception.Message)"
    return $false
  }
}

$lastCheckpoint = Get-Date
$serviceMissingSince = $null
$lastServiceStartTry = [DateTime]::MinValue

while (-not $script:StopWatchdog) {
  try {
    if (Test-Path -LiteralPath $script:ShutdownRequestPath) {
      Start-Sleep -Seconds 5
      continue
    }
    $svc = Get-OpenCodeService
    if (-not $svc) {
      $now = Get-Date
      if (-not $serviceMissingSince) {
        $serviceMissingSince = $now
        Write-Log "OpenCode service not found yet; waiting..."
      } elseif (($now - $serviceMissingSince).TotalSeconds -ge 240) {
        Write-Log "OpenCode service missing for 240s; requesting shutdown for replacement."
        Request-Shutdown -Reason "service_missing"
        $script:StopWatchdog = $true
        break
      }
      if (($now - $lastServiceStartTry).TotalSeconds -ge 25) {
        $lastServiceStartTry = $now
        [void](Start-OpenCodeServiceTask)
      }
      Start-Sleep -Seconds $script:PollSeconds
      continue
    }
    $serviceMissingSince = $null

    $sessions = @(Get-OpenCodeSessions -Svc $svc -Limit 12)
    Approve-PendingPermissions -Svc $svc -Sessions $sessions

    if (-not $script:Initialized) {
      $script:Initialized = Initialize-AgentSession -Svc $svc -State $state
      if (-not $script:Initialized) {
        Start-Sleep -Seconds $script:PollSeconds
        continue
      }
      $lastCheckpoint = Get-Date
    }

    $activeIds = @(Get-ActiveSessionIds -Svc $svc)
    if ($activeIds.Count -eq 0) {
      $limitEvent = Get-ActiveLimitEvent -Svc $svc -Sessions $sessions -State $state
      if ($limitEvent) {
        Invoke-TokenLimitShutdown -Svc $svc -Event $limitEvent -State $state
        if ($script:StopWatchdog) { break }
      }
    }

    Invoke-TaskCompletionCheck -Svc $svc -State $state
    Try-AssignNextQueuedTask -Svc $svc -State $state

    if (((Get-Date) - $lastCheckpoint).TotalSeconds -ge $script:CheckpointIntervalSeconds) {
      [void](Invoke-CheckpointSave -Reason "periodic" -Retries 1)
      $lastCheckpoint = Get-Date
    }

    foreach ($dictName in @("handledErrors", "handledCompletions")) {
      $dict = $state[$dictName]
      if ($dict -and $dict.Count -gt 60) {
        $keep = @{}
        foreach ($k in @($dict.Keys | Select-Object -Last 40)) { $keep[$k] = $dict[$k] }
        $state[$dictName] = $keep
        Save-WatchdogState -State $state
      }
    }
  } catch {
    Write-Log "Watchdog loop error: $($_.Exception.Message)"
  }
  Start-Sleep -Seconds $script:PollSeconds
}
