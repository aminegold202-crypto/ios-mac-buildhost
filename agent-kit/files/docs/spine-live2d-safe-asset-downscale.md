# Skeletal-animation-safe asset downscaling (Spine / Live2D WebView games)

Saved 2026-12-18 from the working SEKSCAPE demo 0.1.1 iOS port.
SEKSCAPE's art is **Spine 4.2.17** inside **Phaser 3.55.2** (colloquially called "Live2D"); the same principles apply to Live2D Cubism and other skeletal runtimes.

## Non-negotiable rules

1. **Never just resize atlas PNGs without fixing metadata.**
   - **Spine**: every pixel-space field in every `.atlas` region must be scaled by the same factor (`bounds`, `offsets`, `orig`, `size`, `offset`, `xy`; keep `rotate`), page `size` updated, then regions re-packed. Skeleton JSON/bones/animations stay untouched.
   - **Live2D Cubism**: UVs in `.moc3` are normalized against the whole texture page. Resize each texture page **uniformly as a whole** (same factor for every page of that model); do **not** crop/re-pack pieces or change page layout/names. Do not edit `.moc3`/artmesh data. Keep texture names listed in `.model3.json`.
2. **Never use plain `PIL.Image.resize()` on already-premultiplied RGBA atlas pages.**
   - Pillow 13 converts RGBA→RGBa (premultiplies) before resampling and back after, double-premultiplying and creating low-alpha bright spikes → white/pink edge fringes.
   - Resize raw R/G/B/A bands separately (`band.resize(size, LANCZOS)` on `'L'` bands), then clamp `RGB <= A` (`ImageChops.darker`). This also forces RGB=0 where A=0.
3. **Straight-alpha standalone PNGs need explicit premultiply-space resizing.**
   - Premultiply RGB by A → resize bands with Lanczos → clamp premult RGB <= resized A → un-premultiply (`c * 255 / a`, 0 when a=0) → save straight-alpha PNG. Transparent pixels end with RGB=0, no halos.
   - Opaque (`RGB` or A=255) images can use plain Lanczos.
4. **Separate logical size from physical texture size.**
   - Game layout/camera/input hit areas must keep original logical dimensions (e.g. 1920x1080) while the GPU uploads the downscaled texture.
   - For Phaser: manifest `window.__SEKS_LOGICAL_SIZES__ = { "asset/...png": [origW, origH] }`; in `ImageFile.addToCache` attach `image.__seksLogicalWidth/Height`; in `TextureSource` initialize `this.width = width || source.__seksLogicalWidth || source.naturalWidth ...` (same for height). GL upload still reads the physical `image` pixels.
   - Spine atlas/regions do not need the manifest: skeleton attachment world sizes come from skeleton data; scaled atlas region metadata + UVs map the smaller texture to the same world quad.
5. **Always validate by both pixel invariants and live runtime tests** (see checklist).

## SEKSCAPE case study (working numbers)

- Source `www` 107.5 MB → `www-lite` 56.0 MB.
- Total pixels 1100.3 MP → 134.7 MP (RGBA 4401 MB → 539 MB).
- Factors: `PHYS = 1334/1920 = 0.69479`; 2x art displayed at `setScale(0.5)` uses `D2 = 0.5 * PHYS = 0.34740` (`ATLAS_FACTOR = D2`).
  - Fullscreen backgrounds/`images/*`, `title/bg.png`, `sleep` full-screen layers: `PHYS`.
  - Most 2x standalone art + `title/*` + `title/EN|JP/*` + `UI/backButton.png`: `D2`.
  - `UI/items/*`: `0.78 * PHYS`; `sleep` UI buttons/kimochi: `PHYS`; title logos/tiny languages: `0.06/0.17/0.7 * PHYS`.
  - `asset/` prefix is kept in manifest keys but stripped before factor classification.
- Atlases: 10 `.atlas` files, 48 pages, 343 regions; atlas pixels 281.9 MP → 33.2 MP; loaded at runtime ~150.6 MB standalone + 114.4 MB atlas (matches pre-lite load footprint).
- Standalone: 197 PNGs, 818.4 MP → 101.5 MP; 197 logical-size entries, 0 mismatches.
- Runtime check: `demoEN` physical 283x48 with logical 816x137; hit box/display size unchanged.

## Pipeline steps (SEKSCAPE scripts)

Scripts live in `scripts/sekscape/` in this workspace (copied from `/var/jb/tmp/av43/`):

1. **`build_assets_web.py`**
   - Walk source tree; non-PNG/non-atlas files copied verbatim except `dist/game.js` replaced by optimized bundle and `index.html` gets `<script src="./logical-sizes.js"></script>` injected before `dist/game.js`.
   - Parse each `.atlas`; for every region:
     - read `bounds:x,y,w,h` and `rotate` (`true`/`90`/`180`/`270`); crop source page (swap w/h for 90/270).
     - scale region dims/fields with `round(v * ATLAS_FACTOR)` (min 1).
     - resize crop with band-wise premultiplied Lanczos (`resize_premultiplied`), add 1px extruded border (`make_tile`) to stop filtering seams.
   - Shelf-pack all tiles per original page (searches candidate widths), paste, validate `RGB<=A` and transparent RGB=0, save PNG; write updated `.atlas` with new page `size`, scaled region fields, new `bounds`; keep pages/paths/names.
   - Standalone PNGs: choose factor from path table; record original `[w,h]` in logical manifest; resize with `resize_standalone` (premultiply-clamp-unpremultiply for alpha; plain for opaque); save `logical-sizes.js`.
2. **`build_game.mjs`** — esbuild bundle from `game/src/game.js`:
   - patches Phaser `TextureSource.js` and `ImageFile.js` (logical dims lookup keys `asset/...`, strip leading `./`/`/`, drop query).
   - Patches SEKSCAPE's 10 drag handlers (`sleepDrainX = deltaX * (60/1000)`; keep speed threshold on real `speedX`, drain by `sleepDrainX`; fallback when `deltaTime <= 0`). This is game-specific 60 Hz normalization, not part of generic asset pipeline.
   - Guards `if (game && game.canvas)` in resize, exposes `window.__sekscapeGame`.
3. **`validate_lite.py`** — invariant + crop comparison + contact sheets.
4. **`test_lite.js` / `test_drag.js`** — Puppeteer Chrome tests (touch emulation, 1334x750 / 844x390). `test_drag.js` taps title, waits for `smg`, taps HAND button to enable drag zones, optionally no-ops `game.renderer.render` during drag if SwiftShader is slow, sends 12 touch moves over 1050 px, asserts sleepDepth drops but does not insta-zero. Verify actual drag duration is <2s so speed threshold (>0.5 px/ms) is passed; slow headless frames make drag fail by design, not normalization.
5. **iOS wrapper** — WKWebView loads `http://127.0.0.1:52731/index.html` from bundled `www-lite`; localStorage origin stays stable because port is fixed.

### Exact validation results that passed

- Atlas: page/region lists match original; 48 pages; 343 regions verified (0 mismatches); PMA invariant passes (RGB<=A, transparent RGB=0, 0 clamped after resize check).
- Standalone: 197 resized; transparent RGB=0; 197 manifest entries 0 mismatches.
- Chrome: title→`smg` via **touchscreen.tap**; all textures loaded; logic sizes honored; HAND zone visible; normalized drag 1050 px drained `sleepDepth` 70.1→12.8 then regen (not instant wake). Only favicon 404.
- iOS 26.2 simulator (iPhone 16e, Xcode 26.6): app launches, server starts, page loads, title renders from offline assets. First simulator screenshot right after boot can be black — wait and capture again; portrait simulator screenshot shows landscape UI rotated 90° (expected).

## Applying to a new game (e.g. MUC)

1. **Identify engine + animation runtime** (Spine? Live2D Cubism? Unity? Phaser?).
2. **Find real display scale** (skeleton attachment sizes, `setScale`, layout offsets). Choose uniform physical factor per asset class; keep original logical 1920x1080-style coordinates.
3. **Inventory**: list standalone PNGs vs atlas pages (Spine `.atlas`; Live2D texture PNGs from `*.model3.json` / `*.cdi3.json`).
4. **Downscale**:
   - Standalone: use alpha-aware resize above; record logical sizes + patch engine if engine uses image dims for layout.
   - Spine: region crop → premultiplied band Lanczos → 1px extrude → repack → scale all atlas coordinate fields + page sizes.
   - Live2D: uniform whole-page resize of every model texture page; preserve names/format/alpha convention expected by runtime (check whether runtime uses premultiplied or straight textures before choosing clamp/unpremultiply). Never repack Live2D pages.
   - Unity/other engines with built-in texture Max Size / mip settings may do equivalent downscale safely; still verify atlas/sprite references and test animations.
5. **Validate**: invariants, region crop comparisons, logical-size manifest; runtime screenshots + touch/drag tests in Chrome and iOS simulator; check memory/loaded texture stats; watch console/network errors.
6. **Package/deliver**: single `NAME-unsigned.ipa` filename (SEKSCAPE uses `/var/jb/tmp/sekscape/SEKSCAPE-unsigned.ipa`); do not keep duplicate alias copies. No GitHub upload/release without asking user.

## Environment used

- Python 3.15.2 + Pillow 13.0.0 (venv `~/sekscape/venv`), Node v24.23.0, npm 11.21.3, esbuild 0.28.2, puppeteer-core 26.3.0, phaser 3.55.2, @esotericsoftware/spine-phaser 4.2.17, Xcode 26.6 (iOS 26.5 SDK), Chrome headless SwiftShader.
- Build host was ephemeral Mac workspace `/Users/AmineGold/sekscape`; deliverable and scripts copied to phone for persistence.
