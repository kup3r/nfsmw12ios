import UIKit

// One touch owns one control until release/cancel. Independent fingers support
// steering + throttle + nitro or camera at the same time, without gesture conflicts.
final class TouchControlsView: UIView {
    private enum Control: Int { case leftStick, rightStick, gas, brake, a, b, x, y, l, r, plus, minus, up, down, left, right }
    private var regions: [Control: CGRect] = [:]
    private var fingers: [UITouch: Control] = [:]
    private var left = CGPoint.zero
    private var right = CGPoint.zero
    private var observer: NSObjectProtocol?
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isOpaque = false
        isMultipleTouchEnabled = true
        observer = NotificationCenter.default.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in self?.reset() }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is unsupported") }
    deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
    override func layoutSubviews() {
        super.layoutSubviews()
        reset()
        let inset = safeAreaInsets
        let w = bounds.width, h = bounds.height
        let unit = min(CGFloat(52), h * 0.13)
        let radius = unit * 1.1
        let lx = inset.left + radius + 22, ly = h - inset.bottom - radius - 18
        regions = [.leftStick: CGRect(x: lx - radius, y: ly - radius, width: radius * 2, height: radius * 2),
                   .rightStick: CGRect(x: w * 0.60 - radius, y: h * 0.45 - radius, width: radius * 2, height: radius * 2)]
        func place(_ c: Control, _ x: CGFloat, _ y: CGFloat, _ wide: CGFloat = 1) {
            regions[c] = CGRect(x: x, y: y, width: unit * wide, height: unit)
        }
        let edge = w - inset.right - 18
        place(.gas, edge - unit * 1.3, h - inset.bottom - unit - 18, 1.3)
        place(.brake, edge - unit * 2.8, h - inset.bottom - unit - 18, 1.3)
        place(.a, edge - unit, h * 0.55)
        place(.b, edge - unit * 2.1, h * 0.55 + unit * 0.65)
        place(.x, edge - unit * 2.1, h * 0.55 - unit * 0.65)
        place(.y, edge - unit * 3.2, h * 0.55)
        place(.l, inset.left + 22, inset.top + 14, 1.4)
        place(.r, edge - unit * 1.4, inset.top + 14, 1.4)
        place(.minus, w / 2 - unit * 1.2, inset.top + 14)
        place(.plus, w / 2 + unit * 0.2, inset.top + 14)
        let dx = inset.left + 20, dy = max(h * 0.22, inset.top + unit * 1.6), d = unit * 0.65
        regions[.up] = CGRect(x: dx + d, y: dy, width: d, height: d)
        regions[.left] = CGRect(x: dx, y: dy + d, width: d, height: d)
        regions[.right] = CGRect(x: dx + d * 2, y: dy + d, width: d, height: d)
        regions[.down] = CGRect(x: dx + d, y: dy + d * 2, width: d, height: d)
    }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let point = touch.location(in: self)
            if let c = regions.keys.sorted(by: { $0.rawValue < $1.rawValue }).first(where: { regions[$0]!.contains(point) && !fingers.values.contains($0) }) {
                fingers[touch] = c; move(touch, c)
            }
        }
        publish()
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { if let c = fingers[touch] { move(touch, c) } }; publish()
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { release(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { release(touches) }
    private func release(_ touches: Set<UITouch>) {
        for t in touches {
            if fingers[t] == .leftStick { left = .zero }
            if fingers[t] == .rightStick { right = .zero }
            fingers.removeValue(forKey: t)
        }
        publish()
    }
    private func move(_ touch: UITouch, _ c: Control) {
        guard c == .leftStick || c == .rightStick, let r = regions[c] else { return }
        let p = touch.location(in: self), radius = r.width * 0.36
        var x = (p.x - r.midX) / radius, y = -(p.y - r.midY) / radius
        let length = max(1, sqrt(x * x + y * y)); x /= length; y /= length
        if abs(x) < 0.08 { x = 0 }; if abs(y) < 0.08 { y = 0 }
        if c == .leftStick { left = CGPoint(x: x, y: y) } else { right = CGPoint(x: x, y: y) }
    }
    private func reset() { fingers.removeAll(); left = .zero; right = .zero; publish() }
    private func publish() {
        let held = Set(fingers.values)
        let bits: [(Control, UInt32)] = [(.a,0x8000),(.b,0x4000),(.x,0x2000),(.y,0x1000),(.up,0x0200),(.down,0x0100),(.left,0x0800),(.right,0x0400),(.l,0x0020),(.r,0x0010),(.plus,0x0008),(.minus,0x0004)]
        let buttons = bits.reduce(UInt32(0)) { $0 | (held.contains($1.0) ? $1.1 : 0) }
        NFSGameBridge.setTouchButtons(buttons, leftX: Float(left.x), leftY: Float(left.y), rightX: Float(right.x), rightY: Float(right.y), brake: held.contains(.brake) ? 1 : 0, throttle: held.contains(.gas) ? 1 : 0)
        setNeedsDisplay()
    }
    override func draw(_ rect: CGRect) {
        let held = Set(fingers.values)
        let labels: [Control: String] = [.gas:"GAS / ZR",.brake:"BRAKE / ZL",.a:"A",.b:"B",.x:"X",.y:"Y",.l:"L",.r:"R",.plus:"+",.minus:"−",.up:"▲",.down:"▼",.left:"◀",.right:"▶"]
        for (control, frame) in regions {
            let isStick = control == .leftStick || control == .rightStick
            let path = UIBezierPath(roundedRect: frame, cornerRadius: isStick ? frame.width / 2 : 12)
            (held.contains(control) ? UIColor.systemRed.withAlphaComponent(0.55) : UIColor.black.withAlphaComponent(0.3)).setFill(); path.fill()
            UIColor.white.withAlphaComponent(0.4).setStroke(); path.lineWidth = 1.5; path.stroke()
            if isStick {
                let axis = control == .leftStick ? left : right
                let size = frame.width * 0.4
                let knob = CGRect(x: frame.midX + axis.x * frame.width * 0.36 - size / 2, y: frame.midY - axis.y * frame.height * 0.36 - size / 2, width: size, height: size)
                UIColor.white.withAlphaComponent(0.55).setFill(); UIBezierPath(ovalIn: knob).fill()
            } else if let text = labels[control] {
                let attributes: [NSAttributedString.Key: Any] = [.font:UIFont.monospacedSystemFont(ofSize: control == .gas || control == .brake ? 10 : 16, weight: .bold),.foregroundColor:UIColor.white.withAlphaComponent(0.85)]
                let size = (text as NSString).size(withAttributes: attributes)
                (text as NSString).draw(at: CGPoint(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2), withAttributes: attributes)
            }
        }
    }
}
