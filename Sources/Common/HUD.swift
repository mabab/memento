import AppKit

final class HUD: NSVisualEffectView {
    init(frame: NSRect, radius: CGFloat) {
        super.init(frame: frame)
        material = .hudWindow
        state = .active
        blendingMode = .behindWindow
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.cornerRadius = radius
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
