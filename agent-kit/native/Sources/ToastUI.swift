import UIKit

// MARK: - G06: WB_AutoSaveToast (UDGDirector::SavedToast, DGMatch.cpp 553-561)
//
// "Autosaved" slides in at the lower left, stays 2.5 s after the last save and slides out.
// SavedToast(bNot): Id = ++ToastNo; the first toast creates Overlay("WB_AutoSaveToast", 90)
// HitTestInvisible and plays In; text SYS_AUTOSAVE_000 or "Not saved: safe mode is on";
// after 2.65 s, when still the current toast, Toast = null and Play Out; .31 s later drop.
// Rules.swift save_run() calls g06NotifySaveRun() -> g06ActiveSaveToast(false) while a
// BattleView owns the stage (UDGDirector::Mode == Match/Search).

final class G06AutoSaveToastController {
    private static var toastSeq = 0
    fileprivate static var live: G06AutoSaveToastController?

    let tree: WBTreeView
    weak var host: UIView?
    private(set) var dropped = false
    private var seq = 0
    private var enterPlayed = false

    /// UDGDirector::SavedToast(bNot). Reuses the live toast for the same host (same toast, new Id)
    /// or creates WB_AutoSaveToast above the host.
    @discardableResult
    static func show(host: UIView, notSaved: Bool = false) -> G06AutoSaveToastController? {
        if let cur = live, !cur.dropped, cur.host === host, cur.tree.superview != nil {
            cur.display(notSaved: notSaved)
            return cur
        }
        // A toast left over from another host must not stay on screen or keep the singleton alive.
        if let old = live, !old.dropped { old.drop() }
        guard let def = WBStore.shared.screen("WB_AutoSaveToast") else { return nil }
        let c = G06AutoSaveToastController(host: host, def: def)
        live = c
        c.display(notSaved: notSaved)
        return c
    }

    private init(host: UIView, def: WBScreenDef) {
        self.host = host
        self.tree = WBTreeView(screen: def)
        tree.frame = host.bounds
        tree.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // ESlateVisibility::HitTestInvisible.
        tree.isUserInteractionEnabled = false
        host.addSubview(tree)
        // The In/Out RenderOpacity tracks target "WB_AutoSaveToast"; WBTreeView.pose resolves that
        // root-widget name to rootView (see WBView.pose).
    }

    private func display(notSaved: Bool) {
        G06AutoSaveToastController.toastSeq += 1
        seq = G06AutoSaveToastController.toastSeq
        if !enterPlayed {
            enterPlayed = true
            tree.setVis(tree.rootView, 4)   // HitTestInvisible
            tree.play("In")
        }
        let msg = notSaved ? "Not saved: safe mode is on" : g06UI("SYS_AUTOSAVE_000")
        tree.setText("TextBlock_AutoSave", msg)
        let mySeq = seq
        dgLog("G06 AutoSaveToast show seq=\(mySeq) notSaved=\(notSaved ? 1 : 0) text=\(msg)\n")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.65) { [weak self] in
            guard let self = self, !self.dropped, self.seq == mySeq,
                  G06AutoSaveToastController.live === self else { return }
            // Toast = nullptr; W->Play("Out"); After(.31) Drop if still valid.
            G06AutoSaveToastController.live = nil
            self.tree.play("Out")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.31) { [weak self] in
                guard let self = self, !self.dropped, self.seq == mySeq else { return }
                self.drop()
            }
        }
    }

    /// UDGDirector::Drop / host teardown.
    func drop() {
        guard !dropped else { return }
        dropped = true
        tree.tickPaused = true
        tree.removeFromSuperview()
        if G06AutoSaveToastController.live === self { G06AutoSaveToastController.live = nil }
        dgLog("G06 AutoSaveToast dropped seq=\(seq)\n")
    }

    var isOpen: Bool { !dropped }
    var view: WBTreeView { tree }
}

/// Drop the live toast when its host leaves the stage (BattleView.cancelAll).
func g06AutoSaveToastDismiss() {
    G06AutoSaveToastController.live?.drop()
}
