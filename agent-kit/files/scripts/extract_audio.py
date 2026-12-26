#!/usr/bin/env python3
"""Extract / decode the original Drunken Goddess BGM, SE and voice assets for the iPhone port.

WHY THIS SCRIPT EXISTS
----------------------
The recovered UE C++ reference plays audio from the cooked game content:

    /Game/Bacchus/Audio/BGM/<name>
    /Game/Bacchus/Audio/SE/<name>
    /Game/Bacchus/Audio/Voice/<name>
    /Game/Bacchus/Audio/ME/<name>

(DGUI.cpp:337,346; DGScript.cpp:279,284-288,318; DGAssets.cpp:116-124).  The UE assets are Bink
Audio (`.binka`) or 16-bit PCM `.wav`.  The iOS port bundles them as flat files:

    Resources/audio/<Category>_<name>.<ext>          (extension .wav preferred)

The cue list below is derived from the shipped data (Resources/data/Scripts.json, level JSONs,
Resources/wb/*.json) plus the asset names hard-coded in the recovered C++ (DGScreen.cpp,
DGMatch.cpp, DGMatchUI.cpp, DGMenus.cpp, DGSearch.cpp, DGScript.cpp, DGStage.cpp).

THE ORIGINAL BINARIES ARE NOT IN THIS WORKSPACE: every cue without a source file is reported as
PENDING ASSET.  This script never synthesises audio and never writes placeholder files.

USAGE
-----
  # show every cue the engine can ask for (no files needed)
  python scripts/extract_audio.py --list

  # report which cues can be found in a directory of already-extracted original assets
  python scripts/extract_audio.py --source /path/to/exported/Bacchus/Audio --dry-run

  # unpack a UE .pak with `repak`, decode with vgmstream-cli / bink2wav / ffmpeg, write WAVs
  python scripts/extract_audio.py --pak /path/to/DrunkenGoddess.pak --out Resources/audio

  # IoStore container (requires the external `retoc` tool on PATH)
  python scripts/extract_audio.py --utoc /path/to/pakchunk0-Windows.utoc \
      --ucas /path/to/pakchunk0-Windows.ucas --ue-version UE5_3 --out Resources/audio

EXTERNAL TOOLS (not bundled; install on the build host)
  - repak            https://github.com/trumank/repak          (unpack .pak)
  - retoc            https://github.com/trumank/retoc          (IoStore .utoc/.ucas -> legacy files)
  - vgmstream-cli    https://github.com/vgmstream/vgmstream    (decodes Bink Audio .binka)
    or bink2wav / bink2wav64 (RAD Bink tools)
  - ffmpeg           https://ffmpeg.org                        (transcode to 16-bit PCM WAV)

If a needed tool is missing the script stops with an explicit message and lists the exact input
and output files; it will not fabricate audio.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import wave

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DATA_DIR = os.path.join(REPO_ROOT, "Resources", "data")
WB_DIR = os.path.join(REPO_ROOT, "Resources", "wb")
DEFAULT_OUT = os.path.join(REPO_ROOT, "Resources", "audio")

# ---------------------------------------------------------------------------------------------
# Cues referenced only by recovered C++ / port defaults (not present as PlaySE strings in data).
# name -> (category folder, origin)
# ---------------------------------------------------------------------------------------------
CPP_SE_CUES = {
    # DGScreen.cpp:62,225,324 / DGMatchUI.cpp:206,265,309 / DGMenus.cpp:170,257,259,496
    "ClickButton": "DGScreen.cpp:62 default UDGButton::Press",
    "FocusButton": "DGScreen.cpp:225,324 default UDScreen::Focus",
    "ClickButton_Important": "DGMenus.cpp:170 challenge choice button",
    "ClickHand": "DGMatchUI.cpp:206,265 hand buttons SoundClick",
    "FocusHand": "DGMatchUI.cpp:206,265,309 hand buttons SoundFocus",
    "ClickRightHand2": "DGMatchUI.cpp (hand) / MatchUI port cue sites",
    "ClickLeftHand2": "DGMatchUI.cpp (hand) / MatchFlowUI port cue sites",
    # DGMatch.cpp / DGMatchUI.cpp literal SEs
    "SwitchPhase": "DGMatch.cpp:125 match start / DGSearch.cpp:172 phase change",
    "RackDown": "DGMatch.cpp bottles",
    "BottleChange": "DGMatch.cpp:206 bottles",
    "SpecialBottleApper": "DGMatch.cpp:206 bottles",
    "Error": "DGMatch.cpp:216 / DGMenus.cpp / DGSearch.cpp",
    "LoseCoins": "DGMatch.cpp:222 etc.",
    "GainCoins": "DGMatch.cpp:225 etc.",
    "PutGlass": "DGMatch.cpp:228 / script PlaySE",
    "SelectGlass": "DGMatch.cpp:414 Femme glass / DGMatchUI.cpp",
    "Drinking": "DGMatch.cpp:428 / script PlaySE",
    "CheersReaction": "DGMatch.cpp:438",
    "JudgeBottleSlotin": "DGMatch.cpp:440,443",
    "Playerlimit": "DGMatch.cpp:443",
    "Framein": "DGMatch.cpp:457",
    "TrickCardServe": "DGMatch.cpp:461",
    "TakeTrickCard": "DGMatch.cpp:469",
    "CancelSelected": "DGMatch.cpp:286 / DGMenus.cpp / DGSearch.cpp",
    "TrickCardError": "DGMatchUI.cpp / DGMatch cards",
    "TrickCard_Lost": "DGMatchUI.cpp discard / WB_MainGame_BeforeStart_V2",
    "Cointoss_Decided": "DGMatch.cpp:307",
    "Trick_Check_Ignite": "DGMatch.cpp:292 OpenGlass",
    "Trick_DemonBlessing_Effect": "DGMatch.cpp:296",
    "Trick_MadnessBell_Fail": "DGMatch.cpp bell fail",
    "Trick_Breakthrough_Shatter": "DGMatch.cpp card break",
    "Trick_Hammer": "DGMatch.cpp card break",
    "Trick_HeavenHell_Water": "DGMatch.cpp:309 OpenGlass",
    "Trick_HeavenHell_Spirytus": "DGMatch.cpp:309 OpenGlass",
    "DrinkingReaction": "DGScript.cpp:641 / DA_NegaPulse.json BeatSound",
    "ExpGauge_Loop": "DGMatch.cpp:519 growth gauge loop (named loop)",
    "ExpGauge_Stop": "DGMatch.cpp growth gauge stop",
    "LevelUp": "DGMatch.cpp growth",
    "LevelCountUp": "DGMatch.cpp growth",
    "StatUp": "DGMatch.cpp growth",
    "RoundCountUp": "DGMatchUI.cpp / DGScript alias MainGame_Board_Count_Up",
    "RoundStart": "DGMatchUI.cpp",
    "ChallengeBonus": "DGMatchUI.cpp",
    "GainTP": "DGMatchUI.cpp",
    "RewardKey": "DGScript.cpp",
    "Bodyfall": "DGMatchUI.cpp:498 board tilt",
    "RotateBoard": "DGMatchUI.cpp",
    "TextNext": "DGScript.cpp:340 dialogue advance",
    "OpenInfoPanel": "DGMatch.cpp / DGMatchUI.cpp / DGMenus.cpp / DGSearch.cpp",
    "OpenMenu": "DGMenus.cpp:505 game menu open",
    "Opendialog": "DGMenus.cpp:460 difficulty / WB open-sound screens",
    "MoveSlider": "DGMenus.cpp:249,259,267 volume/option rows",
    "SwitchTab": "DGMenus.cpp settings tabs (WB_Setting_TabButton PressedSlateSound)",
    "Memo_Open": "DGMenus.cpp / WB_TipsList OpenEntrySound",
    "DoorBell": "DGMenus.cpp:173,196 title new game",
    "Footstep_Bar_L": "DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Bar_L)",
    "Footstep_Bar_R": "DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Bar_R)",
    "Footstep_Toilet_L": "DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Toilet_L)",
    "Footstep_Toilet_R": "DGSearch.cpp:81 dynamic SE (original path SE/Footstep/Footstep_Toilet_R)",
    "Footstep": "DGSearch.cpp dynamic footstep SE prefix",
    "CheckButton": "DGSearch.cpp",
    "Soul_Interact": "DGSearch.cpp",
    "TextType_SOUL": "DGSearch.cpp:462 (named SoulType)",
    "SoulAura_Loop": "DGSearch.cpp:468 named loop SoulLoop",
    "PlayerVomit_Toilet": "DGSearch.cpp:497",
    "ExtinguishLife": "DGSearch.cpp:498",
    "SearchFocus": "DGSearch.cpp / DGStage.cpp:122 FocusGlass variant",
    "FocusGlass": "DGStage.cpp:122",
    "me001": "DGMenus.cpp / CS_Title_Continue script asset (SE or ME folder)",
    "me007": "CS_Title_Exit script asset (SE or ME folder)",
    "me002": "Scripts.json PlaySE (SE or ME folder)",
    "me004": "Scripts.json PlaySE (SE or ME folder)",
    "me006": "DGScript.cpp:938 / Scripts.json PlaySE (SE or ME folder)",
    "me008": "Scripts.json PlaySE (SE or ME folder)",
}

# cues that live in /Game/Bacchus/Audio/ME (Music/Effects?) rather than SE; the engine resolves
# generic PlaySE names in Sound() order SE -> Voice -> ME -> BGM, so the folder only selects the
# extracted file prefix.  Extraction decides from the real asset path; these are the expected ids.
ME_EXPECTED = {"me001", "me002", "me004", "me006", "me007", "me008"}

# BGM cues named in C++ (DGMatch.cpp, DGMenus.cpp) beyond the JSON tables.
CPP_BGM_CUES = {
    "bgm010": "DGMenus.cpp:155 title BGM / CS_EVENT_000_00",
    "bgm070": "DGMatch.cpp:69/124 SearchMusic fallback / L1 SearchBGM / CS_EVENT_000_00",
    "bgm160": "DGMatch.cpp:69 SearchMusic loss (LoseSearchBGM)",
    "bgm150_2": "CS_EVENT_000_01 bar scene event tune",
}


def normalize_cue(name: str) -> str:
    n = name.replace("-", "_")
    if n.startswith("SC_"):
        n = n[3:]
    if n == "MainGame_Board_Count_Up":
        n = "RoundCountUp"
    return n


def file_cue(name: str) -> str:
    """Cue id suffix used in Resources/audio/<Category>_<name>.wav (no slashes)."""
    n = name.replace("/", "_")
    if n.startswith("Footstep_Footstep_"):
        n = n[len("Footstep_"):]
    return n


# ---------------------------------------------------------------------------------------------
# Manifest extraction from shipped data
# ---------------------------------------------------------------------------------------------

def _load_json(path: str):
    with open(path, "r", encoding="utf-8") as f:
        return json.load(f)


def _walk_commands(obj, out):
    if isinstance(obj, dict):
        for v in obj.values():
            _walk_commands(v, out)
    elif isinstance(obj, list):
        if len(obj) >= 2 and obj[0] == "do" and isinstance(obj[1], str):
            args = obj[2] if len(obj) > 2 and isinstance(obj[2], list) else []
            out.append((obj[1], args))
        for v in obj:
            _walk_commands(v, out)


def collect_manifest():
    """Return ordered dict cue_id -> {category, name, path, sources:set, kind}."""
    cues = {}

    def add(cat, name, original_path, source, kind="unknown"):
        if not name:
            return
        fname = file_cue(name)
        cid = f"{cat}_{fname}"
        e = cues.get(cid)
        if e is None:
            e = {"id": cid, "category": cat, "name": fname, "path": original_path,
                 "sources": set(), "kind": kind}
            cues[cid] = e
        elif e["path"] is None and original_path:
            e["path"] = original_path
        if source:
            e["sources"].add(source)

    # Scripts.json: PlaySE / PlayBGM / StopBGM etc.
    scripts_path = os.path.join(DATA_DIR, "Scripts.json")
    if os.path.exists(scripts_path):
        scripts = _load_json(scripts_path)
        for table, arr in scripts.items():
            cmds = []
            _walk_commands(arr, cmds)
            for c, args in cmds:
                if c == "PlaySE":
                    for a in args:
                        if isinstance(a, dict) and isinstance(a.get("asset"), str):
                            nm = normalize_cue(a["asset"])
                            cat = "ME" if nm in ME_EXPECTED else "SE"
                            add(cat, nm, f"/Game/Bacchus/Audio/{'ME' if nm in ME_EXPECTED else 'SE'}/{a['asset']}",
                                f"Scripts.json:{table}:PlaySE", "one-shot/loop")
                        elif isinstance(a, str):
                            nm = normalize_cue(a)
                            add("SE", nm, f"/Game/Bacchus/Audio/SE/{a}", f"Scripts.json:{table}:PlaySE")
                elif c == "PlayBGM":
                    for a in args:
                        if isinstance(a, dict) and isinstance(a.get("asset"), str):
                            raw = a["asset"]
                            once = raw.endswith("_Once")
                            base = raw[:-5] if once else raw
                            nm = normalize_cue(base)
                            add("BGM", nm, f"/Game/Bacchus/Audio/BGM/{nm}", f"Scripts.json:{table}:PlayBGM",
                                "one-shot (event)" if once else "loop (event)")

    # Level JSONs: SearchBGM + BattleBGMByAlcohol.
    for p in sorted(_glob(os.path.join(DATA_DIR, "Game", "Gameplay", "MainGame", "Level"), "DA_GameLevel_*.json")):
        lvl = os.path.basename(p)
        d = _load_json(p)
        if isinstance(d.get("SearchBGM"), str):
            nm = normalize_cue(d["SearchBGM"])
            add("BGM", nm, f"/Game/Bacchus/Audio/BGM/{nm}", f"{lvl}:SearchBGM", "loop (base, search)")
        for band in d.get("BattleBGMByAlcohol", []) or []:
            if isinstance(band, dict) and isinstance(band.get("Sound"), str):
                nm = normalize_cue(band["Sound"])
                add("BGM", nm, f"/Game/Bacchus/Audio/BGM/{nm}",
                    f"{lvl}:BattleBGMByAlcohol(minAlcohol={band.get('MinAlcohol')})", "loop (base, battle)")

    # All data JSON: remaining scalar sound fields (e.g. DA_NegaPulse BeatSound).
    if os.path.isdir(DATA_DIR):
        for dirpath, _dirs, files in os.walk(DATA_DIR):
            for fn in files:
                if not fn.endswith(".json") or fn == "Scripts.json":
                    continue
                p = os.path.join(dirpath, fn)
                try:
                    d = _load_json(p)
                except Exception:
                    continue
                rel = os.path.relpath(p, DATA_DIR).replace("\\", "/")
                found = []

                def walk(o, key=""):
                    if isinstance(o, dict):
                        for k, v in o.items():
                            if isinstance(v, str) and re.search(r"Sound$|BGM$|Voice$", k) and not re.search(r"By", k):
                                if re.match(r"^[A-Za-z0-9_\-]+$", v):
                                    found.append((k, v))
                            walk(v, k)
                    elif isinstance(o, list):
                        for v in o:
                            walk(v, key)

                walk(d)
                for k, v in found:
                    nm = normalize_cue(v)
                    add("SE", nm, f"/Game/Bacchus/Audio/SE/{v} (lookup order SE/Voice/ME/BGM)", f"{rel}:{k}")

    # WB JSON: screen sound properties + button SlateSounds + ResourceObject paths in styles.
    if os.path.isdir(WB_DIR):
        for fn in sorted(os.listdir(WB_DIR)):
            if not fn.endswith(".json"):
                continue
            try:
                d = _load_json(os.path.join(WB_DIR, fn))
            except Exception:
                continue
            found = []

            def wb(o, key=""):
                if isinstance(o, dict):
                    for k, v in o.items():
                        if k in ("OpenSound", "ReturnSound", "DiscardBurnSound", "ValueChangedSound",
                                 "LockedSound", "OpenEntrySound") and isinstance(v, str):
                            found.append((k, v))
                        elif k.endswith("SlateSound"):
                            if isinstance(v, dict) and isinstance(v.get("ResourceObject"), str):
                                found.append((k, v["ResourceObject"]))
                            elif isinstance(v, str) and v:
                                found.append((k, v))
                        wb(v, k)
                elif isinstance(o, list):
                    for v in o:
                        wb(v, key)

            wb(d.get("tree"))
            wb(d.get("defaults"))
            for k, v in found:
                if "/Audio/" not in v and not v.startswith("/Game/"):
                    # bare names such as ClickButton
                    nm = normalize_cue(v)
                    parts = nm.split("/")
                    cat = "SE"
                    add(cat, parts[-1], f"/Game/Bacchus/Audio/SE/{parts[-1]}", f"wb/{fn}:{k}")
                    continue
                m = re.search(r"/Audio/([A-Za-z]+)/(.+)", v)
                if not m:
                    continue
                folder = m.group(1)
                nm = normalize_cue(m.group(2))
                if folder == "Voice":
                    add("Voice", nm, v, f"wb/{fn}:{k}")
                elif folder == "BGM":
                    add("BGM", nm, v, f"wb/{fn}:{k}", "loop (base)")
                elif folder == "ME":
                    add("ME", nm, v, f"wb/{fn}:{k}")
                else:
                    add("SE", nm, v, f"wb/{fn}:{k}")

    # C++ named cues.
    for nm, origin in CPP_SE_CUES.items():
        cat = "ME" if nm in ME_EXPECTED else "SE"
        add(cat, nm, f"/Game/Bacchus/Audio/{cat}/{nm}", f"C++: {origin}")
    for nm, origin in CPP_BGM_CUES.items():
        add("BGM", normalize_cue(nm), f"/Game/Bacchus/Audio/BGM/{nm}", f"C++: {origin}", "loop (base)")

    # Voices: Dialogue/DialogueNoVoice/VoiceSyncDialogue keys in Scripts.json.  In the original
    # the text key is the voice asset name unless an explicit Voice override is given
    # (DGScript.cpp:867-871).  Every non-empty key is a possible /Voice/<key> asset; the port only
    # plays the ones whose dialogue lines it actually shows (see G01_AUDIO_FIDELITY.md).
    if os.path.exists(scripts_path):
        scripts = _load_json(scripts_path)
        for table, arr in scripts.items():
            cmds = []
            _walk_commands(arr, cmds)
            for c, args in cmds:
                if c in ("Dialogue", "DialogueNoVoice", "VoiceSyncDialogue"):
                    a0 = args[0] if args else None
                    key = None
                    if isinstance(a0, dict):
                        st = a0.get("st")
                        if isinstance(st, list) and len(st) >= 2 and isinstance(st[1], str):
                            key = st[1]
                    elif isinstance(a0, str) and a0:
                        key = a0
                    # explicit Voice override is args[1] when it is a string in some tables
                    if len(args) > 1 and isinstance(args[1], str) and args[1]:
                        key = args[1]
                    if key and c != "DialogueNoVoice":
                        add("Voice", key, f"/Game/Bacchus/Audio/Voice/{key}", f"Scripts.json:{table}:{c}",
                            "voice line")
    return cues


def _glob(directory: str, pattern: str):
    import glob
    return glob.glob(os.path.join(directory, pattern))


def cue_table(cues):
    out = []
    for cid in sorted(cues.keys(), key=lambda x: (cues[x]["category"], x)):
        e = cues[cid]
        item = dict(e)
        item["sources"] = sorted(e["sources"])
        out.append(item)
    return out


# ---------------------------------------------------------------------------------------------
# Source indexing + decoding
# ---------------------------------------------------------------------------------------------

AUDIO_EXTS = (".binka", ".wav", ".ogg", ".flac", ".mp3", ".m4a", ".aac")
# equiv channel/asset path fragment to disambiguate duplicate asset names in different folders
CAT_FOLDER = {"BGM": "BGM", "SE": "SE", "Voice": "Voice", "ME": "ME"}


def index_sources(root: str):
    """Map (category, name) -> source file path for exported/legacy original audio files."""
    idx = {}
    root = os.path.abspath(root)
    for dirpath, _dirs, files in os.walk(root):
        for fn in files:
            stem, ext = os.path.splitext(fn)
            if ext.lower() not in AUDIO_EXTS:
                continue
            rel = os.path.relpath(os.path.join(dirpath, fn), root).replace("\\", "/")
            parts = rel.split("/")
            folder = None
            for p in reversed(parts[:-1]):
                if p in CAT_FOLDER:
                    folder = p
                    break
            base = stem
            # UE cooked exports sometimes carry suffixes such as .uasset / _1; keep simple stems
            idx.setdefault((folder, base), os.path.join(dirpath, fn))
            if folder is None:
                idx.setdefault((None, base), os.path.join(dirpath, fn))
    return idx


def lookup_source(idx, cue):
    cat, name = cue["category"], cue["name"]
    # footstep cues were stored in the SE/Footstep subfolder under their original name
    candidates = [(CAT_FOLDER.get(cat, cat), name), (None, name)]
    if cat == "SE":
        candidates.insert(1, ("ME", name))
    for key in candidates:
        if key in idx:
            return idx[key]
    # Prefix check for nested names (Footstep/Footstep_Bar_L).
    for (folder, base), path in idx.items():
        if folder in (None, CAT_FOLDER.get(cat, cat)) and (base == name or path.replace("\\", "/").endswith("/" + name + os.path.splitext(path)[1])):
            return path
    return None


def which(*names):
    for n in names:
        p = shutil.which(n)
        if p:
            return p
    return None


def run(cmd, **kw):
    print("  $", " ".join(cmd))
    subprocess.run(cmd, check=True, **kw)


def ensure_16bit_wav(wav_path: str, dst: str) -> None:
    """Copy/convert a WAV to 16-bit PCM (DGAssets.cpp:121-124: only 16-bit PCM WAV is accepted)."""
    try:
        with wave.open(wav_path, "rb") as w:
            if w.getsampwidth() == 2 and w.getcomptype() == "NONE":
                os.makedirs(os.path.dirname(dst), exist_ok=True)
                shutil.copyfile(wav_path, dst)
                return
    except Exception:
        pass
    ff = which("ffmpeg")
    if not ff:
        raise RuntimeError(f"{wav_path} is not 16-bit PCM WAV and ffmpeg is not on PATH")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    run([ff, "-y", "-loglevel", "error", "-i", wav_path, "-c:a", "pcm_s16le", dst])


def decode_to_wav(src: str, dst: str, tmpdir: str) -> None:
    ext = os.path.splitext(src)[1].lower()
    if ext == ".wav":
        ensure_16bit_wav(src, dst)
        return
    if ext == ".binka":
        vgm = which("vgmstream-cli", "vgmstream-cli.exe")
        b2w = which("bink2wav", "bink2wav64", "bink2wav.exe", "bink2wav64.exe")
        tmp_wav = os.path.join(tmpdir, os.path.basename(dst) + ".decoded.wav")
        if vgm:
            run([vgm, "-o", tmp_wav, src])
            ensure_16bit_wav(tmp_wav, dst)
            try: os.remove(tmp_wav)
            except OSError: pass
            return
        if b2w:
            run([b2w, src, tmp_wav])
            ensure_16bit_wav(tmp_wav, dst)
            try: os.remove(tmp_wav)
            except OSError: pass
            return
        raise RuntimeError("no .binka decoder found: install vgmstream-cli or RAD bink2wav/bink2wav64")
    ff = which("ffmpeg")
    if not ff:
        raise RuntimeError(f"{src}: ffmpeg is required to transcode {ext} to 16-bit PCM WAV")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    run([ff, "-y", "-loglevel", "error", "-i", src, "-c:a", "pcm_s16le", dst])


def unpack_pak(pak: str, tmpdir: str, repak: str | None) -> str:
    tool = repak or which("repak", "repak.exe")
    if not tool:
        raise RuntimeError(
            "repak is not on PATH. Install https://github.com/trumank/repak and re-run, or unpack "
            f"the pak manually:\n  repak unpack --output {tmpdir} {pak}\n"
            "then pass the extracted directory with --source.")
    out = os.path.join(tmpdir, "pak")
    os.makedirs(out, exist_ok=True)
    run([tool, "unpack", "--output", out, pak])
    return out


def extract_iostore(utoc: str, ucas: str, out: str, ue_version: str, retoc: str | None) -> str:
    tool = retoc or which("retoc", "retoc.exe")
    if not tool:
        raise RuntimeError(
            "retoc is not on PATH. Install https://github.com/trumank/retoc and re-run, or export "
            f"the IoStore container manually:\n  retoc to-legacy {utoc} {out} --version {ue_version}\n"
            "(ucas: %s) then pass the exported directory with --source." % ucas)
    os.makedirs(out, exist_ok=True)
    run([tool, "to-legacy", utoc, out, "--version", ue_version])
    return out


# ---------------------------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------------------------

def print_list(cues):
    table = cue_table(cues)
    print(f"{'cue id':44s} {'cat':6s} {'orig path':58s} evidence")
    for e in table:
        src = e["sources"][0] if e["sources"] else ""
        print(f"{e['id']:44s} {e['category']:6s} {str(e['path'] or ''):58s} {src}")
    counts = {}
    for e in table:
        counts[e["category"]] = counts.get(e["category"], 0) + 1
    print("\nTotal cues:", len(table), counts)
    print("Expected outputs: Resources/audio/<cue id>.wav (extraction prefers 16-bit PCM WAV).")


def main(argv=None):
    ap = argparse.ArgumentParser(description="Extract/decode original BGM, SE and voice cues into Resources/audio.")
    src_grp = ap.add_mutually_exclusive_group()
    src_grp.add_argument("--source", help="directory containing exported original assets (.binka/.wav/...), preserving Audio/<Category>/<name>")
    src_grp.add_argument("--pak", help="UE .pak container with the cooked /Game/Bacchus/Audio assets (requires repak)")
    src_grp.add_argument("--utoc", help="IoStore .utoc container (requires retoc; also pass --ucas)")
    ap.add_argument("--ucas", help="IoStore .ucas matching --utoc")
    ap.add_argument("--ue-version", default="UE5_3", help="retoc --version value (default UE5_3)")
    ap.add_argument("--repak", help="path to repak executable")
    ap.add_argument("--retoc", help="path to retoc executable")
    ap.add_argument("--out", default=DEFAULT_OUT, help="output dir (default: Resources/audio)")
    ap.add_argument("--list", action="store_true", help="print the manifest cue list and exit")
    ap.add_argument("--json", action="store_true", help="with --list: print machine-readable JSON")
    ap.add_argument("--dry-run", action="store_true", help="report found/missing cues, do not decode/write")
    ap.add_argument("--force", action="store_true", help="re-extract even if the output file exists")
    args = ap.parse_args(argv)

    cues = collect_manifest()
    if args.list:
        if args.json:
            print(json.dumps(cue_table(cues), indent=2, ensure_ascii=False))
        else:
            print_list(cues)
        return 0

    table = cue_table(cues)
    if not (args.source or args.pak or args.utoc):
        print("No original asset source given.")
        print("The original game binaries are NOT in this workspace: PENDING ASSET (main must supply/extract).")
        print("Pass --source <exported Resources dir>, --pak <file.pak> or --utoc <file.utoc> --ucas <file.ucas>.")
        print("Use --list to see every expected cue and its original /Game/Bacchus/Audio/... path.")
        return 2
    if args.utoc and not args.ucas:
        ap.error("--utoc requires --ucas")

    tmproot = None
    source_dir = args.source
    try:
        if args.pak:
            tmproot = tempfile.mkdtemp(prefix="dg_audio_pak_")
            source_dir = unpack_pak(args.pak, tmproot, args.repak)
        elif args.utoc:
            tmproot = tempfile.mkdtemp(prefix="dg_audio_iostore_")
            source_dir = extract_iostore(args.utoc, args.ucas, tmproot, args.ue_version, args.retoc)
        if not source_dir or not os.path.isdir(source_dir):
            print(f"ERROR: source directory not found: {source_dir}")
            return 2

        idx = index_sources(source_dir)
        print(f"Indexed {len(idx)} exported asset files under {source_dir}")

        found, missing = [], []
        for e in table:
            p = lookup_source(idx, e)
            (found if p else missing).append((e, p))

        print(f"Manifest cues: {len(table)}  found: {len(found)}  PENDING ASSET: {len(missing)}")
        for e, p in missing:
            print(f"  PENDING ASSET {e['id']:42s} expected at {e['path']}")
        if args.dry_run:
            for e, p in found:
                print(f"  found {e['id']:42s} <- {p}  ->  {os.path.join(args.out, e['id'] + '.wav')}")
            print("dry run: nothing written")
            return 0

        done = failed = 0
        for e, p in found:
            dst = os.path.join(args.out, e["id"] + ".wav")
            if os.path.exists(dst) and not args.force:
                print(f"skip (exists) {dst}")
                continue
            tmpdir = tempfile.mkdtemp(prefix="dg_audio_dec_")
            try:
                decode_to_wav(p, dst, tmpdir)
                print(f"OK {e['id']} <- {p} -> {dst}")
                done += 1
            except Exception as ex:
                print(f"FAILED {e['id']} <- {p}: {ex}")
                failed += 1
            finally:
                shutil.rmtree(tmpdir, ignore_errors=True)
        print(f"Extracted {done} cue(s), {failed} failed, {len(missing)} still PENDING ASSET.")
        if failed or missing:
            print("NOTE: missing cues stay silent in the port and are logged once as 'Audio: missing asset <cue>'.")
        return 0 if failed == 0 else 1
    finally:
        if tmproot:
            shutil.rmtree(tmproot, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
