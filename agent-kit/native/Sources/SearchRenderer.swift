import Foundation
import Metal
import MetalKit
import UIKit
import simd

// G02 - Independent search scene renderer.
// Loads the same shipped bar data as the match stage (bar/bar_layout.json, bar_assets.json,
// bar_orig_mats.json, bar/pack/**/*.glb + *.dgt) but renders the Search lighting set:
//   * actors visible in the search sub-level (no Event000 / MainGame light actors)
//   * hidden bottlelight_InstSearch light planes of the search sub-level
//   * lights tagged L.Light_Search_Backup
//   * the three restroom candle PointLights gated by lives/lifeKeep (DGSearch.cpp:183-196)
//   * the walker's own lamp above the player (DGSearch.cpp:49-53)
//   * camera-facing sprites for keys, stand, rabbits and candle flames
//   * blue/pink/gray overlay outline approximation driven by focus + SearchPropState

final class SearchMaterial {
    var name = ""
    var base: MTLTexture?
    var normal: MTLTexture?
    var maps: MTLTexture?
    var emis: MTLTexture?
    var tint = SIMD4<Float>(1, 1, 1, 1)
    var roughOverride: Float = -1
    var metalOverride: Float = -1
    var spec: Float = 1
    var normalScale: Float = 1
    var aoStrength: Float = 1
    var roughBias: Float = 0
    var emissive = SIMD3<Float>(0, 0, 0)
    var emissiveStrength: Float = 0
    var flags: UInt32 = 0
    var noCull = false
    var additive = false
    var unlit = false
    var uvScale = SIMD2<Float>(1, 1)
    var uvOffset = SIMD2<Float>(0, 0)
}

struct SearchDrawable {
    let model: simd_float4x4
    let normalMat: simd_float4x4
    let vb: MTLBuffer
    let vcount: Int
    let ib: MTLBuffer
    let icount: Int
    let mat: SearchMaterial
    let actorName: String
    let meshName: String
    let loc: SIMD3<Float>
}

// MARK: - Sprite texture / flipbook library

final class SearchSpriteLibrary {
    struct SeqFrame {
        let norm: String
        let end: Float
        let rel: String
    }

    private let device: MTLDevice
    private(set) var seq: [String: [SeqFrame]] = [:]
    private var texCache: [String: MTLTexture] = [:]
    private var texFailed = Set<String>()

    init(device: MTLDevice) {
        self.device = device
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("data/Seq.json"),
              let data = try? Data(contentsOf: url),
              let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return }
        for (name, value) in root {
            guard let arr = value as? [Any] else { continue }
            var frames: [SeqFrame] = []
            for e in arr {
                guard let pair = e as? [Any], pair.count >= 2, let p = pair[0] as? String else { continue }
                let leaf = Res.assetName(p)
                let norm = Res.norm(leaf)
                if norm.isEmpty { continue }
                frames.append(SeqFrame(norm: norm, end: barNum(pair[1], 0), rel: "img/" + norm + ".png"))
            }
            if !frames.isEmpty { seq[name] = frames }
        }
    }

    /// Loads a straight-alpha RGBA PNG from the app bundle `img/` folder (same loader as the match stage).
    func texture(rel: String) -> MTLTexture? {
        if let t = texCache[rel] { return t }
        if texFailed.contains(rel) { return nil }
        if let t = BarStageView.loadStraightRGBA(rel: rel, device: device) {
            texCache[rel] = t
            return t
        }
        texFailed.insert(rel)
        return nil
    }

    func directTexture(_ candidates: [String]) -> MTLTexture? {
        for rel in candidates {
            if let t = texture(rel: rel) { return t }
        }
        return nil
    }

    /// Frame at absolute time `t` in a Seq.json flipbook, plus whether `t` passed the last endTime.
    func frame(_ name: String, time t: Float) -> (texture: MTLTexture, ended: Bool)? {
        guard let frames = seq[name], !frames.isEmpty else { return nil }
        var idx = frames.count - 1
        for (i, f) in frames.enumerated() {
            if t <= f.end { idx = i; break }
        }
        let ended = t > (frames.last?.end ?? 0)
        guard let tx = texture(rel: frames[idx].rel) else { return nil }
        return (tx, ended)
    }

    func hasSequence(_ name: String) -> Bool { seq[name] != nil }
    func hasAnyFrame(_ name: String) -> Bool {
        guard let frames = seq[name] else { return false }
        return frames.contains { texture(rel: $0.rel) != nil }
    }
}

// MARK: - Renderer

final class SearchRenderer {
    let device: MTLDevice
    let queue: MTLCommandQueue
    let barDir: URL
    let packDir: URL
    let layout: BarLayoutData
    let assets: BarAssetsData
    let texStore: BarTextureStore
    let spriteLib: SearchSpriteLibrary
    let sampleCount: Int

    // tunables (env-overridable, see init)
    var exposure: Float = 0.03
    var lightScale: Float = 0.05
    var dirScale: Float = 1.0
    var candleScale: Float = 0.004
    var lampGain: Float = 2.5
    var ambient = SIMD3<Float>(0.30, 0.29, 0.36)
    var ambientEnv: Float = 0.35
    var fogColor = SIMD3<Float>(0.04, 0.036, 0.05)
    var fogDensity: Float = 0.0
    var bottleBoost: Float = 20.0
    var wallBoost: Float = 0.3
    var postSaturation: Float = 1.05
    var postContrast: Float = 1.02
    var postVignette: Float = 0.28
    var postGrain: Float = 0.03
    var outlineHint = SIMD3<Float>(0.10, 0.42, 1.0)
    var outlineFocus = SIMD3<Float>(1.0, 0.22, 0.62)
    var outlineGray = SIMD3<Float>(0.55, 0.55, 0.60)
    var outlineHintScale: Float = 1.6
    var outlineFocusScale: Float = 2.2
    var outlineGrayScale: Float = 1.2
    var outlineMirrorScale: Float = 3.0

    private(set) var statusText: String?
    private(set) var loadedActors = 0
    private(set) var drawableCount = 0
    private(set) var missingMeshCount = 0
    private(set) var missingMeshes: [String] = []
    private(set) var missingTextures: [String] = []

    // textures
    private var whiteTex: MTLTexture!
    private var flatNormalTex: MTLTexture!
    private var defaultMapsTex: MTLTexture!
    private var blackTex: MTLTexture!

    // material data
    private var origMats: [String: [String: Any]] = [:]
    private var origByLeaf: [String: [String: Any]] = [:]
    private var metaParams: [String: Any] = [:]
    private var matCache: [String: SearchMaterial] = [:]

    // geometry
    private var meshCache: [String: [BarPrim]] = [:]
    private var meshFailed = Set<String>()
    private var drawables: [SearchDrawable] = []

    // pipelines / states
    private var pSceneOpaque: MTLRenderPipelineState!
    private var pSceneAlpha: MTLRenderPipelineState!
    private var pSceneAdd: MTLRenderPipelineState!
    private var pSpriteAlpha: MTLRenderPipelineState!
    private var pSpriteAdd: MTLRenderPipelineState!
    private var pPost: MTLRenderPipelineState!
    private var depthWrite: MTLDepthStencilState!
    private var depthRead: MTLDepthStencilState!
    private var spriteQuad: BarPrim!

    // per-size targets
    private var targetW = 0
    private var targetH = 0
    private var sceneMSAA: MTLTexture?
    private var sceneResolved: MTLTexture?
    private var sceneDepth: MTLTexture?

    // MARK: init

    init?(device: MTLDevice, barDir: URL, layout: BarLayoutData, assets: BarAssetsData) {
        guard let q = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = q
        self.barDir = barDir
        self.packDir = barDir.appendingPathComponent("pack")
        self.layout = layout
        self.assets = assets
        self.texStore = BarTextureStore(device: device, packDir: barDir.appendingPathComponent("pack"))
        self.spriteLib = SearchSpriteLibrary(device: device)
        self.sampleCount = device.supportsTextureSampleCount(4) ? 4 : 1

        guard let white = Self.solidTexture(device, 255, 255, 255, 255),
              let flatN = Self.solidTexture(device, 128, 128, 255, 255),
              let maps = Self.solidTexture(device, 255, 128, 0, 255),
              let black = Self.solidTexture(device, 0, 0, 0, 255) else { return nil }
        self.whiteTex = white
        self.flatNormalTex = flatN
        self.defaultMapsTex = maps
        self.blackTex = black

        // Optional data tables in bar/ (same files the match renderer reads).
        if let d = try? Data(contentsOf: barDir.appendingPathComponent("bar_orig_mats.json")),
           let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            self.origMats = j["materials"] as? [String: [String: Any]] ?? [:]
            for (k, v) in self.origMats {
                if let leaf = k.split(separator: "/").last.map(String.init) { self.origByLeaf[leaf] = v }
            }
        }
        if let d = try? Data(contentsOf: barDir.appendingPathComponent("bar_material_params.json")),
           let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            self.metaParams = j
        }
        parseEnv()
        guard makePipelines() else { return nil }
        makeDepthStates()
        guard let quad = BarMeshLoader.buildPrim(
            device: device,
            positions: [SIMD3<Float>(-0.5, -0.5, 0), SIMD3<Float>(0.5, -0.5, 0), SIMD3<Float>(0.5, 0.5, 0), SIMD3<Float>(-0.5, 0.5, 0)],
            uvs: [SIMD2<Float>(0, 1), SIMD2<Float>(1, 1), SIMD2<Float>(1, 0), SIMD2<Float>(0, 0)],
            indices: [0, 1, 2, 0, 2, 3],
            slot: nil, noCull: true) else { return nil }
        self.spriteQuad = quad
        buildScene()
        auditAssets()
        dgLog("SearchRenderer: \(statusText ?? "assets ok") actors=\(loadedActors) drawables=\(drawableCount) missingMeshes=\(missingMeshCount) lights=\(layout.lights.count)")
    }

    private func parseEnv() {
        let env = ProcessInfo.processInfo.environment
        func f(_ k: String, _ cur: Float) -> Float { if let s = env[k], let v = Float(s) { return v }; return cur }
        exposure = f("DG_SEARCHEXP", exposure)
        lightScale = f("DG_SEARCHLIGHT", lightScale)
        dirScale = f("DG_SEARCHDIR", dirScale)
        candleScale = f("DG_SEARCHCANDLE", candleScale)
        lampGain = f("DG_SEARCHLAMP", lampGain)
        ambientEnv = f("DG_SEARCHENV", ambientEnv)
        fogDensity = f("DG_SEARCHFOG", fogDensity)
        bottleBoost = f("DG_SEARCHBOTTLE", bottleBoost)
        wallBoost = f("DG_SEARCHWALL", wallBoost)
        postSaturation = f("DG_SEARCHSAT", postSaturation)
        postContrast = f("DG_SEARCHCON", postContrast)
        postVignette = f("DG_SEARCHVIG", postVignette)
        postGrain = f("DG_SEARCHGRAIN", postGrain)
        if let s = env["DG_SEARCHAMB"] {
            let p = s.split(separator: ",").compactMap { Float($0) }
            if p.count >= 3 { ambient = SIMD3<Float>(p[0], p[1], p[2]) }
        }
        if let s = env["DG_SEARCHOUTLINE"] {
            let p = s.split(separator: ",").compactMap { Float($0) }
            if p.count >= 3 {
                outlineHint = SIMD3<Float>(p[0], p[1], p[2])
                outlineFocus = SIMD3<Float>(p[0] + 0.6, max(0, 0.22 * p[1]), max(0, 0.62 * p[2]))
            }
        }
    }

    // MARK: texture / pipeline setup

    private static func solidTexture(_ device: MTLDevice, _ r: UInt8, _ g: UInt8, _ b: UInt8, _ a: UInt8) -> MTLTexture? {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: 1, height: 1, mipmapped: false)
        desc.usage = [.shaderRead]
        desc.storageMode = .shared
        guard let t = device.makeTexture(descriptor: desc) else { return nil }
        let px: [UInt8] = [r, g, b, a]
        px.withUnsafeBytes { raw in
            if let p = raw.baseAddress {
                t.replace(region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0, withBytes: p, bytesPerRow: 4)
            }
        }
        return t
    }

    private func makePipeline(lib: MTLLibrary, vertex: String, fragment: String, colorFormat: MTLPixelFormat,
                              depthFormat: MTLPixelFormat, samples: Int, blend: Int, vertexLayout: Bool) -> MTLRenderPipelineState? {
        guard let vf = lib.makeFunction(name: vertex), let ff = lib.makeFunction(name: fragment) else { return nil }
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = vf
        d.fragmentFunction = ff
        if vertexLayout {
            let vd = MTLVertexDescriptor()
            vd.attributes[0].format = .float3
            vd.attributes[0].offset = 0
            vd.attributes[0].bufferIndex = 0
            vd.attributes[1].format = .float3
            vd.attributes[1].offset = 12
            vd.attributes[1].bufferIndex = 0
            vd.attributes[2].format = .float2
            vd.attributes[2].offset = 24
            vd.attributes[2].bufferIndex = 0
            vd.layouts[0].stride = 32
            vd.layouts[0].stepFunction = .perVertex
            vd.layouts[0].stepRate = 1
            d.vertexDescriptor = vd
        }
        d.colorAttachments[0].pixelFormat = colorFormat
        d.depthAttachmentPixelFormat = depthFormat
        d.rasterSampleCount = samples
        if blend != 0 {
            let ca = d.colorAttachments[0]!
            ca.isBlendingEnabled = true
            ca.rgbBlendOperation = .add
            ca.alphaBlendOperation = .add
            if blend == 1 {
                ca.sourceRGBBlendFactor = .sourceAlpha
                ca.destinationRGBBlendFactor = .oneMinusSourceAlpha
                ca.sourceAlphaBlendFactor = .one
                ca.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            } else {
                ca.sourceRGBBlendFactor = .one
                ca.destinationRGBBlendFactor = .one
                ca.sourceAlphaBlendFactor = .one
                ca.destinationAlphaBlendFactor = .one
            }
        }
        return try? device.makeRenderPipelineState(descriptor: d)
    }

    private func makePipelines() -> Bool {
        guard let lib = try? device.makeLibrary(source: SearchShaders.source, options: nil) else {
            dgLog("SearchRenderer: Metal shader compile failed")
            return false
        }
        guard let scO = makePipeline(lib: lib, vertex: "search_vertex", fragment: "search_fragment", colorFormat: .rgba16Float,
                                     depthFormat: .depth32Float, samples: sampleCount, blend: 0, vertexLayout: true),
              let scA = makePipeline(lib: lib, vertex: "search_vertex", fragment: "search_fragment", colorFormat: .rgba16Float,
                                     depthFormat: .depth32Float, samples: sampleCount, blend: 1, vertexLayout: true),
              let scAdd = makePipeline(lib: lib, vertex: "search_vertex", fragment: "search_fragment", colorFormat: .rgba16Float,
                                       depthFormat: .depth32Float, samples: sampleCount, blend: 2, vertexLayout: true),
              let spA = makePipeline(lib: lib, vertex: "search_sprite_vertex", fragment: "search_sprite_fragment", colorFormat: .rgba16Float,
                                     depthFormat: .depth32Float, samples: sampleCount, blend: 1, vertexLayout: true),
              let spAdd = makePipeline(lib: lib, vertex: "search_sprite_vertex", fragment: "search_sprite_fragment", colorFormat: .rgba16Float,
                                       depthFormat: .depth32Float, samples: sampleCount, blend: 2, vertexLayout: true),
              let pp = makePipeline(lib: lib, vertex: "search_post_vertex", fragment: "search_post_fragment", colorFormat: .bgra8Unorm,
                                    depthFormat: .invalid, samples: 1, blend: 0, vertexLayout: false) else {
            dgLog("SearchRenderer: pipeline creation failed")
            return false
        }
        pSceneOpaque = scO
        pSceneAlpha = scA
        pSceneAdd = scAdd
        pSpriteAlpha = spA
        pSpriteAdd = spAdd
        pPost = pp
        return true
    }

    private func makeDepthStates() {
        let dw = MTLDepthStencilDescriptor()
        dw.depthCompareFunction = .less
        dw.isDepthWriteEnabled = true
        depthWrite = device.makeDepthStencilState(descriptor: dw)
        let dr = MTLDepthStencilDescriptor()
        dr.depthCompareFunction = .lessEqual
        dr.isDepthWriteEnabled = false
        depthRead = device.makeDepthStencilState(descriptor: dr)
    }

    // MARK: materials

    private func vec3Any(_ v: Any?, _ def: SIMD3<Float>) -> SIMD3<Float> {
        guard let a = v as? [Any], a.count >= 3 else { return def }
        return SIMD3<Float>(barNum(a[0]), barNum(a[1]), barNum(a[2]))
    }

    private func loadTex(_ file: String) -> MTLTexture? {
        if let t = texStore.texture(file) { return t }
        if !missingTextures.contains(file) { missingTextures.append(file) }
        return nil
    }

    private func applyOrigMaterial(_ m: SearchMaterial, _ def: [String: Any]) {
        if let tex = def["tex"] as? [String: Any] {
            if let f = tex["Base"] as? String, let t = loadTex(f) { m.base = t }
            if let f = tex["Normal"] as? String, let t = loadTex(f) { m.normal = t }
            if let f = tex["Maps"] as? String, let t = loadTex(f) { m.maps = t }
            if let f = tex["Emissive"] as? String, let t = loadTex(f) { m.emis = t }
        }
        if let b = def["baseSRGB"] as? Bool, b { m.flags |= 1 }
        if let a = def["tint"] as? [Any], a.count >= 3 {
            let al = a.count > 3 ? barNum(a[3], 1) : 1
            m.tint = SIMD4<Float>(barNum(a[0], 1), barNum(a[1], 1), barNum(a[2], 1), al)
        }
        if let v = def["roughness"] { m.roughOverride = barNum(v, -1) }
        if let v = def["metallic"] { m.metalOverride = barNum(v, -1) }
        if let v = def["specular"] { m.spec = barNum(v, 1) }
        if let v = def["normalScale"] { m.normalScale = barNum(v, 1) }
        if let v = def["ao"] { m.aoStrength = barNum(v, 1) }
        if let v = def["roughBias"] { m.roughBias = barNum(v, 0) }
        if let e = def["emissive"] as? [Any], e.count >= 3 {
            m.emissive = SIMD3<Float>(barNum(e[0]), barNum(e[1]), barNum(e[2]))
            m.emissiveStrength = barNum(def["emissiveStrength"], 1)
        }
        if let b = def["unlit"] as? Bool, b { m.unlit = true }
        if let b = def["additive"] as? Bool, b { m.additive = true }
        if let b = def["noCull"] as? Bool, b { m.noCull = true }
        if let b = def["intensity"] {
            let inten = barNum(b, 1)
            if m.unlit {
                m.tint = SIMD4<Float>(m.tint.x * inten, m.tint.y * inten, m.tint.z * inten, m.tint.w)
            } else {
                m.emissiveStrength = inten
            }
        }
        if m.unlit {
            m.flags |= 4
            if m.base == nil {
                m.base = whiteTex
                m.flags &= ~1
            }
        } else if m.base == nil {
            // solid-tint original materials (no shipped texture): neutral base so tint shows
            m.base = whiteTex
            m.flags &= ~1
        }
        if m.additive {
            m.flags |= 2
            if m.emissiveStrength <= 0 { m.emissiveStrength = 1 }
        }
        if m.noCull { m.flags |= 16 }
        if m.unlit {
            let leaf = m.name.split(separator: "/").last.map(String.init) ?? m.name
            // WallGlow light panels of the search sub-level (bottlelight_InstSearch).
            if leaf.hasPrefix("bottlelight_Inst") {
                m.noCull = true
                m.flags |= 16
                m.base = whiteTex
                m.flags &= ~1
                m.tint = SIMD4<Float>(68.330666 * wallBoost, 16.63703 * wallBoost, 43.608406 * wallBoost, 0.46087)
            }
        }
    }

    private static let effectDefaults: [String: [String: Any]] = [
        "MI_SPECIALART_000": ["unlit": true, "baseColor": [0.30, 0.26, 0.32], "intensity": 1.0],
        "MI_SPECIALART_010": ["unlit": true, "baseColor": [0.30, 0.26, 0.32], "intensity": 1.0],
        "MI_SPECIALART_020": ["unlit": true, "baseColor": [0.30, 0.26, 0.32], "intensity": 1.0],
        "Black": ["unlit": true, "baseColor": [0.002, 0.002, 0.002], "intensity": 1.0],
        "M_DG_Eye": ["unlit": true, "baseColor": [0.55, 0.62, 0.70], "intensity": 1.0],
        "MI_Ice": ["baseColor": [0.55, 0.65, 0.72], "roughness": 0.08, "metallic": 0.0]
    ]

    private func defaultMaterial() -> SearchMaterial {
        let m = SearchMaterial()
        m.name = "<default>"
        m.tint = SIMD4<Float>(0.35, 0.35, 0.35, 1)
        m.base = whiteTex
        return m
    }

    private func resolveMaterial(_ path: String?) -> SearchMaterial {
        guard let p = path, !p.isEmpty else { return defaultMaterial() }
        if let m = matCache[p] { return m }
        let leaf = p.split(separator: "/").last.map(String.init) ?? p
        let m = SearchMaterial()
        m.name = p

        // 1. Original material packages first (authoritative, same rule as BarRenderer).
        if let def = origMats[p] ?? origByLeaf[leaf] {
            applyOrigMaterial(m, def)
            matCache[p] = m
            return m
        }

        // Blank canvas used by HiddenPaintingSourceMaterials for unearned paintings
        // (DGSearch.cpp:217-228). Not shipped in orig/assets, so it is defined as a black unlit material.
        if leaf == "MI_SPECIALART_Blank" {
            m.unlit = true
            m.additive = false
            m.noCull = false
            m.base = whiteTex
            m.tint = SIMD4<Float>(0.012, 0.011, 0.015, 1)
            m.emissiveStrength = 0
            m.flags = 4
            matCache[p] = m
            return m
        }

        // 2. Asset fallback map.
        var assetKey: String? = nil
        if assets.materials[p] != nil { assetKey = p }
        else if let byLeaf = assets.byLeaf[leaf] ?? assets.byLeaf[leaf.lowercased()] { assetKey = byLeaf }
        if assetKey == nil, let fb = assets.fallback[p] { assetKey = fb }
        if assetKey == nil, let fb = assets.fallback[leaf] { assetKey = fb }
        if let fb = assetKey, assets.materials[fb] == nil {
            if let byLeaf = assets.byLeaf[fb.split(separator: "/").last.map(String.init) ?? fb] { assetKey = byLeaf }
        }

        let params = (metaParams[p] as? [String: Any]) ?? (metaParams[leaf] as? [String: Any]) ?? [:]
        let defaults = SearchRenderer.effectDefaults[leaf] ?? [:]
        let hasParams = !params.isEmpty
        let table: [String: Any] = hasParams ? params : defaults

        if let key = assetKey, let def = assets.materials[key] {
            if let t = def.tex["Base"], let tx = loadTex(t.file) {
                m.base = tx
                if t.srgb { m.flags |= 1 }
            }
            if let t = def.tex["Normal"], let tx = loadTex(t.file) { m.normal = tx }
            if let t = def.tex["Maps"], let tx = loadTex(t.file) { m.maps = tx }
            if let t = def.tex["Shine"], let tx = loadTex(t.file) { m.emis = tx }
        }

        if let c = table["baseColor"] { m.tint = SIMD4<Float>(vec3Any(c, SIMD3<Float>(1, 1, 1)), m.tint.w) }
        if let a = table["opacity"] { m.tint.w = barNum(a, 1) }
        if let r = table["roughness"] { m.roughOverride = barNum(r, -1) }
        if let mt = table["metallic"] { m.metalOverride = barNum(mt, -1) }
        if let s = table["specular"] { m.spec = barNum(s, 1) }
        if let ns = table["normalScale"] { m.normalScale = barNum(ns, 1) }
        if let ao = table["ao"] { m.aoStrength = barNum(ao, 1) }
        if let rb = table["roughBias"] { m.roughBias = barNum(rb, 0) }
        if let e = table["emissive"] {
            m.emissive = vec3Any(e, .zero)
            m.emissiveStrength = barNum(table["emissiveStrength"], 1)
        }
        if let b = table["unlit"] as? Bool, b { m.unlit = true }
        if let b = table["additive"] as? Bool, b { m.additive = true }
        if let b = table["noCull"] as? Bool, b { m.noCull = true }
        if let b = table["intensity"] {
            let inten = barNum(b, 1)
            if m.unlit {
                m.tint = SIMD4<Float>(m.tint.x * inten, m.tint.y * inten, m.tint.z * inten, m.tint.w)
            } else {
                m.emissiveStrength = inten
            }
        }
        if m.unlit {
            m.flags |= 4
            if m.base == nil {
                m.base = whiteTex
                m.flags &= ~1
            }
        }
        if m.additive {
            m.flags |= 2
            if m.emissiveStrength <= 0 { m.emissiveStrength = 1 }
        }
        if m.noCull { m.flags |= 16 }

        if let tx = params["textures"] as? [String: Any] {
            if let f = tx["Base"] as? String, let t = loadTex(f) {
                m.base = t
                m.flags |= 1
            }
            if let f = tx["Normal"] as? String, let t = loadTex(f) { m.normal = t }
            if let f = tx["Maps"] as? String, let t = loadTex(f) { m.maps = t }
            if let f = tx["Shine"] as? String, let t = loadTex(f) { m.emis = t }
        }
        if let srgb = params["baseSRGB"] as? Bool {
            if srgb { m.flags |= 1 } else { m.flags &= ~1 }
        }

        // bottlelight_Inst* unlit light plane handling (same rule as BarRenderer for the match stage).
        if m.unlit && leaf.hasPrefix("bottlelight_Inst") {
            m.noCull = true
            m.flags |= 16 | 4
            m.base = whiteTex
            m.flags &= ~1
            m.tint = SIMD4<Float>(68.330666 * wallBoost, 16.63703 * wallBoost, 43.608406 * wallBoost, 0.46087)
        }
        // Bottle-card materials: two-sided unlit textured quads.
        if (leaf.hasPrefix("MIS_T_") || leaf.hasPrefix("MI_T_")) && m.base != nil {
            m.unlit = true
            m.additive = false
            m.noCull = true
            m.flags |= 4 | 16
            m.flags &= ~2
            m.tint = SIMD4<Float>(bottleBoost, bottleBoost, bottleBoost, 1.0)
            m.emissiveStrength = 1.0
        }
        matCache[p] = m
        return m
    }

    // MARK: geometry

    private func mesh(_ path: String) -> [BarPrim]? {
        if let m = meshCache[path] { return m }
        if meshFailed.contains(path) { return nil }
        let name = path.split(separator: "/").last.map(String.init) ?? path
        var prims: [BarPrim]? = nil
        if path.hasPrefix("/Engine/") {
            prims = BarMeshLoader.basicShape(name, device: device)?.prims
        } else {
            let rel = String(path.drop(while: { $0 == "/" })) + ".glb"
            prims = BarMeshLoader.loadGLB(packDir.appendingPathComponent(rel), device: device)?.prims
        }
        if let p = prims, !p.isEmpty {
            meshCache[path] = p
            return p
        }
        meshFailed.insert(path)
        return nil
    }

    private func buildScene() {
        for a in layout.actors {
            let hasInstSearch = a.mats.contains { (($0 ?? "") as NSString).lastPathComponent.contains("bottlelight_InstSearch") }
            let blockedTag = a.tags.contains { $0.contains("Light_MainGame") || $0.contains("Light_Event000") }
            if blockedTag && !hasInstSearch { continue }
            if a.hidden && !hasInstSearch { continue }
            if a.mats.contains(where: { ($0 ?? "").contains("DeckSmoke") }) { continue }
            guard let prims = mesh(a.mesh) else {
                missingMeshCount += 1
                if !missingMeshes.contains(a.meshName) { missingMeshes.append(a.meshName) }
                continue
            }
            let model = ueModelMatrix(loc: a.loc, rot: a.rot, scale: a.scale)
            let nrm = normalMatrix(model)
            loadedActors += 1
            for (pi, prim) in prims.enumerated() {
                let slotIndex = prim.slotIdx ?? pi
                var mp: String? = nil
                if slotIndex < a.mats.count, let s = a.mats[slotIndex], !s.isEmpty { mp = s }
                if mp == nil, pi < a.mats.count, let s = a.mats[pi], !s.isEmpty { mp = s }
                if mp == nil, let first = a.mats.first(where: { ($0 ?? "").isEmpty == false }) { mp = first }
                if mp == nil, let slot = prim.slotMat, !slot.isEmpty {
                    if let hit = a.mats.first(where: { (($0 ?? "") as NSString).lastPathComponent == slot }) { mp = hit }
                }
                let mat = resolveMaterial(mp)
                drawables.append(SearchDrawable(model: model, normalMat: nrm, vb: prim.vb, vcount: prim.vcount,
                                                ib: prim.ib, icount: prim.icount, mat: mat,
                                                actorName: a.name, meshName: a.meshName, loc: a.loc))
                drawableCount += 1
            }
        }
    }

    private func auditAssets() {
        var lines: [String] = []
        if drawableCount == 0 {
            lines.append("Search 3D scene has no geometry: bundle bar/bar_layout.json + bar/pack missing/empty (missing meshes: \(missingMeshCount)).")
        } else if missingMeshCount > 0 {
            let sample = missingMeshes.prefix(4).joined(separator: ", ")
            lines.append("Search 3D: \(missingMeshCount) actor meshes missing from bar/pack (\(sample)\(missingMeshes.count > 4 ? ", …" : "")).")
        }
        if !missingTextures.isEmpty {
            let sample = missingTextures.prefix(3).joined(separator: ", ")
            lines.append("Search 3D: \(missingTextures.count) material textures missing (\(sample)\(missingTextures.count > 3 ? ", …" : "")).")
        }
        // World sprite art that is expected by DGSearch.cpp; report what is not staged in the bundle.
        // Same candidate lists as SearchSprites.build: an entry is only missing when neither the original
        // art nor its staged fallback icon resolves in img/.
        var spriteMissing: [String] = []
        if spriteLib.directTexture(["img/t_key_i_00_silverkey.png", "img/gui_item_key_silver_kari.png"]) == nil { spriteMissing.append("T_KEY_I_00_SilverKey") }
        if spriteLib.directTexture(["img/t_key_i_01_goldkey.png", "img/gui_item_key_gold_kari.png"]) == nil { spriteMissing.append("T_KEY_I_01_GoldKey") }
        if spriteLib.directTexture(["img/t_key_i_02_goddesskey.png", "img/gui_item_key_famroom_kari.png"]) == nil { spriteMissing.append("T_KEY_I_02_GoddessKey") }
        if spriteLib.directTexture(["img/t_fam_stand1_i_typea.png", "img/t_fam_stand2_i_typea.png"]) == nil { spriteMissing.append("T_FAM_STAND*_I_TYPEA") }
        if spriteLib.directTexture(["img/gui_item_340pxsq_stuffedanimal.png"]) == nil { spriteMissing.append("GUI_Item_340pxSQ_StuffedAnimal") }
        for name in ["PF_FIRE_A_TYPEA_LOOP", "PF_FIRE_A_TYPEB_LOOP1", "PF_FIRE_A_TYPEB_OUT"] {
            if !spriteLib.hasAnyFrame(name) { spriteMissing.append(name) }
        }
        if !spriteMissing.isEmpty {
            lines.append("Search sprites missing in img/: \(spriteMissing.joined(separator: ", ")).")
        }
        statusText = lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    // MARK: lights

    private func makeLights(state: SearchPropState, actorUE: SIMD3<Float>, lowMode: Bool) -> [SearchLightU] {
        var out: [SearchLightU] = []
        for l in layout.lights {
            if out.count >= 31 { break }
            guard l.tags.contains(where: { $0.contains("Light_Search_Backup") }) else { continue }
            guard l.intensity > 0 else { continue }
            let pos = ueToGltfPoint(l.loc)
            let q = ueQuatFromRotator(l.rot)
            let fwUE = q.act(SIMD3<Float>(1, 0, 0))
            let fl = simd_length(SIMD3<Float>(fwUE.x, fwUE.z, fwUE.y))
            let fw = fl > 1e-5 ? SIMD3<Float>(fwUE.x, fwUE.z, fwUE.y) / fl : SIMD3<Float>(0, -1, 0)
            let col = l.color
            var u = SearchLightU()
            switch l.kind {
            case "directionallight":
                u.pos = SIMD4<Float>(pos.x, pos.y, pos.z, 0)
                u.dir = SIMD4<Float>(fw.x, fw.y, fw.z, 0)
                u.color = SIMD4<Float>(col.x, col.y, col.z, l.intensity * dirScale)
                u.spot = SIMD4<Float>(0, 0, 1, 0)
            case "pointlight":
                u.pos = SIMD4<Float>(pos.x, pos.y, pos.z, 1)
                u.dir = SIMD4<Float>(0, 0, 0, max((l.attenuation ?? 500) * 0.01, 0.05))
                u.color = SIMD4<Float>(col.x, col.y, col.z, l.intensity * lightScale)
                u.spot = SIMD4<Float>(0, 0, 1, 0) // Candelas: inverse-square
            default: // spotlight
                let outer = (l.outerCone ?? 44) * Float.pi / 180
                let inner = min(l.innerCone ?? 10, l.outerCone ?? 44) * Float.pi / 180
                let invSq: Float = (l.inverseSquared ?? true) ? 1 : 0
                u.pos = SIMD4<Float>(pos.x, pos.y, pos.z, 2)
                u.dir = SIMD4<Float>(fw.x, fw.y, fw.z, max((l.attenuation ?? 1000) * 0.01, 0.1))
                u.color = SIMD4<Float>(col.x, col.y, col.z, l.intensity * lightScale)
                u.spot = SIMD4<Float>(cos(outer), cos(inner), invSq, 0)
            }
            out.append(u)
        }
        // Restroom candle lights PointLight_0..2 (blue, unitless intensity 500, radius 100 cm).
        // Visibility: Mode == Search && (Line[I] <= G.lives || Line[I] == LifeKeep).
        let candleLocs: [SIMD3<Float>] = [
            SIMD3<Float>(-1292.7, -682.7, -416.5), SIMD3<Float>(-1308.2, -707.2, -415.5), SIMD3<Float>(-1300.5, -694.8, -412.1)
        ]
        let candleCol = SIMD3<Float>(25.0 / 255.0, 169.0 / 255.0, 224.0 / 255.0)
        for j in 0..<3 {
            let line = SearchSprites.candleLine[j]
            if !(line <= state.lives || line == state.lifeKeep) { continue }
            let p = ueToGltfPoint(candleLocs[j])
            var u = SearchLightU()
            u.pos = SIMD4<Float>(p.x, p.y, p.z, 1)
            u.dir = SIMD4<Float>(0, 0, 0, 1.0)
            u.color = SIMD4<Float>(candleCol.x, candleCol.y, candleCol.z, 500.0 * candleScale)
            u.spot = SIMD4<Float>(0, 0, 0, 0)
            out.append(u)
        }
        // Walker lamp: intensity 1.4 (brighter than original as asked), radius 2200, colour (1,.62,.78),
        // 100 cm above the actor. SearchSetup keeps the original 1 / 900 for the opening and the loss walk.
        let opening = !state.searchWin || lowMode
        let lampIntensity = opening ? (1.4 / 1.4) * lampGain : 1.4 * lampGain
        let lampRange: Float = opening ? 9.0 : 22.0
        let lp = ueToGltfPoint(SIMD3<Float>(actorUE.x, actorUE.y, actorUE.z + 100))
        var lu = SearchLightU()
        lu.pos = SIMD4<Float>(lp.x, lp.y, lp.z, 1)
        lu.dir = SIMD4<Float>(0, 0, 0, lampRange)
        lu.color = SIMD4<Float>(1.0, 0.62, 0.78, lampIntensity)
        lu.spot = SIMD4<Float>(0, 0, 0, 0)
        out.append(lu)
        return out
    }

    // MARK: targets

    private func ensureTargets(_ w: Int, _ h: Int) {
        if targetW == w && targetH == h && sceneResolved != nil && sceneDepth != nil { return }
        targetW = w
        targetH = h
        let resDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: false)
        resDesc.usage = [.renderTarget, .shaderRead]
        resDesc.storageMode = .private
        sceneResolved = device.makeTexture(descriptor: resDesc)
        let multi = sampleCount > 1
        if multi {
            let msDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: w, height: h, mipmapped: false)
            msDesc.textureType = .type2DMultisample
            msDesc.sampleCount = sampleCount
            msDesc.usage = [.renderTarget]
            msDesc.storageMode = .private
            sceneMSAA = device.makeTexture(descriptor: msDesc)
        } else {
            sceneMSAA = sceneResolved
        }
        let dDesc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: w, height: h, mipmapped: false)
        if multi {
            dDesc.textureType = .type2DMultisample
            dDesc.sampleCount = sampleCount
        }
        dDesc.usage = [.renderTarget]
        dDesc.storageMode = .private
        sceneDepth = device.makeTexture(descriptor: dDesc)
    }

    // MARK: draw helpers

    private func objectUniform(mat: SearchMaterial, additiveDraw: Bool, outline: Bool = false) -> SearchObjectU {
        var obj = SearchObjectU()
        obj.tint = mat.tint
        obj.params0 = SIMD4<Float>(mat.roughOverride, mat.metalOverride, mat.spec, mat.emissiveStrength)
        obj.params1 = SIMD4<Float>(mat.normalScale, mat.aoStrength, mat.roughBias, Float(mat.flags))
        obj.emissiveColor = SIMD4<Float>(mat.emissive.x, mat.emissive.y, mat.emissive.z, 0)
        obj.uv = SIMD4<Float>(mat.uvScale.x, mat.uvScale.y, mat.uvOffset.x, mat.uvOffset.y)
        if additiveDraw && !outline {
            // additive unlit materials carry their brightness in emissiveStrength (same fold as BarRenderer)
            let k = mat.emissiveStrength > 0 ? mat.emissiveStrength : 1
            obj.tint = SIMD4<Float>(mat.tint.x * k, mat.tint.y * k, mat.tint.z * k, mat.tint.w)
        }
        return obj
    }

    private func drawPrim(_ enc: MTLRenderCommandEncoder, model: simd_float4x4, normalMat: simd_float4x4,
                          vb: MTLBuffer, icount: Int, ib: MTLBuffer, mat: SearchMaterial,
                          pipeline: MTLRenderPipelineState, depth: MTLDepthStencilState, additiveDraw: Bool, cullNone: Bool) {
        var obj = objectUniform(mat: mat, additiveDraw: additiveDraw)
        obj.model = model
        obj.normalMat = normalMat
        enc.setRenderPipelineState(pipeline)
        enc.setDepthStencilState(depth)
        enc.setCullMode((cullNone || mat.noCull) ? .none : .back)
        enc.setFrontFacing(.counterClockwise)
        enc.setVertexBytes(&obj, length: MemoryLayout<SearchObjectU>.stride, index: 2)
        enc.setFragmentBytes(&obj, length: MemoryLayout<SearchObjectU>.stride, index: 1)
        let baseTex: MTLTexture = mat.base ?? (mat.unlit ? whiteTex : blackTex)
        enc.setFragmentTexture(baseTex, index: 0)
        enc.setFragmentTexture(mat.normal ?? flatNormalTex, index: 1)
        enc.setFragmentTexture(mat.maps ?? defaultMapsTex, index: 2)
        enc.setFragmentTexture(mat.emis ?? whiteTex, index: 3)
        enc.setVertexBuffer(vb, offset: 0, index: 0)
        enc.drawIndexedPrimitives(type: .triangle, indexCount: icount, indexType: .uint32, indexBuffer: ib, indexBufferOffset: 0)
    }

    private func outlineTargets(_ hl: SearchOutline.Highlight) -> [SearchDrawable] {
        var bestName: String? = nil
        var bestD: Float = 12
        for d in drawables where d.meshName == hl.mesh {
            let dd = simd_distance(d.loc, hl.at)
            if dd < bestD {
                bestD = dd
                bestName = d.actorName
            }
        }
        guard let bn = bestName else { return [] }
        return drawables.filter { $0.actorName == bn }
    }

    private func outlineColor(_ hl: SearchOutline.Highlight) -> (SIMD3<Float>, Float) {
        var col: SIMD3<Float>
        var inten: Float
        if hl.gray {
            col = outlineGray
            inten = hl.focused ? outlineGrayScale * 1.4 : outlineGrayScale
        } else if hl.focused {
            col = outlineFocus
            inten = outlineFocusScale
        } else {
            col = outlineHint
            inten = outlineHintScale
        }
        if hl.spot == SearchSpot.mirror { inten *= outlineMirrorScale }
        return (col, inten)
    }

    private func spriteTexture(_ spec: SearchSpriteSpec, time: Float) -> MTLTexture? {
        if let seqName = spec.sequence {
            let t = spec.sequenceTime ?? time
            guard let fr = spriteLib.frame(seqName, time: t) else { return nil }
            if spec.sequenceTime != nil && fr.ended { return nil }
            return fr.texture
        }
        return spriteLib.directTexture(spec.textures)
    }

    // MARK: draw

    func draw(request: SearchRenderRequest, drawable: CAMetalDrawable, drawableSize: CGSize) {
        let w = Int(drawableSize.width), h = Int(drawableSize.height)
        guard w > 0, h > 0 else { return }
        ensureTargets(w, h)
        guard let resolved = sceneResolved, let msaaOrResolved = sceneMSAA, let depthTex = sceneDepth,
              let cb = queue.makeCommandBuffer() else { return }

        let aspect = Float(w) / Float(h)
        let cam = SearchCamera.viewProj(actor: request.actor, yaw: request.yaw, pitch: request.pitch,
                                        lowMode: request.lowMode, fovX: request.fov, aspect: aspect)
        let lights = makeLights(state: request.state, actorUE: request.actor, lowMode: request.lowMode)

        var frame = SearchFrameU()
        frame.viewProj = cam.vp
        frame.cameraPos = SIMD4<Float>(cam.eye.x, cam.eye.y, cam.eye.z, exposure)
        frame.fog = SIMD4<Float>(fogColor.x, fogColor.y, fogColor.z, fogDensity)
        frame.ambient = SIMD4<Float>(ambient.x, ambient.y, ambient.z, ambientEnv)
        frame.misc = SIMD4<Float>(request.time, Float(max(lights.count, 1)), request.specialEffects ? 1 : 0, 0)

        // ---- scene pass (MSAA resolve to rgba16Float)
        let rpd = MTLRenderPassDescriptor()
        let multi = sampleCount > 1
        rpd.colorAttachments[0].texture = multi ? msaaOrResolved : resolved
        rpd.colorAttachments[0].resolveTexture = multi ? resolved : nil
        rpd.colorAttachments[0].loadAction = .clear
        rpd.colorAttachments[0].storeAction = multi ? .multisampleResolve : .store
        rpd.colorAttachments[0].clearColor = MTLClearColor(red: 0.012, green: 0.011, blue: 0.016, alpha: 1)
        rpd.depthAttachment.texture = depthTex
        rpd.depthAttachment.loadAction = .clear
        rpd.depthAttachment.storeAction = .dontCare
        rpd.depthAttachment.clearDepth = 1.0
        guard let enc = cb.makeRenderCommandEncoder(descriptor: rpd) else { return }

        enc.setVertexBytes(&frame, length: MemoryLayout<SearchFrameU>.stride, index: 1)
        enc.setFragmentBytes(&frame, length: MemoryLayout<SearchFrameU>.stride, index: 0)
        var lightArr = lights
        if lightArr.isEmpty { lightArr = [SearchLightU()] }
        lightArr.withUnsafeBytes { raw in
            if let p = raw.baseAddress {
                enc.setFragmentBytes(p, length: MemoryLayout<SearchLightU>.stride * lightArr.count, index: 2)
            }
        }

        // opaque list: lit materials and unlit opaque ones; alpha/additive unlit go to later passes
        for d in drawables {
            let isAdd = d.mat.additive
            let isAlpha = !isAdd && d.mat.unlit && d.mat.tint.w < 0.999
            if isAdd || isAlpha { continue }
            drawPrim(enc, model: d.model, normalMat: d.normalMat, vb: d.vb, icount: d.icount, ib: d.ib,
                     mat: d.mat, pipeline: pSceneOpaque, depth: depthWrite, additiveDraw: false, cullNone: false)
        }
        for d in drawables {
            let isAdd = d.mat.additive
            let isAlpha = !isAdd && d.mat.unlit && d.mat.tint.w < 0.999
            if !isAlpha { continue }
            drawPrim(enc, model: d.model, normalMat: d.normalMat, vb: d.vb, icount: d.icount, ib: d.ib,
                     mat: d.mat, pipeline: pSceneAlpha, depth: depthRead, additiveDraw: false, cullNone: false)
        }
        for d in drawables where d.mat.additive {
            drawPrim(enc, model: d.model, normalMat: d.normalMat, vb: d.vb, icount: d.icount, ib: d.ib,
                     mat: d.mat, pipeline: pSceneAdd, depth: depthRead, additiveDraw: true, cullNone: false)
        }

        // ---- outline overlays: blue hint / pink focus / gray, additive fresnel rim
        // Outlines() is gated by `!IsValid(Soul)` (DGSearch.cpp:234): hide them while a soul is captured.
        let highlights = request.state.soulCapturing
            ? []
            : SearchOutline.highlights(focus: request.focus, state: request.state, points: SearchPoints.all)
        if !highlights.isEmpty {
            let om = SearchMaterial()
            om.name = "<outline>"
            om.base = whiteTex
            for hl in highlights {
                let targets = outlineTargets(hl)
                if targets.isEmpty { continue }
                let (col, inten) = outlineColor(hl)
                om.tint = SIMD4<Float>(col.x, col.y, col.z, inten)
                om.flags = SearchMatFlags.outlineRim | SearchMatFlags.additive | SearchMatFlags.noCull
                om.additive = true
                om.noCull = true
                om.unlit = false
                om.emissiveStrength = 1.0
                for d in targets {
                    drawPrim(enc, model: d.model, normalMat: d.normalMat, vb: d.vb, icount: d.icount, ib: d.ib,
                             mat: om, pipeline: pSceneAdd, depth: depthRead, additiveDraw: false, cullNone: true)
                }
            }
        }

        // ---- sprites (camera-facing billboards)
        let deg = Float.pi / 180
        let cy = cos(request.yaw * deg), sy = sin(request.yaw * deg)
        let cp = cos(request.pitch * deg), sp = sin(request.pitch * deg)
        let fwdUE = SIMD3<Float>(cp * cy, cp * sy, sp)
        let fwd = simd_normalize(SIMD3<Float>(fwdUE.x, fwdUE.z, fwdUE.y))
        let right = simd_normalize(simd_cross(fwd, SIMD3<Float>(0, 1, 0)))
        let up = simd_cross(right, fwd)
        let specs = SearchSprites.build(state: request.state, points: SearchPoints.all, keyScales: request.keyScales)
        for spec in specs {
            guard let tex = spriteTexture(spec, time: request.time) else { continue }
            let center = ueToGltfPoint(spec.at)
            let wv = spec.width * 0.01
            let hv = spec.height * 0.01
            var r = right * wv
            var u = up * hv
            if abs(spec.tilt) > 1e-4 {
                let a = spec.tilt * deg
                let cs = cos(a), sn = sin(a)
                let r2 = r * cs + u * sn
                let u2 = u * cs - r * sn
                r = r2
                u = u2
            }
            let model = simd_float4x4(columns: (
                SIMD4<Float>(r.x, r.y, r.z, 0),
                SIMD4<Float>(u.x, u.y, u.z, 0),
                SIMD4<Float>(fwd.x * 0.01, fwd.y * 0.01, fwd.z * 0.01, 0),
                SIMD4<Float>(center.x, center.y, center.z, 1)
            ))
            var su = SearchSpriteU()
            su.model = model
            su.tint = spec.tint
            su.flags = SIMD4<Float>(spec.additive ? 1 : 0, spec.srgb ? 1 : 0, 0, 0)
            enc.setRenderPipelineState(spec.additive ? pSpriteAdd : pSpriteAlpha)
            enc.setDepthStencilState(depthRead)
            enc.setCullMode(.none)
            enc.setFrontFacing(.counterClockwise)
            // vertex buffer 0 belongs to the VIn attribute stream (vertex descriptor)
            enc.setVertexBytes(&frame, length: MemoryLayout<SearchFrameU>.stride, index: 1)
            enc.setVertexBytes(&su, length: MemoryLayout<SearchSpriteU>.stride, index: 2)
            enc.setFragmentBytes(&frame, length: MemoryLayout<SearchFrameU>.stride, index: 0)
            enc.setFragmentBytes(&su, length: MemoryLayout<SearchSpriteU>.stride, index: 1)
            enc.setFragmentTexture(tex, index: 0)
            enc.setVertexBuffer(spriteQuad.vb, offset: 0, index: 0)
            enc.drawIndexedPrimitives(type: .triangle, indexCount: spriteQuad.icount, indexType: .uint32,
                                      indexBuffer: spriteQuad.ib, indexBufferOffset: 0)
        }
        enc.endEncoding()

        // ---- post pass (tonemap + gated effects) to the drawable
        let ppd = MTLRenderPassDescriptor()
        ppd.colorAttachments[0].texture = drawable.texture
        ppd.colorAttachments[0].loadAction = .dontCare
        ppd.colorAttachments[0].storeAction = .store
        guard let pe = cb.makeRenderCommandEncoder(descriptor: ppd) else {
            cb.commit()
            return
        }
        pe.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(w), height: Double(h), znear: 0, zfar: 1))
        pe.setRenderPipelineState(pPost)
        pe.setFragmentTexture(resolved, index: 0)
        var postU = SearchPostU()
        let fx = request.specialEffects
        postU.p0 = SIMD4<Float>(postSaturation, postContrast, fx ? postVignette : 0, fx ? postGrain : 0)
        postU.p1 = SIMD4<Float>(request.time, fx ? request.dof : 0, 0, 0)
        pe.setFragmentBytes(&postU, length: MemoryLayout<SearchPostU>.stride, index: 0)
        pe.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        pe.endEncoding()

        cb.present(drawable)
        cb.commit()
    }
}

// MARK: - Factory / bundle discovery

extension SearchRenderer {
    /// Bundle search bar directory. `DG_SEARCH_BARDIR` overrides it for Mac/dev testing.
    static func barDirectory() -> URL? {
        let env = ProcessInfo.processInfo.environment
        if let p = env["DG_SEARCH_BARDIR"], !p.isEmpty {
            let u = URL(fileURLWithPath: p)
            if FileManager.default.fileExists(atPath: u.appendingPathComponent("bar_layout.json").path) { return u }
        }
        guard let res = Bundle.main.resourceURL else { return nil }
        return res.appendingPathComponent("bar")
    }

    static func make(device: MTLDevice) -> SearchRenderer? {
        guard let barDir = barDirectory() else { return nil }
        guard let layout = BarLayoutData.load(from: barDir) else { return nil }
        guard let assets = BarAssetsData.load(from: barDir) else { return nil }
        return SearchRenderer(device: device, barDir: barDir, layout: layout, assets: assets)
    }
}
