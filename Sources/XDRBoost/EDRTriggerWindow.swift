import AppKit
import MetalKit

/// A 1×1-point, click-through window in the screen's bottom-left corner
/// (hidden by the rounded display corner) that shows HDR content.
/// Its presence makes macOS switch the display into EDR mode.
final class EDRTriggerWindow: NSWindow {
    init?(screen: NSScreen) {
        let rect = NSRect(x: screen.frame.minX, y: screen.frame.minY, width: 1, height: 1)
        super.init(contentRect: rect, styleMask: .borderless, backing: .buffered, defer: false)
        guard let view = EDRTriggerView(size: rect.size) else { return nil }
        contentView = view
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        setFrame(rect, display: true)
    }
}

private final class EDRTriggerView: MTKView, MTKViewDelegate {
    private let commandQueue: MTLCommandQueue

    init?(size: CGSize) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue() else { return nil }
        commandQueue = queue
        super.init(frame: CGRect(origin: .zero, size: size), device: device)
        delegate = self
        colorPixelFormat = .rgba16Float
        colorspace = CGColorSpace(name: CGColorSpace.extendedLinearDisplayP3)
        // A value above 1.0 is what asks macOS for EDR headroom.
        clearColor = MTLClearColor(red: 4, green: 4, blue: 4, alpha: 1)
        preferredFramesPerSecond = 5
        if let metalLayer = layer as? CAMetalLayer {
            metalLayer.wantsExtendedDynamicRangeContent = true
            metalLayer.isOpaque = false
        }
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        guard let pass = currentRenderPassDescriptor,
              let drawable = currentDrawable,
              let buffer = commandQueue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }
}
