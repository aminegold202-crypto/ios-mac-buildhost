import UIKit
import simd

// MARK: - Walkability grid (bar_walk.json baked from the bar GLB meshes, 5 cm cells)

final class WalkGrid {
    let x0: Float
    let y0: Float
    let cell: Float
    let cols: Int
    let rows: Int
    private let bits: [UInt8]

    init?(x0: Float, y0: Float, cell: Float, cols: Int, rows: Int, freeB64: String) {
        guard cell > 0, cols > 0, rows > 0, let d = Data(base64Encoded: freeB64) else { return nil }
        self.x0 = x0; self.y0 = y0; self.cell = cell; self.cols = cols; self.rows = rows
        self.bits = [UInt8](d)
    }

    static func load() -> WalkGrid? {
        guard let url = Bundle.main.resourceURL?.appendingPathComponent("bar/bar_walk.json"),
              let d = try? Data(contentsOf: url),
              let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let x0 = (j["x0"] as? NSNumber)?.floatValue,
              let y0 = (j["y0"] as? NSNumber)?.floatValue,
              let cell = (j["cell"] as? NSNumber)?.floatValue,
              let cols = (j["cols"] as? NSNumber)?.intValue,
              let rows = (j["rows"] as? NSNumber)?.intValue,
              let free = j["free"] as? String else { return nil }
        return WalkGrid(x0: x0, y0: y0, cell: cell, cols: cols, rows: rows, freeB64: free)
    }

    @inline(__always) func free(_ c: Int, _ r: Int) -> Bool {
        if c < 0 || r < 0 || c >= cols || r >= rows { return false }
        let i = r * cols + c
        let b = i >> 3
        if b >= bits.count { return false }
        return (bits[b] >> UInt8(i & 7)) & 1 == 1
    }

    @inline(__always) func freeAt(x: Float, y: Float) -> Bool {
        free(Int(floor((x - x0) / cell)), Int(floor((y - y0) / cell)))
    }

    /// The walker capsule has radius 34 cm (ADGWalker: InitCapsuleSize(34, 90)); the circle must not touch a blocked cell.
    func circleFree(_ x: Float, _ y: Float, _ rad: Float) -> Bool {
        let c0 = Int(floor((x - rad - x0) / cell)), c1 = Int(floor((x + rad - x0) / cell))
        let r0 = Int(floor((y - rad - y0) / cell)), r1 = Int(floor((y + rad - y0) / cell))
        if c1 < c0 || r1 < r0 { return false }
        for r in r0...r1 {
            let ry0 = y0 + Float(r) * cell
            for c in c0...c1 {
                if free(c, r) { continue }
                let rx0 = x0 + Float(c) * cell
                let px = min(max(x, rx0), rx0 + cell), py = min(max(y, ry0), ry0 + cell)
                let dx = px - x, dy = py - y
                if dx * dx + dy * dy < rad * rad { return false }
            }
        }
        return true
    }

    /// Moves a circle from `p` by `delta` with axis-separated sliding in 2 cm substeps.
    /// Returns the new position and the displacement that was actually possible.
    func move(from p: SIMD2<Float>, delta: SIMD2<Float>, radius: Float) -> (SIMD2<Float>, SIMD2<Float>) {
        let len = simd_length(delta)
        if len < 1e-5 { return (p, .zero) }
        let n = max(1, Int(ceil(len / 2.0)))
        let sx = delta.x / Float(n), sy = delta.y / Float(n)
        var x = p.x, y = p.y
        var moved = SIMD2<Float>(0, 0)
        for _ in 0..<n {
            if abs(sx) > 1e-6, circleFree(x + sx, y, radius) { x += sx; moved.x += sx }
            if abs(sy) > 1e-6, circleFree(x, y + sy, radius) { y += sy; moved.y += sy }
        }
        return (SIMD2<Float>(x, y), moved)
    }
}

// MARK: - First-person walk controller (original ADGWalker: capsule 34/90, eye +90, speed 280, accel 2048)

final class BarWalkController: UIView, DGRemoteTouchable {
    static let capsuleRadius: Float = 34
    static let halfHeight: Float = 90
    static let eyeUp: Float = 90
    static let actorZ: Float = 95          // OP_EnterBar Z (actor centre)
    static let maxWalkSpeed: Float = 280   // cm/s
    static let maxAccel: Float = 2048      // cm/s^2
    static let brakeDecel: Float = 2048

    weak var bar: BarStageView?
    var grid: WalkGrid?
    var pos = SIMD2<Float>(539.6, 17.7)    // OP_EnterBar (X, Y)
    var yaw: Float = -160                  // OP_EnterBar yaw
    var pitch: Float = 0
    private var vel = SIMD2<Float>(0, 0)
    var enabled = false {
        didSet {
            guard enabled != oldValue else { return }
            if enabled {
                // DGUI.cpp:222: entering walk (bCaptured false->true) stamps CaptureT and clears Moved.
                captureT = CACurrentMediaTime()
            } else {
                clearInput()
            }
            // DGTouch::Draw shows/hides the stick ring + menu corner while walking (and when it ends).
            setNeedsDisplay()
        }
    }
    var speedMul: Float = 1.0
    var fovX: Float = 69
    var autoMode = 0
    var onMoved: (() -> Void)?
    var onReach: (() -> Void)?
    /// G14 hooks: DGTouch.cpp:63 Up -> LeftMouseButton -> ADGWalker::Key -> Examine(At); Menu job -> HandleKey(Tab).
    /// The port's opening walk has no examine interaction or game-menu overlay yet; Flow wires these to log+disclose.
    var onTap: ((CGPoint) -> Void)?
    var onMenuTap: ((CGPoint) -> Void)?
    private var startPos = SIMD2<Float>(539.6, 17.7)
    private var movedFired = false
    private var reachedFired = false

    // touch input (G14: FDGTouch multi-finger router — left 42% Walk stick, right Look drag, top-right Menu, short tap)
    private let router = DGInputRouter()
    private var localTouchIds: [ObjectIdentifier: Int] = [:]
    private var nextTouchId = 1
    private var captureT: CFTimeInterval = 0
    private var dgSuspended = false
    /// Original ADGWalker look: mouse Moved * 0.07 * (Steps[idx] * 3.75) (DGSearch.cpp:66-67).
    private var lookSens: Float { Settings.shared.lookDegreesPerPoint }
    private var lookInvert: Float { Settings.shared.lookInvertFactor }

    // scripted walk for simulator verification (DG_WALKAUTO=1)
    private var autoIdx = 0
    private let autoPath: [SIMD2<Float>] = [SIMD2<Float>(430, 20), SIMD2<Float>(150, 20), SIMD2<Float>(40, 20), SIMD2<Float>(40, 5)]
    private var autoVec = SIMD2<Float>(0, 0)

    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0
    private var logT: Float = 0

    init(bar: BarStageView) {
        self.bar = bar
        super.init(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080))
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        contentMode = .redraw
    }
    required init?(coder: NSCoder) { fatalError() }

    func start() {
        guard displayLink == nil else { return }
        lastTime = CACurrentMediaTime()
        captureT = lastTime
        let dl = CADisplayLink(target: self, selector: #selector(frameTick))
        dl.add(to: .main, forMode: .common)
        displayLink = dl
    }

    override func removeFromSuperview() {
        displayLink?.invalidate()
        displayLink = nil
        clearInput()
        super.removeFromSuperview()
    }

    private func clearInput() {
        router.clear()
        localTouchIds.removeAll()
    }

    deinit { displayLink?.invalidate() }

    func setPose(x: Float, y: Float, yaw: Float, pitch: Float, resetMotion: Bool = true) {
        pos = SIMD2<Float>(x, y)
        self.yaw = yaw
        self.pitch = pitch
        if resetMotion { vel = .zero; startPos = pos; movedFired = false }
        applyCamera()
    }

    func applyCamera() {
        bar?.setRig(baseUE: SIMD3<Float>(pos.x, pos.y, Self.actorZ + Self.eyeUp), yaw: yaw, pitch: pitch, fov: fovX)
    }

    // MARK: touch controls (G14 — FDGTouch.cpp:42-67: left 42% stick, right drag look, corner menu, short tap)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard enabled, !dgSuspended else { return }
        let now = CACurrentMediaTime()
        for t in touches {
            let oid = ObjectIdentifier(t)
            if localTouchIds[oid] != nil { continue }
            let id = nextTouchId
            nextTouchId += 1
            localTouchIds[oid] = id
            router.down(id: id, point: t.location(in: self), in: bounds.size, now: now)
        }
        setNeedsDisplay()
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard enabled, !dgSuspended else { return }
        for t in touches {
            guard let id = localTouchIds[ObjectIdentifier(t)] else { continue }
            let job = router.fingers[id]?.job
            let res = router.move(id: id, point: t.location(in: self), in: bounds.size)
            if job == .walk { setNeedsDisplay() }
            applyLookDelta(res.lookDelta)
        }
    }

    /// DGSearch.cpp:66-69: touch Move added `By / S * .6` to the mouse accumulator (DGInputRouter.move
    /// already carries the .6), which the walker applies as `Moved * .07 * (Steps[idx] * 3.75)`.
    private func applyLookDelta(_ d: CGPoint) {
        guard d.x != 0 || d.y != 0 else { return }
        // DGSearch.cpp:67 / UDGUI::Mouse: the first .25 s after entering walking drops look movement.
        guard CACurrentMediaTime() > captureT + 0.25 else { return }
        applyLook(dx: Float(d.x), dy: Float(d.y))
    }

    /// Apply a look drag in mouse-accumulator points (right dx, down dy). Original ADGWalker.Tick:
    /// Yaw += L.X; Pitch = clamp(Pitch - L.Y * Inv, -89, 89) with Sens = Steps[idx] * 3.75.
    /// (DG_WALKLOOK uses this same entry point.)
    func applyLook(dx: Float, dy: Float) {
        yaw += dx * lookSens
        pitch = min(89, max(-89, pitch - dy * lookSens * lookInvert))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches, cancelled: true) }

    private func endTouches(_ touches: Set<UITouch>, cancelled: Bool) {
        let now = CACurrentMediaTime()
        var wasWalk = false
        for t in touches {
            guard let id = localTouchIds.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            if router.fingers[id]?.job == .walk { wasWalk = true }
            let res = router.up(id: id, cancelled: cancelled, now: now)
            handleUp(res)
        }
        if wasWalk {
            setNeedsDisplay()
        }
    }

    // MARK: remote touch (live viewer uses the same FDGTouch router; ids are mapped to negative keys)

    private static func remoteKey(_ id: Int) -> Int { -1 - id }

    func dgRemoteTouchBegan(id: Int, point p: CGPoint) {
        guard enabled, !dgSuspended else { return }
        router.down(id: Self.remoteKey(id), point: p, in: bounds.size)
        setNeedsDisplay()
    }
    func dgRemoteTouchMoved(id: Int, point p: CGPoint) {
        guard enabled, !dgSuspended else { return }
        let rid = Self.remoteKey(id)
        guard let job = router.fingers[rid]?.job else { return }
        let res = router.move(id: rid, point: p, in: bounds.size)
        if job == .walk { setNeedsDisplay() }
        applyLookDelta(res.lookDelta)
    }
    func dgRemoteTouchEnded(id: Int, point p: CGPoint, cancelled: Bool) {
        let rid = Self.remoteKey(id)
        let wasWalk = router.fingers[rid]?.job == .walk
        let res = router.up(id: rid, cancelled: cancelled)
        if wasWalk {
            setNeedsDisplay()
        }
        handleUp(res)
    }

    private func handleUp(_ res: DGInputRouter.UpResult) {
        guard enabled else { return }
        switch res {
        case .none:
            break
        case .click(let p):
            onTap?(p)
        case .menu(let p):
            onMenuTap?(p)
        }
    }

    // MARK: frame update

    @objc private func frameTick() {
        let now = CACurrentMediaTime()
        var dt = Float(now - lastTime)
        lastTime = now
        if dt <= 0 { return }
        if dt > 0.05 { dt = 0.05 }
        update(dt)
    }

    private func update(_ dt: Float) {
        if enabled && autoMode != 0 { updateAuto(dt) }

        var input = router.stick
        if autoMode != 0 { input = autoVec }
        var mag = simd_length(input)
        if mag > 1 { input /= mag; mag = 1 }

        let yawRad = yaw * Float.pi / 180
        let fwd = SIMD2<Float>(cos(yawRad), sin(yawRad))
        let right = SIMD2<Float>(-sin(yawRad), cos(yawRad))
        let world = fwd * input.x + right * input.y
        let targetVel = world * (Self.maxWalkSpeed * speedMul)
        let rate = (mag > 0.05 ? Self.maxAccel : Self.brakeDecel) * dt
        vel = Self.moveToward(vel, targetVel, rate)
        if mag <= 0.05 && simd_length(vel) < 1 { vel = .zero }

        let delta = vel * dt
        if let g = grid {
            let (np, moved) = g.move(from: pos, delta: delta, radius: Self.capsuleRadius)
            if abs(delta.x) > 0.01 && abs(moved.x) < abs(delta.x) * 0.5 { vel.x = 0 }
            if abs(delta.y) > 0.01 && abs(moved.y) < abs(delta.y) * 0.5 { vel.y = 0 }
            pos = np
        } else {
            pos += delta
        }

        applyCamera()

        if enabled && !movedFired && simd_length(pos - startPos) > 2 {
            movedFired = true
            onMoved?()
        }
        if enabled && !reachedFired {
            let x = pos.x, y = pos.y
            // CS_EVENT_000_00 WaitEvent: the original box around (6, 2) (half size 50 + capsule 24), or bumping into the stool (-2, -78)
            let inBox = abs(x - 6) < 50 + 24 && abs(y - 2) < 50 + 24
            let stool = hypotf(x + 2, y + 78) < 62
            if inBox || stool {
                reachedFired = true
                enabled = false
                vel = .zero
                dgLog("Walk: reached x=\(x) y=\(y) yaw=\(yaw) pitch=\(pitch)\n")
                onReach?()
            }
        }

        if autoMode != 0 {
            logT += dt
            if logT >= 0.5 {
                logT = 0
                dgLog("Walk: pos=(\(String(format: "%.1f", pos.x)),\(String(format: "%.1f", pos.y))) yaw=\(String(format: "%.1f", yaw)) pitch=\(String(format: "%.1f", pitch)) enabled=\(enabled ? 1 : 0)\n")
            }
        }
    }

    private func updateAuto(_ dt: Float) {
        let tgt = autoPath[min(autoIdx, autoPath.count - 1)]
        var d = tgt - pos
        if simd_length(d) < 25 && autoIdx < autoPath.count - 1 {
            autoIdx += 1
            d = autoPath[autoIdx] - pos
        }
        let dir = simd_length(d) > 1e-3 ? simd_normalize(d) : SIMD2<Float>(0, 0)
        // near the bar turn to face Fam (0, -200, 170) like the reference approach
        if pos.x < 190 || autoMode >= 2 {
            let fam = SIMD2<Float>(0, -200)
            let dx = fam.x - pos.x, dy = fam.y - pos.y
            let wantYaw = atan2(dy, dx) * 180 / Float.pi
            let dist = max(1, sqrt(dx * dx + dy * dy))
            let wantPitch = atan2(170 - (Self.actorZ + Self.eyeUp), dist) * 180 / Float.pi
            let rate: Float = 130 * dt
            yaw += max(-rate, min(rate, Self.wrapDeg(wantYaw - yaw)))
            pitch += max(-rate, min(rate, wantPitch - pitch))
        }
        let yr = yaw * Float.pi / 180
        let f = SIMD2<Float>(cos(yr), sin(yr)), r = SIMD2<Float>(-sin(yr), cos(yr))
        autoVec = SIMD2<Float>(simd_dot(dir, f), simd_dot(dir, r))
    }

    private static func moveToward(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ maxDelta: Float) -> SIMD2<Float> {
        let d = b - a
        let m = simd_length(d)
        if m <= maxDelta || m < 1e-5 { return b }
        return a + d / m * maxDelta
    }

    private static func wrapDeg(_ a: Float) -> Float {
        var v = a
        while v > 180 { v -= 360 }
        while v < -180 { v += 360 }
        return v
    }

    // MARK: touch overlay (DGTouch.cpp:72-97 Draw / Place)

    override func draw(_ rect: CGRect) {
        guard enabled, let ctx = UIGraphicsGetCurrentContext() else { return }
        let line = UIColor(red: 0.95, green: 0.80, blue: 0.62, alpha: 0.55)
        let gold = UIColor(red: 0.95, green: 0.80, blue: 0.62, alpha: 0.80)
        // Top-right Menu button: centre MenuAt(90,80), radius MenuR=46, with 3 bars (DGTouch.cpp:22/86).
        let mc = CGPoint(x: bounds.width - DGInputRules.menuAt.x, y: DGInputRules.menuAt.y)
        let mr = DGInputRules.menuR
        ctx.setFillColor(UIColor(white: 0, alpha: 0.40).cgColor)
        ctx.fillEllipse(in: CGRect(x: mc.x - mr, y: mc.y - mr, width: mr * 2, height: mr * 2))
        ctx.setStrokeColor(line.cgColor)
        ctx.setLineWidth(3)
        ctx.strokeEllipse(in: CGRect(x: mc.x - mr, y: mc.y - mr, width: mr * 2, height: mr * 2))
        ctx.setFillColor(gold.cgColor)
        for i in 0..<3 {
            ctx.fill(CGRect(x: mc.x - 19, y: mc.y - 15 + CGFloat(i) * 9, width: 38, height: 5))
        }
        // Outer ring Reach (radius 130) under the walk finger, or waiting at lower-left (300, H-290);
        // inner knob diameter 96 (radius 48) at the clamped finger offset K (DGTouch.cpp:84-85, 94-96).
        let c = router.walkFrom ?? CGPoint(x: 300, y: bounds.height - 290)
        let R = DGInputRules.reach
        let ring = CGRect(x: c.x - R, y: c.y - R, width: R * 2, height: R * 2)
        ctx.setFillColor(UIColor(white: 0, alpha: 0.25).cgColor)
        ctx.fillEllipse(in: ring)
        ctx.setStrokeColor(line.cgColor)
        ctx.setLineWidth(3)
        ctx.strokeEllipse(in: ring)
        let k = CGPoint(x: c.x + router.stickKnob.x, y: c.y + router.stickKnob.y)
        let kr: CGFloat = 48
        ctx.setFillColor(UIColor(red: 0.95, green: 0.80, blue: 0.62, alpha: 0.45).cgColor)
        ctx.fillEllipse(in: CGRect(x: k.x - kr, y: k.y - kr, width: kr * 2, height: kr * 2))
    }
}

// MARK: - Platform suspend/resume (G14 PlatformLifecycle)

extension BarWalkController: DGPlatformSuspendable {
    func dgPlatformSuspend() {
        guard !dgSuspended else { return }
        dgSuspended = true
        displayLink?.isPaused = true
        clearInput()
        setNeedsDisplay()
    }
    func dgPlatformResume() {
        guard dgSuspended else { return }
        dgSuspended = false
        lastTime = CACurrentMediaTime()
        displayLink?.isPaused = false
    }
}
