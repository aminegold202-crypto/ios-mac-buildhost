import Foundation
import UIKit
import QuartzCore
import simd

// G02 - Search mode A controller: first-person on-foot exploration for Search mode.
// Mirrors ADGWalker / UDGSearchHud / UDGDirector::SearchTick (DGSearch.cpp:42-155, 249-309).
// G03 owns scripts, dialogue and game state; this controller only walks, looks, aims and
// reports focus/examine/approach/footstep/respawn events through SearchSceneDelegate.

final class SearchSceneController: UIView, DGRemoteTouchable, SearchSceneControlling {
    // MARK: original walker constants (DGSearch.cpp:43-54)
    static let capsuleRadius: Float = 34
    static let capsuleHalfHeight: Float = 90
    static let eyeUp: Float = 90
    static let lowEyeUp: Float = 50          // EyeUp - 40 after a loss
    static let aimHeightOffset: Float = 80   // Aimed(): actor + (0,0,80)
    static let defaultActorZ: Float = 95
    static let maxWalkSpeed: Float = 280
    static let maxAccel: Float = 2048
    static let brakeDecel: Float = 2048
    static let maxStepHeight: Float = 45
    static let fallRespawnZ: Float = -900
    static let pitchLimit: Float = 89
    static let stepInterval: Float = 0.5

    // MARK: public seam
    weak var delegate: SearchSceneDelegate?
    let stageView: SearchStageView?
    private let statusLabel = UILabel()

    private(set) var searchActive = false
    private(set) var paused = false
    private(set) var controlEnabled = false
    private(set) var focus: Int = -1
    private(set) var promptKey: String?
    private(set) var approachKey: String = ""
    private(set) var approachAlpha: Float = 0
    private(set) var pose = SearchTagPose.pose(for: "default")
    private(set) var propState = SearchPropState()
    private(set) var keyScales = SIMD3<Float>(1, 1, 1)

    var currentFocus: Int { focus }
    var currentPromptKey: String? { promptKey }
    var currentApproachKey: String { approachKey }
    var playerPose: SearchPose { pose }
    var isPaused: Bool { paused }
    var isControlEnabled: Bool { controlEnabled }
    var isSearchActive: Bool { searchActive }

    // MARK: movement / view state
    private var grid: WalkGrid?
    private var vel = SIMD2<Float>(0, 0)
    private var keysDown = Set<String>()
    private var stickVec = SIMD2<Float>(0, 0)        // local / remote touch: (forward, right)
    private var padMove = SIMD2<Float>(0, 0)         // (forward, right)
    private var padLook = SIMD2<Float>(0, 0)         // (rightX, rightY) like UE Axis
    private var ownerSpeedMul: Float = 1.0

    // focus tween keys: x silver, y gold, z fragment (0.1 s to 1.15 or 1.0)
    private let keyFocusScale: Float = 1.15
    private let keyFocusSeconds: Float = 0.1

    // scene time / footsteps
    private var sceneTime: Float = 0
    private var stepTimer: Float = 0
    private var stepLeft = false
    private var bMoved = false
    private var guideDropped = false
    private var frontDoorActive = false

    // Settings overrides (nil = follow Settings.shared live)
    private var fovOverride: Float?
    private var specialEffectOverride: Bool?
    private var dofAmount: Float = 0

    // display link
    private var displayLink: CADisplayLink?
    private var lastTime: CFTimeInterval = 0

    // touch state
    private var stickTouch: UITouch?
    private var lookTouch: UITouch?
    private var remoteStickId: Int?
    private var remoteLookId: Int?
    private var stickCenter = CGPoint.zero
    private var lookLast = CGPoint.zero
    private let stickRadius: CGFloat = 110

    // MARK: init

    override init(frame: CGRect) {
        let stage = SearchStageView.make()
        self.stageView = stage
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        contentMode = .redraw
        if let stage = stage {
            stage.frame = bounds
            stage.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(stage)
        }
        statusLabel.frame = bounds.insetBy(dx: 24, dy: 24)
        statusLabel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        statusLabel.numberOfLines = 0
        statusLabel.font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        statusLabel.textColor = .white
        statusLabel.backgroundColor = UIColor(white: 0, alpha: 0.55)
        statusLabel.isHidden = true
        addSubview(statusLabel)
        grid = WalkGrid.load()
        refreshStatusOverlay()
        if let stage = stage, let txt = stage.statusText {
            dgLog("SearchScene: \(txt)")
        }
    }

    required init?(coder: NSCoder) { fatalError("SearchSceneController is created in code") }

    deinit { displayLink?.invalidate() }

    /// Convenience factory at the stage's authored aspect.
    static func make(frame: CGRect = CGRect(x: 0, y: 0, width: 1920, height: 1080)) -> SearchSceneController {
        return SearchSceneController(frame: frame)
    }

    private func refreshStatusOverlay() {
        var lines: [String] = []
        if stageView == nil {
            lines.append("Search 3D unavailable: Metal device/view could not be created.")
        } else if let txt = stageView?.statusText {
            lines.append(txt)
        }
        if grid == nil {
            lines.append("Search collision: bar/bar_walk.json missing, walking without walls.")
        }
        if lines.isEmpty {
            statusLabel.isHidden = true
            statusLabel.text = nil
        } else {
            statusLabel.isHidden = false
            statusLabel.text = lines.joined(separator: "\n")
        }
    }

    // MARK: lifecycle

    private func startLink() {
        guard displayLink == nil else { return }
        lastTime = CACurrentMediaTime()
        let dl = CADisplayLink(target: self, selector: #selector(frameTick))
        dl.add(to: .main, forMode: .common)
        displayLink = dl
    }

    override func removeFromSuperview() {
        displayLink?.invalidate()
        displayLink = nil
        stickTouch = nil
        lookTouch = nil
        remoteStickId = nil
        remoteLookId = nil
        super.removeFromSuperview()
    }

    func startSearch(place: SearchPlace, state: SearchPropState) {
        propState = state
        pose = place.pose
        vel = .zero
        searchActive = true
        paused = false
        controlEnabled = false        // SearchSetup: bControl = false until EnablePlayerControl
        focus = -1
        promptKey = nil
        approachKey = ""
        approachAlpha = 0
        frontDoorActive = false
        keyScales = SIMD3<Float>(1, 1, 1)
        stepTimer = 0
        stepLeft = false
        bMoved = false
        guideDropped = false
        sceneTime = 0
        dofAmount = 0
        keysDown.removeAll()
        stickVec = .zero
        padMove = .zero
        padLook = .zero
        specialEffectOverride = nil
        fovOverride = nil
        stageView?.renderRequest = makeRequest()
        startLink()
        dgLog("SearchScene: start place=\(place.rawValue) pose=\(pose.loc) yaw=\(pose.yaw) low=\(state.lowMode) win=\(state.searchWin)")
    }

    func stopSearch() {
        searchActive = false
        paused = false
        controlEnabled = false
        vel = .zero
        focus = -1
        promptKey = nil
        approachKey = ""
        approachAlpha = 0
        frontDoorActive = false
        keysDown.removeAll()
        stickVec = .zero
        padMove = .zero
        padLook = .zero
        stickTouch = nil
        lookTouch = nil
        remoteStickId = nil
        remoteLookId = nil
        displayLink?.invalidate()
        displayLink = nil
        stageView?.renderRequest = nil
    }

    /// Live Settings changes (FOV, speed, sensitivity, invert, special effect) are read every tick;
    /// this also clears explicit overrides and re-pushes the render request immediately.
    func refreshSettings() {
        fovOverride = nil
        specialEffectOverride = nil
        stageView?.renderRequest = makeRequest()
    }

    func setPaused(_ paused: Bool) {
        self.paused = paused
        if paused {
            vel = .zero
            stickVec = .zero
            padMove = .zero
            padLook = .zero
            stickTouch = nil
            lookTouch = nil
            remoteStickId = nil
            remoteLookId = nil
        }
        stageView?.renderRequest = makeRequest()
    }

    func setControlEnabled(_ enabled: Bool) {
        controlEnabled = enabled
        if !enabled {
            vel = .zero
            stickVec = .zero
            padMove = .zero
            padLook = .zero
            if focus != -1 { setFocus(-1) }
        }
    }

    func setSpecialEffectEnabled(_ enabled: Bool) {
        specialEffectOverride = enabled
    }

    func setFOV(_ fov: Float) {
        fovOverride = min(110, max(70, fov))
    }

    func setDof(_ amount: Float) {
        dofAmount = min(1, max(0, amount))
    }

    func setPropState(_ state: SearchPropState) {
        propState = state
        stageView?.renderRequest = makeRequest()
    }

    /// Optional owner multiplier on walk speed (C++ `W->Speed`, DGSearch.cpp:72).
    func setOwnerSpeedMultiplier(_ mul: Float) {
        ownerSpeedMul = max(0, mul)
    }

    // MARK: settings-derived values (read live)

    private var fovValue: Float { fovOverride ?? Settings.shared.searchFOV }
    private var walkSpeedValue: Float { Settings.shared.searchWalkSpeed * ownerSpeedMul }
    private var specialEffectsValue: Bool { specialEffectOverride ?? Settings.shared.specialEffect }
    private var walking: Bool { searchActive && !paused && controlEnabled }

    // MARK: warp / pose API

    func warp(tag: String) {
        warp(to: SearchTagPose.pose(for: tag))
    }

    func warp(to newPose: SearchPose) {
        pose = newPose
        pose.pitch = min(Self.pitchLimit, max(-Self.pitchLimit, pose.pitch))
        vel = .zero
        keysDown.removeAll()
        stickVec = .zero
        padMove = .zero
        stageView?.renderRequest = makeRequest()
    }

    func setPlayerLocation(_ x: Float, _ y: Float, _ z: Float) {
        pose.loc = SIMD3<Float>(x, y, z)
        vel = .zero
        stageView?.renderRequest = makeRequest()
    }

    func setPlayerRotation(yaw: Float, pitch: Float) {
        pose.yaw = yaw
        pose.pitch = min(Self.pitchLimit, max(-Self.pitchLimit, pitch))
        stageView?.renderRequest = makeRequest()
    }

    func projectToView(_ ue: SIMD3<Float>) -> CGPoint? {
        guard let stage = stageView, stage.bounds.width > 0, stage.bounds.height > 0 else { return nil }
        let req = makeRequest()
        let aspect = Float(stage.bounds.width / stage.bounds.height)
        let cam = SearchCamera.viewProj(actor: req.actor, yaw: req.yaw, pitch: req.pitch, lowMode: req.lowMode, fovX: req.fov, aspect: aspect)
        let p = ueToGltfPoint(ue)
        let clip = cam.vp * SIMD4<Float>(p.x, p.y, p.z, 1)
        guard clip.w > 1e-5 else { return nil }
        let ndcX = clip.x / clip.w
        let ndcY = clip.y / clip.w
        guard ndcX >= -1, ndcX <= 1, ndcY >= -1, ndcY <= 1 else { return nil }
        let x = CGFloat(ndcX * 0.5 + 0.5) * stage.bounds.width
        let y = CGFloat(0.5 - ndcY * 0.5) * stage.bounds.height
        return CGPoint(x: x, y: y)
    }

    // MARK: input - keyboard / programmatic (host forwards key events)

    /// Key names are lower-case: "w","a","s","d","up","down","left","right","e","enter","space".
    func pressKey(_ key: String, down: Bool) {
        let k = key.lowercased()
        if down { keysDown.insert(k) } else { keysDown.remove(k) }
        if down && !paused && walking {
            if k == "e" || k == "enter" || k == "return" || k == "space" || k == " " ||
                k == "gamepad_facebottom" || k == "gamepad_faceleft" {
                confirmInteract()
            }
        }
    }

    func clearKeys() {
        keysDown.removeAll()
    }

    /// Gamepad axes (-1..1): left stick (forward/right), right stick (lookX/lookY) like UE Axis values.
    func setGamepadInput(forward: Float, right: Float, lookX: Float, lookY: Float) {
        padMove = SIMD2<Float>(forward, right)
        padLook = SIMD2<Float>(lookX, lookY)
    }

    /// Mouse / touch drag look in points (dx right, dy down).
    /// Original: mouse delta * .07 * (Steps[idx] * 3.75); pitch clamps to +/-89 with look invert.
    func applyLook(dx: Float, dy: Float) {
        let sens = Settings.shared.lookDegreesPerPoint
        let inv = Settings.shared.lookInvertFactor
        pose.yaw += dx * sens
        pose.pitch = min(Self.pitchLimit, max(-Self.pitchLimit, pose.pitch - dy * sens * inv))
    }

    // MARK: interaction

    func confirmInteract() {
        guard walking, focus >= 0, focus < SearchPoints.all.count else { return }
        examine(focus)
    }

    func examine(_ pointIndex: Int) {
        guard searchActive, controlEnabled, pointIndex >= 0, pointIndex < SearchPoints.all.count else { return }
        let p = SearchPoints.all[pointIndex]
        guard propState.interactEnabled(p) else { return }
        // Examine: guard valid && bControl -> bControl = false; Asked = I (DGSearch.cpp:155).
        controlEnabled = false
        vel = .zero
        stageView?.renderRequest = makeRequest()
        delegate?.searchScene(self, didExamine: p)
    }

    private func setFocus(_ index: Int, enabledPoints: [SearchInteractDef] = []) {
        let clamped = (index >= 0 && index < enabledPoints.count) ? index : -1
        if clamped >= 0 {
            let p = enabledPoints[clamped]
            var key = p.prompt
            if key == "SYS_BAR_FEMME" && propState.famInRoom { key = "SYS_BAR_NOFEMME" }
            if clamped != focus || key != promptKey {
                focus = clamped
                promptKey = key
                delegate?.searchScene(self, focusChanged: clamped, promptKey: key)
            }
        } else if focus != -1 || promptKey != nil {
            focus = -1
            promptKey = nil
            delegate?.searchScene(self, focusChanged: -1, promptKey: nil)
        }
    }

    private func updateFocus() {
        // Focus is the index into the full MakePoints array (G03 scripts and outline matching use it).
        let hit = SearchAim.aimed(actor: pose.loc, yaw: pose.yaw, pitch: pose.pitch, points: SearchPoints.all,
                                  enabled: { p in self.propState.interactEnabled(p) })
        setFocus(hit, enabledPoints: SearchPoints.all)
    }

    // MARK: approach / front door (DGSearch.cpp:283-305)

    private func approachAt(box: SIMD3<Float>, door: SIMD3<Float>) -> Bool {
        guard walking, !propState.inRoom else { return false }
        let p = pose.loc
        let q = p - box     // C++ Q = P - Box
        let rw: Float = Self.capsuleRadius, hh: Float = Self.capsuleHalfHeight
        if abs(q.x) >= 90 + rw || abs(q.y) >= 90 + rw || abs(q.z) >= 120 + hh { return false }
        let yr = pose.yaw * Float.pi / 180
        let f = SIMD2<Float>(cos(yr), sin(yr))
        let q2 = SIMD2<Float>(q.x, q.y)
        let q2len2 = q2.x * q2.x + q2.y * q2.y
        if q2len2 < 1 { return true } // Q.SizeSquared2D() < 1
        let qlen = sqrt(q2len2)
        let toBox = SIMD2<Float>(-q2.x / qlen, -q2.y / qlen)
        if f.x * toBox.x + f.y * toBox.y >= 0.5 { return true }
        let dd = SIMD2<Float>(door.x - p.x, door.y - p.y)
        let dlen = sqrt(dd.x * dd.x + dd.y * dd.y)
        if dlen < 1e-4 { return true }
        let d1 = SIMD2<Float>(dd.x / dlen, dd.y / dlen)
        if f.x * d1.x + f.y * d1.y >= 0.5 { return true }
        return false
    }

    private func updateApproach(_ dt: Float) {
        let frontAt = approachAt(box: SIMD3<Float>(690, -115, 110), door: SIMD3<Float>(760, -118, 110))
        let away = propState.challenge || propState.famInRoom
        let front = frontAt && !away && (propState.keys & SearchKeys.gold) != 0
        let toiletAt = approachAt(box: SIMD3<Float>(-395, 22, 110), door: SIMD3<Float>(-498, -7, 110))
        var key = ""
        if toiletAt {
            key = "SYS_BAR_TOILET_DOOR"
        } else if frontAt && !front {
            key = away ? "SYS_BAR_FAMROOM_DOOR" : "SYS_BAR_DOOR"
        }
        if key != approachKey {
            approachKey = key
            delegate?.searchScene(self, approachKeyChanged: key)
        }
        // NearDoor = FInterpConstantTo(NearDoor, Key.IsEmpty() ? 0 : 1, dt, 5)
        let target: Float = key.isEmpty ? 0 : 1
        let maxDelta: Float = 5 * dt
        if approachAlpha < target { approachAlpha = min(target, approachAlpha + maxDelta) }
        else if approachAlpha > target { approachAlpha = max(target, approachAlpha - maxDelta) }
        if front && !frontDoorActive {
            delegate?.searchScene(self, didTriggerFrontDoor: (propState.keys & SearchKeys.gold) != 0)
        } else if !front && frontDoorActive && walking {
            delegate?.searchSceneDidEndFrontDoor(self)
        }
        frontDoorActive = front
    }

    // MARK: frame update

    @objc private func frameTick() {
        let now = CACurrentMediaTime()
        let rawDt = Float(now - lastTime)
        lastTime = now
        guard searchActive else { return }
        let dt = min(max(rawDt, 0), 0.1)
        if !paused {
            sceneTime += dt
            if walking {
                applyGamepadLook(dt)
                stepMovement(dt)
            } else {
                vel = .zero
                if focus != -1 || promptKey != nil { setFocus(-1, enabledPoints: []) }
            }
            // fell out of the level: Put((0,0,95), yaw -90); Last.Z checked after movement
            if pose.loc.z < Self.fallRespawnZ {
                let rp = SearchPose(loc: SIMD3<Float>(0, 0, Self.defaultActorZ), yaw: -90, pitch: 0)
                warp(to: rp)
                delegate?.searchScene(self, didRespawn: rp)
            }
            if walking { updateFocus() }
            updateKeyFocusTween(dt)
            updateApproach(dt)
            updateFootsteps(dt)
        }
        stageView?.renderRequest = makeRequest()
    }

    private func applyGamepadLook(_ dt: Float) {
        let lx = padLook.x, ly = padLook.y
        if abs(lx) < 1e-4 && abs(ly) < 1e-4 { return }
        // Tick: L += FVector2D(Axis(RightX), -Axis(RightY)) * Sens * 60 * dt; View.Yaw += L.X;
        //       View.Pitch = clamp(View.Pitch - L.Y * Inv, -89, 89)
        let sens = Settings.shared.lookSensitivityFactor
        let inv = Settings.shared.lookInvertFactor
        pose.yaw += lx * sens * 60 * dt
        let lY = -ly * sens * 60 * dt
        pose.pitch = min(Self.pitchLimit, max(-Self.pitchLimit, pose.pitch - lY * inv))
    }

    private func moveInput() -> SIMD2<Float> {
        func held(_ a: String, _ b: String) -> Bool { keysDown.contains(a) || keysDown.contains(b) }
        var f: Float = 0
        var r: Float = 0
        if held("w", "up") { f += 1 }
        if held("s", "down") { f -= 1 }
        if held("d", "right") { r += 1 }
        if held("a", "left") { r -= 1 }
        f += padMove.x
        r += padMove.y
        var v = SIMD2<Float>(f, r)
        v += stickVec
        let len = simd_length(v)
        if len > 1 { v = v / len }
        return v
    }

    private func stepMovement(_ dt: Float) {
        let inp = moveInput()
        if simd_length(inp) > 0.1 && !bMoved {
            // AddMovementInput path sets bMoved = true (DGSearch.cpp:79); guide drops once.
            bMoved = true
            if !guideDropped {
                guideDropped = true
                delegate?.searchSceneDidMoveGuide(self)
            }
        }
        let yawRad = pose.yaw * Float.pi / 180
        let fwd = SIMD2<Float>(cos(yawRad), sin(yawRad))
        let right = SIMD2<Float>(-sin(yawRad), cos(yawRad))
        let world = fwd * inp.x + right * inp.y
        let target = world * walkSpeedValue
        // MaxAcceleration = 2048, BrakingDecelerationWalking = 2048 (DGSearch.cpp:48)
        let rate = (simd_length(inp) > 0.001 ? Self.maxAccel : Self.brakeDecel) * dt
        vel = moveToward(vel, target, rate)
        let delta = vel * dt
        let cur = SIMD2<Float>(pose.loc.x, pose.loc.y)
        if let g = grid {
            let res = g.move(from: cur, delta: delta, radius: Self.capsuleRadius)
            pose.loc.x = res.0.x
            pose.loc.y = res.0.y
            // drop velocity into a wall so braking starts from rest instead of building up
            if simd_length(res.1) + 1e-4 < simd_length(delta) {
                vel = res.1 / max(dt, 1e-4)
            }
        } else {
            // No collision data staged: move unconstrained and disclose it in the status overlay.
            pose.loc.x += delta.x
            pose.loc.y += delta.y
        }
    }

    private func moveToward(_ cur: SIMD2<Float>, _ target: SIMD2<Float>, _ maxDelta: Float) -> SIMD2<Float> {
        let d = target - cur
        let len = simd_length(d)
        if len <= maxDelta || len < 1e-6 { return target }
        return cur + d * (maxDelta / len)
    }

    private func updateKeyFocusTween(_ dt: Float) {
        let scripts = [("Silver", 0), ("Gold", 1), ("Fragment", 2)]
        let rate = (keyFocusScale - 1) / keyFocusSeconds
        var targets = SIMD3<Float>(1, 1, 1)
        if focus >= 0 && focus < SearchPoints.all.count {
            let sc = SearchPoints.all[focus].script
            for (suffix, idx) in scripts where sc.hasSuffix(suffix) {
                targets[idx] = keyFocusScale
            }
        }
        keyScales.x = tweenScalar(keyScales.x, targets.x, rate * dt)
        keyScales.y = tweenScalar(keyScales.y, targets.y, rate * dt)
        keyScales.z = tweenScalar(keyScales.z, targets.z, rate * dt)
    }

    private func tweenScalar(_ cur: Float, _ target: Float, _ maxDelta: Float) -> Float {
        if cur < target { return min(target, cur + maxDelta) }
        if cur > target { return max(target, cur - maxDelta) }
        return cur
    }

    private func updateFootsteps(_ dt: Float) {
        // Step += Dt; if (Step >= .5) { Step = 0; if (velocity not nearly zero) SE(...) }
        stepTimer += dt
        if stepTimer >= Self.stepInterval {
            stepTimer = 0
            if simd_length(vel) > 1.0 {
                delegate?.searchScene(self, didStep: propState.lowMode, left: stepLeft)
                stepLeft.toggle()
            }
        }
    }

    private func makeRequest() -> SearchRenderRequest {
        var r = SearchRenderRequest()
        r.actor = pose.loc
        r.yaw = pose.yaw
        r.pitch = pose.pitch
        r.lowMode = propState.lowMode
        r.fov = fovValue
        r.state = propState
        r.focus = focus
        r.keyScales = keyScales
        r.specialEffects = specialEffectsValue
        r.time = sceneTime
        r.dof = dofAmount
        return r
    }

    /// Rebuilds the render request immediately (also used after Settings changes).
    func pushRenderRequest() {
        stageView?.renderRequest = makeRequest()
    }

    // MARK: local touches (left half: virtual stick, right half: drag look)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard searchActive, !paused, walking else { return }
        for t in touches {
            let p = t.location(in: self)
            if p.x < bounds.width * 0.5 {
                if stickTouch == nil && remoteStickId == nil {
                    stickTouch = t
                    stickCenter = p
                    stickVec = .zero
                    updateStick(p)
                }
            } else if lookTouch == nil && remoteLookId == nil {
                lookTouch = t
                lookLast = p
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard searchActive, !paused, walking else { return }
        for t in touches {
            if let st = stickTouch, t === st {
                updateStick(t.location(in: self))
            } else if let lt = lookTouch, t === lt {
                let p = t.location(in: self)
                let dx = Float(p.x - lookLast.x), dy = Float(p.y - lookLast.y)
                lookLast = p
                applyLook(dx: dx, dy: dy)
            }
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches) }

    private func endTouches(_ touches: Set<UITouch>) {
        for t in touches {
            if let st = stickTouch, t === st {
                stickTouch = nil
                stickVec = .zero
            } else if let lt = lookTouch, t === lt {
                lookTouch = nil
            }
        }
    }

    private func updateStick(_ p: CGPoint) {
        let dx = Float(p.x - stickCenter.x), dy = Float(p.y - stickCenter.y)
        let r = Float(stickRadius)
        var v = SIMD2<Float>(-dy / r, dx / r) // forward, right
        let m = simd_length(v)
        if m > 1 { v = v / m }
        stickVec = v
    }

    // MARK: remote touch (live viewer relay: left half = stick, right half = drag look)

    func dgRemoteTouchBegan(id: Int, point p: CGPoint) {
        guard searchActive, !paused, walking else { return }
        if p.x < bounds.width * 0.5 {
            if remoteStickId == nil && stickTouch == nil {
                remoteStickId = id
                stickCenter = p
                stickVec = .zero
                updateStick(p)
            }
        } else if remoteLookId == nil && lookTouch == nil {
            remoteLookId = id
            lookLast = p
        }
    }

    func dgRemoteTouchMoved(id: Int, point p: CGPoint) {
        guard searchActive, !paused, walking else { return }
        if remoteStickId == id {
            updateStick(p)
        } else if remoteLookId == id {
            let dx = Float(p.x - lookLast.x), dy = Float(p.y - lookLast.y)
            lookLast = p
            applyLook(dx: dx, dy: dy)
        }
    }

    func dgRemoteTouchEnded(id: Int, point p: CGPoint, cancelled: Bool) {
        if remoteStickId == id {
            remoteStickId = nil
            stickVec = .zero
        } else if remoteLookId == id {
            remoteLookId = nil
        }
    }
}

// MARK: - Shared camera math (UE actor pose -> glTF-space view-projection)

enum SearchCamera {
    /// glTF-space eye, forward and projection * view, matching the original FOV meaning:
    /// `Settings.searchFOV` is horizontal FOV in degrees (BarRenderer uses fovX the same way).
    static func viewProj(actor: SIMD3<Float>, yaw: Float, pitch: Float, lowMode: Bool,
                         fovX: Float, aspect: Float) -> (eye: SIMD3<Float>, vp: simd_float4x4) {
        let deg = Float.pi / 180
        let cy = cos(yaw * deg), sy = sin(yaw * deg)
        let cp = cos(pitch * deg), sp = sin(pitch * deg)
        let fwdUE = SIMD3<Float>(cp * cy, cp * sy, sp)
        let fwd = simd_normalize(SIMD3<Float>(fwdUE.x, fwdUE.z, fwdUE.y))
        let eyeUE = SIMD3<Float>(actor.x, actor.y, actor.z + (lowMode ? SearchSceneController.lowEyeUp : SearchSceneController.eyeUp))
        let eye = ueToGltfPoint(eyeUE)
        let fov = min(110, max(70, fovX)) * deg
        let tanX = tan(fov * 0.5)
        let tanY = tanX / max(aspect, 0.05)
        let near: Float = 0.03, far: Float = 60
        let f = 1 / max(tanY, 1e-4)
        let persp = simd_float4x4(columns: (
            SIMD4<Float>(f / max(aspect, 0.05), 0, 0, 0),
            SIMD4<Float>(0, f, 0, 0),
            SIMD4<Float>(0, 0, far / (near - far), -1),
            SIMD4<Float>(0, 0, near * far / (near - far), 0)
        ))
        let up0 = SIMD3<Float>(0, 1, 0)
        let right = simd_normalize(simd_cross(fwd, up0))
        let up = simd_cross(right, fwd)
        let zaxis = -fwd
        let view = simd_float4x4(columns: (
            SIMD4<Float>(right.x, up.x, zaxis.x, 0),
            SIMD4<Float>(right.y, up.y, zaxis.y, 0),
            SIMD4<Float>(right.z, up.z, zaxis.z, 0),
            SIMD4<Float>(-simd_dot(right, eye), -simd_dot(up, eye), -simd_dot(zaxis, eye), 1)
        ))
        return (eye, persp * view)
    }
}
