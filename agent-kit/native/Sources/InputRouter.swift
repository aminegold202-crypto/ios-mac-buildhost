import UIKit
import simd

// MARK: - Original touch constants (G14 / DGTouch.cpp)

/// Gesture rules ported from `reference/reflux-player/Player/Source/DrunkenGoddess/DGTouch.cpp`:
/// the on-foot controls (left 42% virtual stick, right look drag, top-right menu corner, short tap).
/// Values are "points of a 1080 line picture" (DGTouch.cpp:21-22) and are scaled by
/// `DGInputRouter.scale(for:)` = min(w/1920, h/1080) (DGTouch.cpp:37).
enum DGInputRules {
    /// DGTouch.cpp:21 — full speed at Reach (outer ring radius / knob clamp).
    static let reach: CGFloat = 130
    /// DGTouch.cpp:21 — a tap may wander by Dead (design points) and still click.
    static let dead: CGFloat = 14
    /// DGTouch.cpp:22 — menu corner centre, from the top right corner.
    static let menuAt = CGPoint(x: 90, y: 80)
    /// DGTouch.cpp:22/44 — menu circle radius; hit radius is MenuR * 1.4 * S.
    static let menuR: CGFloat = 46
    static let menuHitScale: CGFloat = 1.4
    /// DGTouch.cpp:45 — P.X < Sz.X * .42 and no finger currently walking.
    static let walkRegionFraction: CGFloat = 0.42
    /// DGTouch.cpp:54 — |V| < .15 gives no stick input (V = clamp(Off / Reach, 1)).
    static let stickDeadZone: CGFloat = 0.15
    /// DGTouch.cpp:56 — touch look adds By / S * .6 to the mouse accumulator (UDGUI::Moved).
    static let lookSwipeGain: CGFloat = 0.6
    /// DGTouch.cpp:63 — short tap: down for less than .4 s and not moved beyond Dead.
    static let tapMaxDuration: CFTimeInterval = 0.4
    /// DGTouch.cpp:37 — design picture size used by Area()/Scale.
    static let designSize = CGSize(width: 1920, height: 1080)
}

// MARK: - Multi-finger touch router (DGTouch.cpp)

/// State machine for the original finger table `FDGTouch::Fingers`: a finger is assigned one Job
/// when it comes down (Menu corner > Walk if the left 42% and no walker finger > Look if none;
/// otherwise it belongs to nothing, DGTouch.cpp:39-48) and keeps it until it lifts.
final class DGInputRouter {
    enum Job: Int { case nothing = 0, walk, look, menu }
    struct Finger {
        var from: CGPoint
        var at: CGPoint
        var t: CFTimeInterval
        var job: Job
        var moved: Bool
    }
    struct MoveResult {
        var stick: SIMD2<Float>
        var lookDelta: CGPoint
    }
    enum UpResult {
        case none
        case click(CGPoint)
        case menu(CGPoint)
    }

    private(set) var fingers: [Int: Finger] = [:]
    /// (forward, right) in -1...1, DGTouch.cpp:30/54 `Stick = (-V.Y, V.X)`; zero in the dead zone.
    private(set) var stick = SIMD2<Float>(0, 0)
    /// Knob offset from the finger-down point in design points (DGTouch.cpp:95, clamped to Reach).
    private(set) var stickKnob = CGPoint.zero

    var hasWalk: Bool { fingers.values.contains { $0.job == .walk } }
    /// Only one finger can hold the Walk job (Down checks `!Has(Walk)`), so this is unambiguous.
    var walkFrom: CGPoint? { fingers.values.first { $0.job == .walk }?.from }

    /// DGTouch.cpp:37 `Scale = min(Size.X / 1920, Size.Y / 1080); return Scale > 0;`
    static func scale(for size: CGSize) -> CGFloat {
        guard size.width > 0, size.height > 0 else { return 0 }
        return min(size.width / DGInputRules.designSize.width, size.height / DGInputRules.designSize.height)
    }

    private func has(_ job: Job) -> Bool { fingers.values.contains { $0.job == job } }

    /// DGTouch.cpp:39-48 Down. Returns the assigned job (nil when the area is unusable).
    @discardableResult
    func down(id: Int, point: CGPoint, in size: CGSize, now: CFTimeInterval = CACurrentMediaTime()) -> Job? {
        let s = Self.scale(for: size)
        guard s > 0 else { return nil }
        var f = Finger(from: point, at: point, t: now, job: .nothing, moved: false)
        let menuCenter = CGPoint(x: size.width - DGInputRules.menuAt.x * s, y: DGInputRules.menuAt.y * s)
        if hypot(point.x - menuCenter.x, point.y - menuCenter.y) < DGInputRules.menuR * DGInputRules.menuHitScale * s {
            f.job = .menu
        } else if point.x < size.width * DGInputRules.walkRegionFraction && !has(.walk) {
            f.job = .walk
            stick = .zero
            stickKnob = .zero
        } else if !has(.look) {
            f.job = .look
        }
        fingers[id] = f
        return f.job
    }

    /// DGTouch.cpp:49-58 Move. `lookDelta` is the amount added to the original mouse accumulator
    /// (`U->Moved += By / S * .6`), i.e. in pointer points of the 1080-line picture.
    @discardableResult
    func move(id: Int, point: CGPoint, in size: CGSize) -> MoveResult {
        var res = MoveResult(stick: stick, lookDelta: .zero)
        let s = Self.scale(for: size)
        guard s > 0, var f = fingers[id] else { return res }
        let off = CGPoint(x: (point.x - f.from.x) / s, y: (point.y - f.from.y) / s)
        if hypot(off.x, off.y) > DGInputRules.dead { f.moved = true }
        switch f.job {
        case .walk:
            var v = CGPoint(x: off.x / DGInputRules.reach, y: off.y / DGInputRules.reach)
            let m = hypot(v.x, v.y)
            if m > 1 { v.x /= m; v.y /= m }
            if hypot(v.x, v.y) < DGInputRules.stickDeadZone {
                stick = .zero
            } else {
                stick = SIMD2<Float>(Float(-v.y), Float(v.x))
            }
            // DGTouch.cpp:95 knob: K = clamp((At - From) / S, Reach)
            let km = hypot(off.x, off.y)
            stickKnob = km > DGInputRules.reach
                ? CGPoint(x: off.x * DGInputRules.reach / km, y: off.y * DGInputRules.reach / km)
                : off
            res.stick = stick
        case .look:
            let by = CGPoint(x: (point.x - f.at.x) / s, y: (point.y - f.at.y) / s)
            if f.moved {
                res.lookDelta = CGPoint(x: by.x * DGInputRules.lookSwipeGain, y: by.y * DGInputRules.lookSwipeGain)
            }
        default:
            break
        }
        f.at = point
        fingers[id] = f
        return res
    }

    /// DGTouch.cpp:59-65 Up. A successful tap is a finger that never moved beyond Dead and was
    /// down less than .4 s: Menu sends Tab, every other job sends LeftMouseButton.
    /// UIKit touch cancellation (call/phoning interruption) never fires a tap.
    @discardableResult
    func up(id: Int, cancelled: Bool = false, now: CFTimeInterval = CACurrentMediaTime()) -> UpResult {
        guard let f = fingers.removeValue(forKey: id) else { return .none }
        if f.job == .walk {
            stick = .zero
            stickKnob = .zero
        }
        guard !cancelled else { return .none }
        if !f.moved && now - f.t < DGInputRules.tapMaxDuration {
            return f.job == .menu ? .menu(f.at) : .click(f.at)
        }
        return .none
    }

    /// DGTouch.cpp:67 Reset: fingers still down when a dialogue or menu comes up belong to
    /// nothing any more, but must not press anything in it either.
    func reset() {
        for (id, var f) in fingers {
            f.job = .nothing
            fingers[id] = f
        }
        stick = .zero
        stickKnob = .zero
    }

    /// Drops every finger (view removed / app suspended).
    func clear() {
        fingers.removeAll()
        stick = .zero
        stickKnob = .zero
    }
}

// MARK: - Global last-pointer tracking (DGTouch::Last / DGTouch::Pointer)

/// Original `FDGTouch::Last` (DGTouch.h:26-28) is the last finger position in picture points;
/// `FDGTouch::Pointer` (DGTouch.cpp:70) returns it for world-space widgets (DGMatch.cpp:187
/// bottle pointing). Stored in window points so any view can `convert(_:from: nil)` it.
final class DGTouchPointer {
    static let shared = DGTouchPointer()
    private(set) var windowPoint: CGPoint?
    private(set) var updatedAt: CFTimeInterval = 0

    func noteTouch(at p: CGPoint) {
        windowPoint = p
        updatedAt = CACurrentMediaTime()
    }

    /// Remote viewer touches bypass UIWindow.sendEvent; convert stage points to window points.
    func noteRemoteTouch(stagePoint p: CGPoint, in stage: UIView) {
        noteTouch(at: stage.convert(p, to: nil))
    }

    func clear() {
        windowPoint = nil
    }
}

/// UIWindow subclass that records every local touch position before UIKit dispatches it, so
/// `DGTouchPointer` mirrors the original `FDGTouch::Seen` for game-code consumers.
/// Uses only public UIKit API (iOS 16 safe).
final class DGWindow: UIWindow {
    override func sendEvent(_ event: UIEvent) {
        if let all = event.allTouches {
            for t in all {
                DGTouchPointer.shared.noteTouch(at: t.location(in: self))
            }
        }
        super.sendEvent(event)
    }
}
