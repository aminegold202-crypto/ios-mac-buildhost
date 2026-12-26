import UIKit
import Metal
import MetalKit
import QuartzCore
import simd

// G02 - MTKView host for the independent Search renderer (SearchRenderer).
// The SearchSceneController owns walk/look/interaction and pushes one SearchRenderRequest per tick;
// this view only presents the latest request. Drawn in the same style as BarStageView
// (1920x1080 authored stage, contentScaleFactor 1) so the existing Flow stage can host it.

final class SearchStageView: MTKView, MTKViewDelegate {
    private(set) var renderer: SearchRenderer?
    /// Human-readable asset/scene status ("nil" = everything expected was loaded). Shown by the
    /// controller's status overlay when something required is missing from the bundle.
    private(set) var statusText: String?

    /// Latest frame request from SearchSceneController; `nil` stops drawing (search not active).
    var renderRequest: SearchRenderRequest? {
        didSet {
            // MTKView uses `isPaused`; idle the draw loop while there is no request to present.
            let idle = (renderRequest == nil)
            if isPaused != idle { isPaused = idle }
        }
    }

    private var loggedFirstFrame = false

    static func make() -> SearchStageView? {
        guard let dev = MTLCreateSystemDefaultDevice() else { return nil }
        let v = SearchStageView(frame: CGRect(x: 0, y: 0, width: 1920, height: 1080), device: dev)
        if let r = SearchRenderer.make(device: dev) {
            v.renderer = r
            v.statusText = r.statusText
        } else {
            // Missing scene data (bar/bar_layout.json, bar_assets.json, bar/pack/**) or a shader/pipeline
            // failure: keep the view so the controller can report the explicit unavailable state.
            v.statusText = "Search 3D scene unavailable: bundle bar/bar_layout.json, bar_assets.json and bar/pack/** could not be loaded (set DG_SEARCH_BARDIR on a dev host to override the folder)."
            dgLog("SearchStage: renderer unavailable (\(v.statusText ?? ""))")
        }
        v.configure()
        return v
    }

    private func configure() {
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        preferredFramesPerSecond = 60
        enableSetNeedsDisplay = false
        autoResizeDrawable = false
        clearColor = MTLClearColor(red: 0.012, green: 0.011, blue: 0.016, alpha: 1)
        delegate = self
        isMultipleTouchEnabled = false
        // SearchSceneController (superview) is the DGRemoteTouchable/touch handler: let touches pass through.
        isUserInteractionEnabled = false
        contentScaleFactor = 1.0
        layer.contentsScale = 1.0
        drawableSize = bounds.size
        isPaused = true // starts idle until the controller pushes the first request
        if let r = renderer {
            dgLog("SearchStage: renderer ready actors=\(r.loadedActors) drawables=\(r.drawableCount) status=\(r.statusText ?? "ok")")
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        // autoResizeDrawable is off (authored stage): keep the drawable in step with the hosted frame.
        let s = bounds.size
        if s.width > 0, s.height > 0, drawableSize != s { drawableSize = s }
    }

    // MARK: MTKViewDelegate

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let renderer = renderer, let req = renderRequest, let drawable = view.currentDrawable else { return }
        renderer.draw(request: req, drawable: drawable, drawableSize: view.drawableSize)
        if !loggedFirstFrame {
            loggedFirstFrame = true
            dgLog("SearchStage: first frame \(Int(view.drawableSize.width))x\(Int(view.drawableSize.height)) focus=\(req.focus) time=\(req.time)")
        }
    }
}
