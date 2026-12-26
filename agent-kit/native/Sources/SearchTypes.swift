import Foundation
import simd
import CoreGraphics

// G02 - Search mode A: shared search-scene definitions.
// Coordinates are the original level's UE centimetres (x, y, z); yaw/pitch in degrees.
// Evidence: DGSearch.cpp/.h (see G02_SEARCH_SCENE.md for exact line references).

// MARK: - Places / poses

struct SearchPose {
    var loc: SIMD3<Float>
    var yaw: Float
    var pitch: Float = 0
}

/// Named exploration places (G02) mapped from the original `TagAt` table (DGSearch.cpp:407-415)
/// and the family-room sub-level scripts (`CS_Search_FamRoomDoor`).
enum SearchPlace: String, CaseIterable {
    case bar
    case restroom
    case famRoom

    /// Restroom after a lost round, see `TagAt("Lose")`.
    /// Family room: script `CS_Search_FamRoomDoor` warps to local (0,0,95) yaw -90 inside
    /// LV_Sandbox_SearchMode_Fam; merged into the single search scene that maps next to the
    /// family-room contents (chair spot at -727,-446) so the pose is that sub-level start.
    var pose: SearchPose {
        switch self {
        case .bar: return SearchTagPose.pose(for: "OP_EnterBar") // Continue from bar: (539.6, 17.7, 95) yaw -160
        case .restroom: return SearchTagPose.pose(for: "Lose")   // (-1411, -633, -462) yaw -30
        case .famRoom: return SearchPose(loc: SIMD3<Float>(-727, -446, 95), yaw: -90, pitch: 0)
        }
    }

    var levelName: String {
        switch self {
        case .bar: return "bar"
        case .restroom: return "toilet"
        case .famRoom: return "fam_room"
        }
    }
}

/// Exact `TagAt` table of the original director (DGSearch.cpp:407-415).
enum SearchTagPose {
    static func pose(for tag: String) -> SearchPose {
        switch tag {
        case "Lose":
            return SearchPose(loc: SIMD3<Float>(-1411, -633, -462), yaw: -30, pitch: 0)
        case "OP_EnterBar":
            return SearchPose(loc: SIMD3<Float>(539.6, 17.7, 95), yaw: -160, pitch: 0)
        case "OP_DoorInSide":
            return SearchPose(loc: SIMD3<Float>(609.7, -66.3, 234), yaw: 150, pitch: 0)
        case "OP_DoorOutSide":
            return SearchPose(loc: SIMD3<Float>(808.9, -181.3, 144), yaw: 150, pitch: 0)
        default:
            return SearchPose(loc: SIMD3<Float>(0, 0, 95), yaw: -90, pitch: 0)
        }
    }
}

// MARK: - Game constants mirrored from DGRules.h (read-only copies; G03 owns the live rules)

enum SearchKeys {
    static let silver: Int32 = 1
    static let gold: Int32 = 2
    static let fragment: Int32 = 4
}

enum SearchSpot {
    static let gramophone = 0
    static let gramoBox = 1
    static let mirror = 2
    static let paintR = 3
    static let paintL = 4
    static let armor = 5
    static let shelf = 6
    static let wallet = 7
    static let toilet = 8
    static let count = 9
}

enum SearchRabbitSpot {
    static let table = 0
    static let box = 1
    static let backroom = 2
    static let under = 3
    static let chest = 4
    static let toilet = 5
    static let armor = 6
    static let chair = 7
    static let count = 8
}

enum SearchSoulCategory {
    static let unique: Int32 = 0
    static let common: Int32 = 1
    static let special: Int32 = 2
}

// MARK: - Interaction points (MakePoints, DGSearch.cpp:120-141)

enum SearchInteractKind {
    case finish
    case key
    case tips
    case doorToBar
    case famDoor
    case famExit
    case paintingFam
    case paintingToilet
    case paintingBar
    case soulSpot
    case rabbit
}

struct SearchInteractDef {
    let index: Int
    let script: String
    let at: SIMD3<Float>
    let ext: SIMD3<Float>
    let yaw: Float
    let prompt: String
    /// `Front` yaw gate (>= 999 means no gate). Set for FamRoomDoor/FamRoomExit and Tips.
    let front: Float
    let kind: SearchInteractKind
    /// Soul spot index (0..8) for `CS_Search_InteractSoul`, otherwise -1.
    let spot: Int
    /// Rabbit spot index (0..7) for `CS_Search_Rabbit`, otherwise -1.
    let rabbit: Int
}

enum SearchPoints {
    static let all: [SearchInteractDef] = make()

    private static func make() -> [SearchInteractDef] {
        var out: [SearchInteractDef] = []
        let ex = "SYS_05BTN_INT_000"

        func add(_ script: String, _ at: SIMD3<Float>, _ ext: SIMD3<Float>, _ yaw: Float, _ prompt: String,
                 _ kind: SearchInteractKind, front: Float = 999, spot: Int = -1, rabbit: Int = -1) {
            out.append(SearchInteractDef(index: out.count, script: script, at: at, ext: ext, yaw: yaw,
                                         prompt: prompt, front: front, kind: kind, spot: spot, rabbit: rabbit))
        }

        // 0..4 basics (exact typo `CS_Serach_ConfirmFinishSearch` preserved)
        add("CS_Serach_ConfirmFinishSearch", SIMD3<Float>(7, -189, 153), SIMD3<Float>(71, 32, 32), 0, "SYS_BAR_FEMME", .finish)
        add("CS_Search_KeyItem_Silver", SIMD3<Float>(-104, -129, 153), SIMD3<Float>(15, 15, 30), 90, ex, .key)
        add("CS_Search_KeyItem_Gold", SIMD3<Float>(-72, -155, 171), SIMD3<Float>(15, 15, 30), 90, ex, .key)
        add("CS_Search_KeyItem_GoddessFragment", SIMD3<Float>(91, -136, 155), SIMD3<Float>(15, 15, 30), 90, ex, .key)
        add("CS_Search_Tips", SIMD3<Float>(305, -112, 179), SIMD3<Float>(32, 32, 32), 100, ex, .tips, front: 150)
        // 5..7 doors
        add("CS_Search_DoorToBar", SIMD3<Float>(-1360, -505, -435), SIMD3<Float>(32, 38, 74), -150, "SYS_05BTN_INT_010", .doorToBar)
        add("CS_Search_FamRoomDoor", SIMD3<Float>(-223, -299, 117), SIMD3<Float>(32, 38, 90), 30, ex, .famDoor, front: 30)
        add("CS_Search_FamRoomExit", SIMD3<Float>(-279, -332, 117), SIMD3<Float>(32, 38, 90), -150, ex, .famExit, front: -150)
        // 8..10 paintings
        add("CS_Search_Painting_FamRoom", SIMD3<Float>(-777, -433, 189), SIMD3<Float>(48, 52, 39), 30, ex, .paintingFam)
        add("CS_Search_Painting_Toilet", SIMD3<Float>(-1312, -613, -404), SIMD3<Float>(16, 48, 27), -150, ex, .paintingToilet)
        add("CS_Search_Painting_Bar", SIMD3<Float>(356, -460, 216), SIMD3<Float>(64, 54, 40), 60, ex, .paintingBar)
        // 11..19 soul spots (order = SP_GRAMOPHONE .. SP_TOILET)
        let soulAt: [SIMD3<Float>] = [
            SIMD3<Float>(-283, -100, 200), SIMD3<Float>(-283, -100, 55), SIMD3<Float>(-8, 120, 230),
            SIMD3<Float>(-260, 168, 216), SIMD3<Float>(347, 138, 164), SIMD3<Float>(274, -399, 190),
            SIMD3<Float>(0, -400, 210), SIMD3<Float>(250, -180, 100), SIMD3<Float>(-1500, -623, -425)
        ]
        let soulExt: [SIMD3<Float>] = [
            SIMD3<Float>(48, 48, 48), SIMD3<Float>(56, 48, 56), SIMD3<Float>(48, 32, 48),
            SIMD3<Float>(48, 64, 56), SIMD3<Float>(48, 44, 52), SIMD3<Float>(48, 48, 48),
            SIMD3<Float>(40, 40, 40), SIMD3<Float>(36, 36, 36), SIMD3<Float>(24, 32, 32)
        ]
        let soulYaw: [Float] = [70, 77, -90, -90, -90, 50, 90, 60, 30]
        for i in 0..<SearchSpot.count {
            add("CS_Search_InteractSoul", soulAt[i], soulExt[i], soulYaw[i], ex, .soulSpot, spot: i)
        }
        // 20..27 rabbit spots (RABBIT_SPOTS)
        let rabbitAt: [SIMD3<Float>] = [
            SIMD3<Float>(-135, -128, 146), SIMD3<Float>(-298, -136, 45), SIMD3<Float>(-250, -245, 26),
            SIMD3<Float>(120, -215, 26), SIMD3<Float>(469, -449, 132), SIMD3<Float>(-1456, -508, -535),
            SIMD3<Float>(348, -418, 103), SIMD3<Float>(-727, -446, 103)
        ]
        for i in 0..<SearchRabbitSpot.count {
            let ext: SIMD3<Float>
            if i == 5 {
                ext = SIMD3<Float>(30, 30, 85)
            } else if i >= 1 && i <= 3 {
                ext = SIMD3<Float>(55, 55, 100)
            } else {
                ext = SIMD3<Float>(30, 30, 30)
            }
            let yaw: Float = i == 5 ? 30 : 0
            add("CS_Search_Rabbit", rabbitAt[i], ext, yaw, ex, .rabbit, rabbit: i)
        }
        return out
    }
}

/// Nearest interactable under the crosshair: 5 cm ball swept 100 cm from 80 above the actor
/// (DGSearch.cpp:143-154). `enabled` is the point's `On()` condition.
enum SearchAim {
    static func aimed(actor: SIMD3<Float>, yaw: Float, pitch: Float, points: [SearchInteractDef],
                      enabled: (SearchInteractDef) -> Bool) -> Int {
        let deg = Float.pi / 180
        let cy = cos(yaw * deg), sy = sin(yaw * deg)
        let cp = cos(pitch * deg), sp = sin(pitch * deg)
        let forward = SIMD3<Float>(cp * cy, cp * sy, sp)
        let origin = SIMD3<Float>(actor.x, actor.y, actor.z + 80)
        var best: Float = 100
        var bestIndex = -1
        for p in points {
            if !enabled(p) { continue }
            if p.front < 999 {
                let fr = p.front * deg
                let frontVec = SIMD3<Float>(cos(fr), sin(fr), 0)
                let rel = SIMD3<Float>(origin.x - p.at.x, origin.y - p.at.y, 0)
                if frontVec.x * rel.x + frontVec.y * rel.y <= 0 { continue }
            }
            // R.UnrotateVector(E - P), R.UnrotateVector(V), R = FRotator(0, P.Yaw, 0)
            let ry = p.yaw * deg
            let rc = cos(ry), rs = sin(ry)
            let dx = origin.x - p.at.x, dy = origin.y - p.at.y, dz = origin.z - p.at.z
            let o = SIMD3<Float>(dx * rc + dy * rs, -dx * rs + dy * rc, dz)
            let f = SIMD3<Float>(forward.x * rc + forward.y * rs, -forward.x * rs + forward.y * rc, forward.z)
            let ex = p.ext + SIMD3<Float>(5, 5, 5)
            var t0: Float = 0
            var t1: Float = best
            var hit = true
            for k in 0..<3 {
                let ok = k == 0 ? o.x : (k == 1 ? o.y : o.z)
                let fk = k == 0 ? f.x : (k == 1 ? f.y : f.z)
                let ek = k == 0 ? ex.x : (k == 1 ? ex.y : ex.z)
                if abs(fk) < 1e-4 {
                    if abs(ok) > ek { hit = false; break }
                    continue
                }
                var a = (-ek - ok) / fk
                var c = (ek - ok) / fk
                if a > c { let t = a; a = c; c = t }
                t0 = max(t0, a)
                t1 = min(t1, c)
                if t0 > t1 { hit = false; break }
            }
            if hit && t0 < best {
                best = t0 + (p.script.contains("Painting") ? 5 : 0)
                bestIndex = p.index
            }
        }
        return bestIndex
    }
}

// MARK: - Prop / search state snapshot (G03 owns the real game state and pushes this)

struct SearchPropState {
    var keys: Int32 = 0
    var keysHidden = false
    var fragmentHidden = false
    var keyFadeSeconds: Float = 0

    var searchWin = false
    var lowMode = false
    var inRoom = false
    var challenge = false
    /// `G.endings` bits; only bit 7 (`endings >> 7 & 1`) is used by PaintingShown.
    var endings: UInt32 = 0
    /// `G.paintings`: 1 family room, 2 restroom, 4 bar (MarkPaintingSeen).
    var paintings: UInt32 = 0

    var searches = 0
    /// `G.spot_soul[9]`: soul id per spot or -1.
    var spotSoul: [Int32] = Array(repeating: -1, count: SearchSpot.count)
    /// Category per soul id (SOUL_UNIQUE=0, SOUL_COMMON=1, SOUL_SPECIAL=2); unknown ids fall back to common.
    var soulCategory: [Int32] = []

    /// `G.rabbit[8]`: -2 = nothing, -1 = bunny with coins only, >= 0 = memo index.
    var rabbit: [Int32] = Array(repeating: -2, count: SearchRabbitSpot.count)
    var rabbitsMet = 0
    var memos: UInt32 = 0

    var famInRoom = false
    var famTableLevel = 1
    var stand = true
    var lives = 3
    /// `LifeKeep`: the candle line currently being kept lit during its extinguish animation.
    var lifeKeep = 0
    /// True while a soul is being taken (`UDGDirector::Soul` valid during `TakeSoul`, DGSearch.cpp:352-377).
    /// Outlines are suppressed while it is shown (`Outlines()`: `bOn = ... && !IsValid(Soul)`, DGSearch.cpp:234);
    /// G03 sets this around the soul capture sequence.
    var soulCapturing = false

    /// Optional extinguish animation override for flames 9..11 driven by the toilet sequence (`ExtinguishLife`).
    var flameOutIndex: Int? = nil
    var flameOutTime: Float = 0

    /// C++ `PaintingShown(Before)` (DGSearch.cpp:118-119).
    func paintingShown(_ before: Int) -> Bool {
        if before == 0 { return true }
        if challenge { return true }
        if ((endings >> 7) & 1) != 0 { return true }
        return (paintings & UInt32(before)) != 0
    }

    func soulCategoryValue(_ soul: Int) -> Int32 {
        guard soul >= 0 && soul < soulCategory.count else { return SearchSoulCategory.common }
        return soulCategory[soul]
    }

    /// The exact `On()` conditions from MakePoints (DGSearch.cpp:124-140).
    func interactEnabled(_ p: SearchInteractDef) -> Bool {
        switch p.kind {
        case .finish:
            return !inRoom && searchWin
        case .key:
            if inRoom || keysHidden { return false }
            switch p.script {
            case "CS_Search_KeyItem_Silver": return (keys & SearchKeys.silver) != 0
            case "CS_Search_KeyItem_Gold": return (keys & SearchKeys.gold) != 0
            case "CS_Search_KeyItem_GoddessFragment": return !fragmentHidden && (keys & SearchKeys.fragment) != 0
            default: return false
            }
        case .tips:
            return !inRoom && searchWin
        case .doorToBar:
            return !inRoom
        case .famDoor:
            return !inRoom
        case .famExit:
            return inRoom
        case .paintingFam:
            return inRoom && paintingShown(0)
        case .paintingToilet:
            return !inRoom && paintingShown(1)
        case .paintingBar:
            return !inRoom && paintingShown(2)
        case .soulSpot:
            if inRoom || p.spot < 0 || p.spot >= spotSoul.count { return false }
            let s = Int(spotSoul[p.spot])
            if s < 0 { return false }
            return searches > 0 || soulCategoryValue(s) == SearchSoulCategory.special
        case .rabbit:
            if p.rabbit < 0 || p.rabbit >= rabbit.count { return false }
            let on = rabbit[p.rabbit] >= -1
            let chair = p.rabbit == SearchRabbitSpot.chair
            return on && (inRoom == chair)
        }
    }

    /// Silver / gold / fragment sprite visibility (DGSearch.cpp:252-256).
    func keyVisible(_ bit: Int32) -> Bool {
        if keysHidden { return false }
        if (keys & bit) == 0 { return false }
        if bit == SearchKeys.fragment && fragmentHidden { return false }
        return true
    }
}

// MARK: - Outline entries (Outlines, DGSearch.cpp:200-247)

struct SearchOutlineEntry {
    let mesh: String
    let at: SIMD3<Float>
    /// Soul spot index (0..8) or -1 when the outline is matched by script.
    let spot: Int
    let script: String?
}

enum SearchOutline {
    static let entries: [SearchOutlineEntry] = [
        SearchOutlineEntry(mesh: "SM_Gramophone01", at: SIMD3<Float>(-289, -142, 152), spot: 0, script: nil),
        SearchOutlineEntry(mesh: "SM_Chest1_A", at: SIMD3<Float>(-298, -136, 0), spot: 1, script: nil),
        SearchOutlineEntry(mesh: "SM_OvalMirrorFrame01", at: SIMD3<Float>(-8, 123, 259), spot: 2, script: nil),
        SearchOutlineEntry(mesh: "SM_Picture08", at: SIMD3<Float>(-262, 119, 223), spot: 3, script: nil),
        SearchOutlineEntry(mesh: "SM_Picture01", at: SIMD3<Float>(348, 120, 189), spot: 4, script: nil),
        SearchOutlineEntry(mesh: "SM_GothicKnight01", at: SIMD3<Float>(251, -416, 0), spot: 5, script: nil),
        SearchOutlineEntry(mesh: "SM_CenterBottle01", at: SIMD3<Float>(0, -420, 156), spot: 6, script: nil),
        SearchOutlineEntry(mesh: "StaticMesh", at: SIMD3<Float>(310, -150, 140), spot: -1, script: "CS_Search_Tips"),
        SearchOutlineEntry(mesh: "SM_Mirror01", at: SIMD3<Float>(-1485, -615, -427), spot: 8, script: nil),
        SearchOutlineEntry(mesh: "SM_Door02", at: SIMD3<Float>(-446, 23, 0), spot: -1, script: "CS_Search_DoorToToilet"),
        SearchOutlineEntry(mesh: "SM_Door02", at: SIMD3<Float>(-1357, -504, -558), spot: -1, script: "CS_Search_DoorToBar"),
        SearchOutlineEntry(mesh: "SM_Picture05", at: SIMD3<Float>(340, -488, 218), spot: -1, script: "CS_Search_Painting_Bar"),
        SearchOutlineEntry(mesh: "SM_Picture05", at: SIMD3<Float>(-1298, -605, -412), spot: -1, script: "CS_Search_Painting_Toilet"),
        SearchOutlineEntry(mesh: "SM_Picture05", at: SIMD3<Float>(-791, -441, 190), spot: -1, script: "CS_Search_Painting_FamRoom")
    ]

    struct Highlight {
        let mesh: String
        let at: SIMD3<Float>
        let spot: Int
        let focused: Bool
        let gray: Bool
    }

    /// Reproduces the overlay-material selection loop of DGSearch.cpp:234-241 using the
    /// immutable point set (`SearchPoints.all`) and a `SearchPropState`.
    static func highlights(focus: Int, state: SearchPropState, points: [SearchInteractDef]) -> [Highlight] {
        var out: [Highlight] = []
        for o in entries {
            var gray = false
            var matched = false
            var isFocused = false
            for (i, p) in points.enumerated() {
                if p.rabbit >= 0 { continue }
                let same = o.spot >= 0 ? (p.spot == o.spot) : (o.script != nil && p.script == o.script!)
                if !same { continue }
                if !state.interactEnabled(p) { continue }
                let g = p.script == "CS_Search_Tips" || p.script == "CS_Search_DoorToBar"
                if i == focus {
                    matched = true
                    isFocused = true
                    gray = g
                    break
                }
                if o.spot >= 0 || g {
                    matched = true
                    gray = g
                }
            }
            if matched {
                out.append(Highlight(mesh: o.mesh, at: o.at, spot: o.spot, focused: isFocused, gray: gray))
            }
        }
        return out
    }
}

// MARK: - Sprites (keys, stand, rabbits, candle flames)

struct SearchSpriteSpec {
    let id: String
    /// UE cm.
    let at: SIMD3<Float>
    let width: Float
    let height: Float
    /// Sprite roll in degrees (ADGSprite::Tilt, keys use -18).
    let tilt: Float
    let tint: SIMD4<Float>
    let additive: Bool
    /// Direct textures tried in order, relative to the app resource root (e.g. "img/x.png").
    let textures: [String]
    /// Flipbook name in Seq.json (e.g. PF_FIRE_A_TYPEA_LOOP); overrides `textures` when present.
    let sequence: String?
    /// Absolute seconds into a one-shot sequence; nil means looping via scene time.
    let sequenceTime: Float?
    /// sRGB decode in shader for icon textures (direct key/rabbit/stand art).
    let srgb: Bool
}

enum SearchSprites {
    struct Flame {
        let at: SIMD3<Float>
        let w: Float
        let h: Float
        let typeB: Bool
    }

    /// DGSearch.cpp:194 `F[]`.
    static let flames: [Flame] = [
        Flame(at: SIMD3<Float>(67.3, -129.9, 140.4), w: 28.0, h: 28.0, typeB: false),
        Flame(at: SIMD3<Float>(70.5, -127.1, 132.6), w: 17.9, h: 17.9, typeB: false),
        Flame(at: SIMD3<Float>(-100.2, -150.1, 132.8), w: 17.9, h: 17.9, typeB: false),
        Flame(at: SIMD3<Float>(-104.1, -148.4, 140.6), w: 28.0, h: 28.0, typeB: false),
        Flame(at: SIMD3<Float>(305.7, -126.2, 215.9), w: 24.1, h: 24.1, typeB: false),
        Flame(at: SIMD3<Float>(-440.5, -200.1, 221.6), w: 37.9, h: 37.9, typeB: false),
        Flame(at: SIMD3<Float>(-728.2, -366.1, 222.1), w: 37.9, h: 37.9, typeB: false),
        Flame(at: SIMD3<Float>(360.9, -151.2, 256.4), w: 43.8, h: 43.8, typeB: false),
        Flame(at: SIMD3<Float>(536.8, -371.9, 256.4), w: 43.8, h: 43.8, typeB: false),
        Flame(at: SIMD3<Float>(-1292.7, -682.7, -413.6), w: 13.5, h: 13.8, typeB: true),
        Flame(at: SIMD3<Float>(-1308.2, -707.2, -412.6), w: 13.5, h: 13.8, typeB: true),
        Flame(at: SIMD3<Float>(-1300.5, -694.8, -409.3), w: 13.5, h: 13.8, typeB: true)
    ]

    /// Restroom life candle lines (Candles, DGSearch.cpp:189).
    static let candleLine: [Int] = [3, 1, 2]

    /// Builds the visible camera-facing sprites for the current state.
    /// `keyScales` = focus tween in tenths of a second (1.0 .. 1.15) per silver/gold/fragment.
    static func build(state: SearchPropState, points: [SearchInteractDef], keyScales: SIMD3<Float>) -> [SearchSpriteSpec] {
        var out: [SearchSpriteSpec] = []
        // Keys stay on the counter (DGSearch.cpp:252-256). `CS_..._Silver` leaf names drive focus scale.
        if state.keyVisible(SearchKeys.silver) {
            let s = 37.8 * keyScales.x
            out.append(SearchSpriteSpec(id: "Silver", at: SIMD3<Float>(-91.5, -128.6, 156.5), width: s, height: s, tilt: -18,
                                        tint: SIMD4<Float>(1, 1, 1, 1), additive: false,
                                        textures: ["img/t_key_i_00_silverkey.png", "img/gui_item_key_silver_kari.png"],
                                        sequence: nil, sequenceTime: nil, srgb: true))
        }
        if state.keyVisible(SearchKeys.gold) {
            let s = 37.8 * keyScales.y
            out.append(SearchSpriteSpec(id: "Gold", at: SIMD3<Float>(-74.5, -155, 171), width: s, height: s, tilt: -18,
                                        tint: SIMD4<Float>(1, 1, 1, 1), additive: false,
                                        textures: ["img/t_key_i_01_goldkey.png", "img/gui_item_key_gold_kari.png"],
                                        sequence: nil, sequenceTime: nil, srgb: true))
        }
        if state.keyVisible(SearchKeys.fragment) {
            let s = 37.8 * keyScales.z
            out.append(SearchSpriteSpec(id: "Fragment", at: SIMD3<Float>(96, -136.4, 158.3), width: s, height: s, tilt: -18,
                                        tint: SIMD4<Float>(1, 1, 1, 1), additive: false,
                                        textures: ["img/t_key_i_02_goddesskey.png", "img/gui_item_key_famroom_kari.png"],
                                        sequence: nil, sequenceTime: nil, srgb: true))
        }
        // Stand (Femme waiting silhouette art, hidden while she is in her room). TALL 215.6.
        if state.stand && !state.famInRoom {
            let t = state.famTableLevel == 4 ? "img/t_fam_stand2_i_typea.png" : "img/t_fam_stand1_i_typea.png"
            out.append(SearchSpriteSpec(id: "Stand", at: SIMD3<Float>(0, -244, 106.8), width: 215.6, height: 215.6, tilt: 0,
                                        tint: SIMD4<Float>(1, 1, 1, 1), additive: false,
                                        textures: [t], sequence: nil, sequenceTime: nil, srgb: true))
        }
        // Rabbits (Mark Rabbit%d, DGSearch.cpp:265-269).
        for p in points where p.kind == .rabbit {
            if !state.interactEnabled(p) { continue }
            out.append(SearchSpriteSpec(id: "Rabbit\(p.rabbit)", at: p.at, width: 49.5, height: 49.5, tilt: 0,
                                        tint: SIMD4<Float>(1, 1, 1, 1), additive: false,
                                        textures: ["img/gui_item_340pxsq_stuffedanimal.png"],
                                        sequence: nil, sequenceTime: nil, srgb: true))
        }
        // Decorative type-A flames and the three restroom life flames.
        for (i, f) in flames.enumerated() {
            if !f.typeB {
                out.append(SearchSpriteSpec(id: "FlameA_\(i)", at: f.at, width: f.w, height: f.h, tilt: 0,
                                            tint: SIMD4<Float>(1.5, 1.2, 1.3, 1), additive: true,
                                            textures: [], sequence: "PF_FIRE_A_TYPEA_LOOP", sequenceTime: nil, srgb: false))
                continue
            }
            let j = i - 9
            if j < 0 || j >= candleLine.count { continue }
            let visible = candleLine[j] <= state.lives || candleLine[j] == state.lifeKeep
            if !visible { continue }
            if let outIdx = state.flameOutIndex, outIdx == j {
                out.append(SearchSpriteSpec(id: "FlameB_\(j)", at: f.at, width: f.w, height: f.h, tilt: 0,
                                            tint: SIMD4<Float>(1, 1, 1, 1), additive: true,
                                            textures: [], sequence: "PF_FIRE_A_TYPEB_OUT", sequenceTime: state.flameOutTime, srgb: false))
            } else {
                out.append(SearchSpriteSpec(id: "FlameB_\(j)", at: f.at, width: f.w, height: f.h, tilt: 0,
                                            tint: SIMD4<Float>(1, 1, 1, 1), additive: true,
                                            textures: [], sequence: "PF_FIRE_A_TYPEB_LOOP1", sequenceTime: nil, srgb: false))
            }
        }
        return out
    }
}

// MARK: - Render request + delegate / controlling protocols (G02 <-> G03 seam)

struct SearchRenderRequest {
    /// Actor location (capsule centre); camera eye is derived (z + 90, low mode z + 50).
    var actor: SIMD3<Float> = SIMD3<Float>(0, 0, 95)
    var yaw: Float = -90
    var pitch: Float = 0
    var lowMode = false
    var fov: Float = 80
    var state = SearchPropState()
    var focus: Int = -1
    var keyScales = SIMD3<Float>(1, 1, 1)
    var specialEffects = true
    /// Scene time in seconds (frozen while paused).
    var time: Float = 0
    /// Depth-of-field style radial blur strength 0..1 (SearchSetup: `bWin || bEvent` keeps it 0).
    var dof: Float = 0
}

protocol SearchSceneDelegate: AnyObject {
    /// Focus moved to `pointIndex` (>= 0) with the localized prompt key, or -1 / nil.
    func searchScene(_ scene: SearchSceneController, focusChanged pointIndex: Int, promptKey: String?)
    /// Confirm pressed on an enabled point: G03 runs `SearchInteractDef.script` (Examine).
    func searchScene(_ scene: SearchSceneController, didExamine point: SearchInteractDef)
    /// `WB_ApproachMessage` key changed ("" means hide), DGSearch.cpp:283-301.
    func searchScene(_ scene: SearchSceneController, approachKeyChanged key: String)
    /// The gold-key front-door dialogue trigger fired (`BAR_F_NEXTBATTLE_PHASE000_100` / `_020_000`).
    func searchScene(_ scene: SearchSceneController, didTriggerFrontDoor hasGoldKey: Bool)
    /// The front-door trigger ended while walking (`!bFront && bFrontDoor && bW`, DGSearch.cpp:304):
    /// the original calls `Hush()`; G03 stops the front-door line.
    func searchSceneDidEndFrontDoor(_ scene: SearchSceneController)
    /// Footstep sound request: `Footstep/Footstep_Bar_L|R` or `Footstep/Footstep_Toilet_L|R`.
    func searchScene(_ scene: SearchSceneController, didStep low: Bool, left: Bool)
    /// Walker fell below Z -900 and was put back at (0,0,95) yaw -90.
    func searchScene(_ scene: SearchSceneController, didRespawn pose: SearchPose)
    /// Input guide was dropped after the player first moved (`Drop(Guide)`).
    func searchSceneDidMoveGuide(_ scene: SearchSceneController)
    /// Top-right menu corner short tap (FDGTouch Menu job -> Tab -> `UDGSearchHud::OnBack`, DGSearch.cpp:40).
    /// G03 opens `WB_GameMenu`; default implementation is a no-op so existing conformers keep compiling.
    func searchSceneDidTapMenu(_ scene: SearchSceneController)
}

extension SearchSceneDelegate {
    /// Default no-op: hosts that do not present the pause menu yet can ignore the menu-corner tap.
    func searchSceneDidTapMenu(_ scene: SearchSceneController) {}
}

protocol SearchSceneControlling: AnyObject {
    var delegate: SearchSceneDelegate? { get set }
    var currentFocus: Int { get }
    var currentPromptKey: String? { get }
    var currentApproachKey: String { get }
    var playerPose: SearchPose { get }
    var isPaused: Bool { get }
    var isControlEnabled: Bool { get }
    var isSearchActive: Bool { get }

    /// Spawns the walker in `place` and applies `state` (SearchSetup / WalkerMake).
    func startSearch(place: SearchPlace, state: SearchPropState)
    func stopSearch()
    /// Re-applies FOV/speed/look/special-effect from Settings (called live on changes too).
    func refreshSettings()
    func setPaused(_ paused: Bool)
    func setControlEnabled(_ enabled: Bool)
    func setSpecialEffectEnabled(_ enabled: Bool)
    func setFOV(_ fov: Float)
    func setDof(_ amount: Float)
    func setPropState(_ state: SearchPropState)
    /// Warp by `TagAt` tag (`Lose`, `OP_EnterBar`, `OP_DoorInSide`, `OP_DoorOutSide`, or default spawn).
    func warp(tag: String)
    func warp(to pose: SearchPose)
    func setPlayerLocation(_ x: Float, _ y: Float, _ z: Float)
    func setPlayerRotation(yaw: Float, pitch: Float)
    /// Programmatic confirm on the focused point (equivalent to E / Enter / Space / click).
    func confirmInteract()
    /// Examine a specific point index; only runs when control is enabled.
    func examine(_ pointIndex: Int)
    /// Projects a UE-cm world point to the controller view coordinates (uppermost UI overlay).
    func projectToView(_ ue: SIMD3<Float>) -> CGPoint?
}
