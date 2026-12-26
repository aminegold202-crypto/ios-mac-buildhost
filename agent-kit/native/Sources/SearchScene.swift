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

    // touch state (H05: shared FDGTouch router - top-right menu corner, left 42% walk stick, right look drag, short tap)
    private let router = DGInputRouter()
    private var localTouchIds: [ObjectIdentifier: Int] = [:]
    private var nextTouchId = 1
    private var lookAccum = SIMD2<Float>(0, 0)
    private var captureT: CFTimeInterval = 0
    private var lastTouchLogT: CFTimeInterval = 0

    // H05: pose telemetry + debug env hooks (DG_WALK*)
    private var lastPoseLogT: CFTimeInterval = 0
    private var lastLoggedPose = ""
    private var debugFOV: Float?
    private var debugSpeedMul: Float?
    private var autoMode = 0
    private var autoLogT: Float = 0
    private let poseLogInterval: CFTimeInterval = 0.1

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
        router.clear()
        localTouchIds.removeAll()
        lookAccum = .zero
        stickVec = .zero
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
        lookAccum = .zero
        router.clear()
        localTouchIds.removeAll()
        nextTouchId = 1
        debugFOV = nil
        debugSpeedMul = nil
        autoMode = 0
        autoLogT = 0
        lastLoggedPose = ""
        lastPoseLogT = 0
        captureT = CACurrentMediaTime()
        specialEffectOverride = nil
        fovOverride = nil
        applyDebugEnvHooks()
        stageView?.renderRequest = makeRequest()
        startLink()
        maybeLogPose(force: true, tag: "start")
        dgLog("SearchScene: start place=\(place.rawValue) pose=\(pose.loc) yaw=\(pose.yaw) low=\(state.lowMode) win=\(state.searchWin) fov=\(f0(fovValue)) speed=\(f0(walkSpeedValue)) lookDegPerPt=\(String(format: "%.3f", Settings.shared.lookDegreesPerPoint)) invert=\(f0(Settings.shared.lookInvertFactor)) specialEffect=\(specialEffectsValue ? 1 : 0)")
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
        lookAccum = .zero
        router.clear()
        localTouchIds.removeAll()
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
            lookAccum = .zero
            router.reset()
        } else {
            // DGUI.cpp:222/231: re-entering walking stamps CaptureT and clears the mouse accumulator.
            captureT = CACurrentMediaTime()
            lookAccum = .zero
            router.reset()
            stickVec = .zero
        }
        stageView?.renderRequest = makeRequest()
    }

    func setControlEnabled(_ enabled: Bool) {
        let was = controlEnabled
        controlEnabled = enabled
        if enabled {
            if !was {
                // DGUI.cpp:222/230-231: bCaptured false->true stamps CaptureT and clears Moved;
                // DGSearch.cpp:67 drops look input for the first .25 s after that.
                captureT = CACurrentMediaTime()
                lookAccum = .zero
                router.reset()
                stickVec = .zero
            }
        } else {
            vel = .zero
            stickVec = .zero
            padMove = .zero
            padLook = .zero
            lookAccum = .zero
            router.reset()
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

    private var fovValue: Float { fovOverride ?? debugFOV ?? Settings.shared.searchFOV }
    private var walkSpeedValue: Float {
        // DGSearch.cpp:72: MaxWalkSpeed = 280 * clamp(SearchSpeed, 50, 130)/100 * W->Speed.
        // DG_WALKSPEED (debug hook) replaces the SearchSpeed setting factor, like the opening walk.
        Settings.searchBaseSpeed * (debugSpeedMul ?? Settings.shared.searchSpeedScale) * ownerSpeedMul
    }
    private var specialEffectsValue: Bool { specialEffectOverride ?? Settings.shared.specialEffect }
    private var walking: Bool { searchActive && !paused && controlEnabled }

    // MARK: H05 - pose telemetry (simulator /touch verification) + DG_WALK* debug hooks

    private func f1(_ v: Float) -> String { String(format: "%.1f", v) }
    private func f0(_ v: Float) -> String { String(format: "%.0f", v) }

    private func poseSummary() -> String {
        "yaw=\(f1(pose.yaw)) pitch=\(f1(pose.pitch)) pos=(\(f1(pose.loc.x)),\(f1(pose.loc.y)),\(f1(pose.loc.z)))"
    }

    /// Rate-limited pose log so `/touch` drags and movement are observable in dg.log.
    private func maybeLogPose(force: Bool = false, tag: String = "tick") {
        let sig = poseSummary()
        if !force && sig == lastLoggedPose { return }
        let now = CACurrentMediaTime()
        if !force && now - lastPoseLogT < poseLogInterval { return }
        lastPoseLogT = now
        lastLoggedPose = sig
        let sens = String(format: "%.3f", Settings.shared.lookDegreesPerPoint)
        dgLog("SearchScene: pose \(sig) fov=\(f0(fovValue)) speed=\(f0(walkSpeedValue)) lookDegPerPt=\(sens) inv=\(f0(Settings.shared.lookInvertFactor)) tag=\(tag)\n")
    }

    private func logTouchIgnored(remote: Bool, id: Int, p: CGPoint, phase: String) {
        let now = CACurrentMediaTime()
        guard now - lastTouchLogT >= 0.25 else { return }
        lastTouchLogT = now
        dgLog("SearchScene: touch \(phase) IGNORED id=\(id) remote=\(remote ? 1 : 0) p=(\(f0(Float(p.x))),\(f0(Float(p.y)))) walking=\(walking ? 1 : 0) active=\(searchActive ? 1 : 0) paused=\(paused ? 1 : 0) control=\(controlEnabled ? 1 : 0)\n")
    }

    private func logTouchBegan(id: Int, remote: Bool, p: CGPoint, job: DGInputRouter.Job?) {
        dgLog("SearchScene: touch began id=\(id) remote=\(remote ? 1 : 0) p=(\(f0(Float(p.x))),\(f0(Float(p.y)))) job=\(jobLabel(job)) walking=\(walking ? 1 : 0) bounds=\(f0(Float(bounds.width)))x\(f0(Float(bounds.height)))\n")
    }

    private func jobLabel(_ j: DGInputRouter.Job?) -> String {
        switch j {
        case .some(.walk): return "walk"
        case .some(.look): return "look"
        case .some(.menu): return "menu"
        case .some(.nothing): return "nothing"
        case .none: return "none"
        }
    }

    private func syncStick() { stickVec = router.stick }

    private func queueLook(dx: Float, dy: Float) {
        guard walking else { return }
        if dx == 0 && dy == 0 { return }
        lookAccum.x += dx
        lookAccum.y += dy
        consumeLookAccumulator()
    }

    /// DGTouch.cpp:66-67,76: fingers still down when walking stops belong to nothing (Finger.Job = Nothing).
    private func resetInputWhileNotWalking() {
        if !router.fingers.isEmpty || router.stick != .zero || stickVec != .zero || lookAccum != .zero {
            router.reset()
            stickVec = .zero
            lookAccum = .zero
        }
    }

    /// DGSearch.cpp:67: `if (U->Captured() && now > CaptureT + .25) L = U->Moved * .07 * Sens; U->Moved = 0;`
    private func consumeLookAccumulator() {
        let a = lookAccum
        lookAccum = .zero
        if a.x == 0 && a.y == 0 { return }
        guard CACurrentMediaTime() > captureT + 0.25 else { return }
        applyLook(dx: a.x, dy: a.y)
    }

    /// DG_WALKAUTO (same env name as the opening walk, debug-only): scripted slow turn + forward walk
    /// so a simulator run shows pose changes and rendering without sending /touch events.
    private func applyAutoHook(_ dt: Float) {
        guard autoMode != 0 else { return }
        padLook = SIMD2<Float>(0.02, 0)
        padMove = SIMD2<Float>(0.6, 0)
        autoLogT += dt
        if autoLogT >= 0.5 {
            autoLogT = 0
            maybeLogPose(force: true, tag: "auto")
        }
    }

    /// DG_WALKFOV / DG_WALKSPEED / DG_WALKPOS / DG_WALKLOOK / DG_WALKAUTO for the search scene.
    /// Applied after the place pose is set; `DG_WALKPOS` keeps the place's floor Z.
    private func applyDebugEnvHooks() {
        let env = ProcessInfo.processInfo.environment
        if let s = env["DG_WALKFOV"], let v = Float(s) {
            debugFOV = min(110, max(70, v))
            dgLog("SearchScene: hook DG_WALKFOV \(s) -> \(f0(debugFOV ?? v))\n")
        }
        if let s = env["DG_WALKSPEED"], let v = Float(s) {
            debugSpeedMul = max(0, v)
            dgLog("SearchScene: hook DG_WALKSPEED \(s) -> speed \(f0(walkSpeedValue))\n")
        }
        if let s = env["DG_WALKAUTO"], let v = Int(s) {
            autoMode = v
            dgLog("SearchScene: hook DG_WALKAUTO \(v) (scripted turn+walk sweep)\n")
        }
        if let cs = env["DG_WALKPOS"] {
            let p = cs.split(separator: ",").compactMap { Float($0) }
            if p.count >= 2 {
                let yaw = p.count > 2 ? p[2] : pose.yaw
                let pitch = min(Self.pitchLimit, max(-Self.pitchLimit, p.count > 3 ? p[3] : 0))
                pose = SearchPose(loc: SIMD3<Float>(p[0], p[1], pose.loc.z), yaw: yaw, pitch: pitch)
                vel = .zero
                dgLog("SearchScene: hook DG_WALKPOS \(cs) -> \(poseSummary()) z=place\n")
            }
        }
        if let lk = env["DG_WALKLOOK"] {
            let p = lk.split(separator: ",").compactMap { Float($0) }
            if p.count >= 2 {
                let y0 = pose.yaw, p0 = pose.pitch
                applyLook(dx: p[0], dy: p[1])
                dgLog("SearchScene: looktest dx=\(f1(p[0])) dy=\(f1(p[1])) yaw \(f1(y0))->\(f1(pose.yaw)) pitch \(f1(p0))->\(f1(pose.pitch))\n")
            }
        }
    }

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

    /// Mouse / touch drag look in mouse-accumulator points (dx right, dy down; DGTouch.cpp:56 /
    /// BarWalkController.applyLook). Original DGSearch.cpp:66-69: moved * .07 * (Steps[idx] * 3.75);
    /// pitch clamps to +/-89 with look invert.
    func applyLook(dx: Float, dy: Float) {
        let sens = Settings.shared.lookDegreesPerPoint
        let inv = Settings.shared.lookInvertFactor
        pose.yaw += dx * sens
        pose.pitch = min(Self.pitchLimit, max(-Self.pitchLimit, pose.pitch - dy * sens * inv))
        stageView?.renderRequest = makeRequest()
        maybeLogPose(tag: "look")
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
        router.reset()
        stickVec = .zero
        lookAccum = .zero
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
                applyAutoHook(dt)
                consumeLookAccumulator()
                applyGamepadLook(dt)
                stepMovement(dt)
            } else {
                vel = .zero
                resetInputWhileNotWalking()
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
            maybeLogPose()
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

    // MARK: local touches (H05: FDGTouch multi-finger router - left 42% walk stick, right drag look,
    // top-right menu corner, short tap; DGTouch.cpp:39-67)

    private static func remoteKey(_ id: Int) -> Int { -1 - id }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let now = CACurrentMediaTime()
        for t in touches {
            let oid = ObjectIdentifier(t)
            if localTouchIds[oid] != nil { continue }
            let p = t.location(in: self)
            guard walking else {
                logTouchIgnored(remote: false, id: 0, p: p, phase: "began")
                continue
            }
            let id = nextTouchId
            nextTouchId += 1
            localTouchIds[oid] = id
            let job = router.down(id: id, point: p, in: bounds.size, now: now)
            syncStick()
            logTouchBegan(id: id, remote: false, p: p, job: job)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            let p = t.location(in: self)
            guard let id = localTouchIds[ObjectIdentifier(t)] else {
                logTouchIgnored(remote: false, id: 0, p: p, phase: "moved")
                continue
            }
            let job = router.fingers[id]?.job
            let res = router.move(id: id, point: p, in: bounds.size)
            if job == .walk { syncStick() }
            queueLook(dx: Float(res.lookDelta.x), dy: Float(res.lookDelta.y))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches, cancelled: false) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { endTouches(touches, cancelled: true) }

    private func endTouches(_ touches: Set<UITouch>, cancelled: Bool) {
        let now = CACurrentMediaTime()
        for t in touches {
            guard let id = localTouchIds.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            let res = router.up(id: id, cancelled: cancelled, now: now)
            syncStick()
            handleUp(res, remote: false, id: id, p: t.location(in: self))
        }
    }

    // MARK: remote touch (live viewer relay: same FDGTouch router; ids mapped to negative keys)

    func dgRemoteTouchBegan(id: Int, point p: CGPoint) {
        guard walking else {
            logTouchIgnored(remote: true, id: id, p: p, phase: "began")
            return
        }
        let rid = Self.remoteKey(id)
        if router.fingers[rid] != nil { return }
        let job = router.down(id: rid, point: p, in: bounds.size)
        syncStick()
        logTouchBegan(id: id, remote: true, p: p, job: job)
    }

    func dgRemoteTouchMoved(id: Int, point p: CGPoint) {
        let rid = Self.remoteKey(id)
        guard let job = router.fingers[rid]?.job else {
            logTouchIgnored(remote: true, id: id, p: p, phase: "moved")
            return
        }
        let res = router.move(id: rid, point: p, in: bounds.size)
        if job == .walk { syncStick() }
        queueLook(dx: Float(res.lookDelta.x), dy: Float(res.lookDelta.y))
    }

    func dgRemoteTouchEnded(id: Int, point p: CGPoint, cancelled: Bool) {
        let rid = Self.remoteKey(id)
        let res = router.up(id: rid, cancelled: cancelled)
        syncStick()
        handleUp(res, remote: true, id: id, p: p)
    }

    /// FDGTouch::Up (DGTouch.cpp:63): short tap -> Menu key (WB_GameMenu) or LeftMouseButton (Examine).
    private func handleUp(_ res: DGInputRouter.UpResult, remote: Bool, id: Int, p: CGPoint) {
        switch res {
        case .none:
            break
        case .click:
            dgLog("SearchScene: tap click id=\(id) remote=\(remote ? 1 : 0) focus=\(focus) walking=\(walking ? 1 : 0)\n")
            confirmInteract()
        case .menu:
            dgLog("SearchScene: tap menu id=\(id) remote=\(remote ? 1 : 0) p=(\(f0(Float(p.x))),\(f0(Float(p.y))))\n")
            delegate?.searchSceneDidTapMenu(self)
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
