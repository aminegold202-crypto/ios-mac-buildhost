# Task UE22 — UE rewrite 22: original game data staging, manifest and verification tooling

- **Unit:** UE22 (18-agent UE rewrite wave, model `#max`; 25 UE tasks across 18 agents; NOT a G/H package, NOT counted in task4 X/20).
- **Owner:** agent-15 (primary task). **Report file:** `UE22_DATA_STAGING_MANIFEST.md` (workspace root `C:\agent-kit`).
- **Model variant:** `opencode/deepseek-v4.1-flash-free#max`.
- **Assigned reference sources (read-only):** `Resources/data/` (266 JSON files: 261 under `Game/` + 5 top-level), `Resources/text/` (17 JSON tables), `Resources/wb/` (99 WB layout JSONs), `reference/bar-json/` (5 files), `reference/resources-manifest.txt`, `ue/ORIGINAL_GAME_REFERENCE.md`, `ue/README_UE_REWRITE.md`, `context/v12-delta-evidence.md`, `context/evidence-ledger.md`, `context/status.md`.
- **UE target files (create/edit ONLY these):** `ue/Tools/stage_game_data.py`, `ue/Tools/verify_game_data.py` (optional if folded into the stage script), `ue/Resources/README.md`, `ue/Resources/GAME_DATA_MANIFEST.json`, `ue/Resources/GAME_DATA_MANIFEST.sha256`, and the workspace-root report `UE22_DATA_STAGING_MANIFEST.md`.
- **Read first:** `ue/ORIGINAL_GAME_REFERENCE.md`, `ue/README_UE_REWRITE.md`, `context/v12-delta-evidence.md`, `reference/resources-manifest.txt`, and the staged `Resources/` trees.

## Mission

Build the deterministic data staging and integrity tooling for the UE 5.8 iOS rewrite. Every UE rewrite task expects the original game's verified JSON data/text/WB/bar-json tables at fixed relative paths; this task must provide a reproducible Python 3 stager/verifier that checks the exact original counts, JSON validity and SHA-256 hashes, emits the checked-in manifest under `ue/Resources/`, and stages the verified files into the UE project data layout when run on a machine that has the source tables. This is real tooling, not a report-only audit. Windows RDP has the JSON tables but not the binary assets: mark missing binaries `PENDING ASSET`.

## Required work

- Write `ue/Tools/stage_game_data.py` (Python 3 standard library only) with clear CLI modes:
  - `--verify` (default dry-run): verify source tree counts and parse every JSON; compare bucket counts to the contract:
    - `Resources/data`: 266 files (261 under `Game/` + top-level `AuraPoints.json`, `FamAnim.json`, `FamMouth.json`, `Scripts.json`, `Seq.json`)
    - `Resources/text`: 17 files
    - `Resources/wb`: 99 files
    - `reference/bar-json`: 5 files (`bar_assets.json`, `bar_layout.json`, `bar_meta.json`, `bar_orig_mats.json`, `bar_walk.json`)
  - `--write-manifest`: write deterministic `ue/Resources/GAME_DATA_MANIFEST.json` (schema version, generated counts, per-bucket bytes/file counts/aggregate SHA-256, sorted per-file `{path, size, sha256}` list) and a sorted `ue/Resources/GAME_DATA_MANIFEST.sha256` (`<sha256>  <relative-path>` lines) from the verified workspace sources. Paths must be relative POSIX paths, no absolute host paths or timestamps that break reproducibility.
  - `--stage <dest>`: copy verified files into the UE runtime data layout (`<dest>/data/...`, `<dest>/text/...`, `<dest>/wb/...`, `<dest>/bar-json/...`) with the original directory structure preserved; refuse on verification failure; default destination when omitted can be `ue/Content/Data/Original` relative to the project root. Never copy binary assets from `Resources/bar|img|fonts|frames` (absent on Windows) — those stay `PENDING ASSET`.
  - Exit non-zero on count mismatch, parse error, duplicate path or missing source file; print a concise summary.
- Verify the staged source data against `context/v12-delta-evidence.md` (1.0.2 pack equality: Text 17/17, UI 99/99, 261/261 Game JSONs sha256 identical to `pack_data` where hashes/evidence are present). Do not invent hashes for files the evidence does not list; record what is locally verified vs evidence-cited.
- Write `ue/Resources/README.md` documenting the manifest schema, the runtime data path contract (`Content/Data/Original/...` after running `--stage`), how UE C++ modules locate the files (`FPaths::ProjectContentDir()` / `Saved`), and the `PENDING ASSET` status of binary resources (`Resources/bar/movies`, `img`, `fonts`, `frames`, and any manifest entries absent from Windows).
- Run the tool on Windows against the workspace data, generate/check in the manifest files, and capture exact commands and results (file counts, byte totals, aggregate hashes, JSON parse count) in the report.

## Original-game comparison (mandatory)

Compare against the original game evidence (never against another port; **do NOT read/copy `reference/reflux-player/**`**):
- `ue/ORIGINAL_GAME_REFERENCE.md` (266/17/99/5 counts), `context/v12-delta-evidence.md` (1.0.2 equality), `context/evidence-ledger.md`, `reference/resources-manifest.txt` (binary/resource manifest entries).
- Record a comparison table in the report: `contract/evidence | actual count or hash | match / fixed / disclosure`. Any count/hash mismatch must be disclosed, not hidden.

## Static verification & deliverables

- Write/update `UE22_DATA_STAGING_MANIFEST.md` early and often in `C:\agent-kit\UE22_DATA_STAGING_MANIFEST.md`; finish with a concise summary message. Required report sections: status; deliverables/CLI contract; original-game comparison table; static checks (exact commands/results including `--verify`, manifest regeneration determinism check and a temporary `--stage` test); PENDING MAC / PENDING ASSET / UNKNOWN; integration assumptions.
- Save report/progress early and often so work survives provider limits. Work only inside `C:\agent-kit`; never edit `.agent/**`, `task*.txt`, `fuction.txt`, `overall.txt`, `set-progress.sh`, `Sources/**`, other agents' UE files, or original `Resources/**`; no GitHub repos/push/uploads/secrets; no invented assets/behavior.
