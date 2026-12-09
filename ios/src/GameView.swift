import SwiftUI
import Metal

final class MetalGameView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    let controls = TouchControlsView()
    override init(frame: CGRect) {
        super.init(frame: frame)
        metalLayer.device = MTLCreateSystemDefaultDevice()
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = false
        metalLayer.isOpaque = true
        addSubview(controls)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = window?.screen.scale ?? UIScreen.main.scale
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        controls.frame = bounds
        NFSGameBridge.resizeWidth(UInt32(metalLayer.drawableSize.width), height: UInt32(metalLayer.drawableSize.height))
    }
}

struct GameSurface: UIViewRepresentable {
    let source: URL
    let failed: (String) -> Void
    func makeUIView(context: Context) -> MetalGameView {
        let view = MetalGameView()
        DispatchQueue.main.async {
            view.layoutIfNeeded()
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            do {
                try NFSGameBridge.start(game: source, documents: documents, layer: view.metalLayer)
            } catch { failed(error.localizedDescription) }
        }
        return view
    }
    func updateUIView(_ uiView: MetalGameView, context: Context) {}
}
