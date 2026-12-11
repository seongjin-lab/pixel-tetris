import SwiftUI
import UIKit

/// One uninterrupted game surface. UIKit delivers samples before SwiftUI's drag threshold.
struct BoardTouchSurface: UIViewRepresentable {
    let cell: CGFloat
    let drawsTrail: Bool
    let skin: TrailSkin
    var onContact: ((Bool) -> Void)? = nil
    let send: (String) -> Void

    func makeUIView(context: Context) -> TouchView { TouchView() }

    func updateUIView(_ view: TouchView, context: Context) {
        if view.drawsTrail != drawsTrail { view.reset() }
        view.cell = cell
        view.drawsTrail = drawsTrail
        view.skin = skin
        view.onContact = onContact
        view.send = send
    }

    static func dismantleUIView(_ view: TouchView, coordinator: ()) {
        view.onContact = nil
        view.reset()
        view.send = nil
    }

    final class TouchView: UIView {
        var cell: CGFloat = 1
        var drawsTrail = true
        var skin = TrailSkin.white { didSet { ink.skin = skin } }
        var onContact: ((Bool) -> Void)?
        var send: ((String) -> Void)?
        private var tracked: UITouch?
        private var origin = CGPoint.zero
        private var gesture = BoardSwipe()
        private var trail = SwipeTrail()
        private let ink = InkView()

        init() {
            super.init(frame: .zero)
            isAccessibilityElement = false
            isMultipleTouchEnabled = false
            ink.isOpaque = false
            ink.isUserInteractionEnabled = false
            ink.backgroundColor = .clear
            ink.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            addSubview(ink)
        }

        required init?(coder: NSCoder) { nil }

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard tracked == nil, let touch = touches.first else { return }
            tracked = touch
            onContact?(true)
            origin = touch.location(in: self)
            if drawsTrail {
                ink.begin(at: origin, time: touch.timestamp)
                trail.begin(at: origin, time: touch.timestamp)
            }
            _ = gesture.update(translation: .zero, time: time(of: touch), cell: cell)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = tracked, touches.contains(touch) else { return }
            addInk(from: touch, event: event)
            // Coalesced samples are visual only. Preserve existing game-input cadence.
            for command in gesture.update(translation: offset(of: touch), time: time(of: touch), cell: cell) {
                send?(command)
            }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = tracked, touches.contains(touch) else { return }
            addInk(from: touch, event: event)
            let commands = gesture.finish(translation: offset(of: touch), time: time(of: touch), cell: cell)
            if drawsTrail { ink.release() }
            clearInput()
            for command in commands { send?(command) }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let touch = tracked, touches.contains(touch) { reset() }
        }

        func reset() {
            clearInput()
            ink.clear()
        }

        private func clearInput() {
            if tracked != nil { onContact?(false) }
            tracked = nil
            gesture = BoardSwipe()
        }

        private func addInk(from touch: UITouch, event: UIEvent?) {
            guard drawsTrail else { return }
            for sample in event?.coalescedTouches(for: touch) ?? [touch] {
                let point = sample.location(in: self)
                trail.append(point, time: sample.timestamp)
                if trail.isVisible { ink.sample(point, time: sample.timestamp) }
            }
            ink.update(points: trail.points)
        }

        private func offset(of touch: UITouch) -> CGSize {
            let point = touch.location(in: self)
            return CGSize(width: point.x - origin.x, height: point.y - origin.y)
        }

        private func time(of touch: UITouch) -> Date {
            Date(timeIntervalSinceReferenceDate: touch.timestamp)
        }
    }

    private final class InkView: UIView {
        var skin = TrailSkin.white { didSet { if oldValue != skin { setNeedsDisplay() } } }
        private var points: [CGPoint] = []
        private var mesh: TrailRibbon?
        private var dirty = false
        private var displayLink: CADisplayLink?
        private var field = SwipeSparkField()
        private var previous: (point: CGPoint, time: TimeInterval)?
        private var lastMotion = 0.0
        private var releaseAt: TimeInterval?
        private var frameTime = 0.0
        private var ribbonAlpha: CGFloat = 0

        private final class DisplayTarget: NSObject {
            weak var ink: InkView?
            init(_ ink: InkView) { self.ink = ink }
            @objc func frame(_ link: CADisplayLink) {
                guard let ink else { link.invalidate(); return }
                ink.advance(now: CACurrentMediaTime())
            }
        }

        func begin(at point: CGPoint, time: TimeInterval) {
            clear()
            previous = (point, time)
        }

        func sample(_ point: CGPoint, time: TimeInterval) {
            guard let previous else { self.previous = (point, time); return }
            let duration = time - previous.time
            let distance = hypot(point.x - previous.point.x, point.y - previous.point.y)
            guard duration > 0, distance >= 0.7 else { return }
            self.previous = (point, time)
            let now = CACurrentMediaTime()
            lastMotion = now
            field.emit(from: previous.point, to: point, duration: duration, at: now,
                       intensity: skin == .ember ? 1.0 : (skin == .prism ? 0.62 : 0.42))
        }

        func update(points: [CGPoint]) {
            guard points.count > 1 || !self.points.isEmpty, self.points != points else { return }
            self.points = points
            dirty = true
            lastMotion = CACurrentMediaTime()
            startFrames()
        }

        func release() {
            releaseAt = CACurrentMediaTime()
            if mesh != nil || dirty || !field.particles.isEmpty { startFrames() }
        }

        func clear() {
            displayLink?.invalidate()
            displayLink = nil
            points.removeAll(keepingCapacity: true)
            mesh = nil
            field.clear()
            previous = nil
            releaseAt = nil
            dirty = false
            ribbonAlpha = 0
            setNeedsDisplay()
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window == nil { clear() }
        }

        private func startFrames() {
            guard displayLink == nil, let window else { return }
            let refresh = Float(window.windowScene?.screen.maximumFramesPerSecond ?? 60)
            let link = CADisplayLink(target: DisplayTarget(self), selector: #selector(DisplayTarget.frame(_:)))
            link.preferredFrameRateRange = CAFrameRateRange(minimum: min(refresh, 60), maximum: refresh, preferred: refresh)
            link.add(to: .main, forMode: .common)
            displayLink = link
            advance(now: CACurrentMediaTime())
        }

        private func advance(now: TimeInterval) {
            frameTime = now
            if dirty {
                mesh = TrailRibbon(points)
                dirty = false
            }
            field.prune(at: now)
            let fadeStart = releaseAt ?? (lastMotion + 0.095)
            let left = CGFloat(max(0, 1 - max(0, now - fadeStart) / 0.255))
            ribbonAlpha = left * left
            setNeedsDisplay()
            if ribbonAlpha <= 0 && field.particles.isEmpty {
                displayLink?.invalidate()
                displayLink = nil
            }
        }

        override func draw(_ rect: CGRect) {
            guard let context = UIGraphicsGetCurrentContext() else { return }
            if ribbonAlpha > 0 { mesh?.draw(skin: skin, opacity: ribbonAlpha, in: context) }
            let scale = window?.windowScene?.screen.scale ?? contentScaleFactor
            TrailRibbon.drawSparks(field.particles, skin: skin, time: frameTime, scale: scale, in: context)
        }
    }
}

struct TrailSwatch: View {
    let skin: TrailSkin
    var body: some View {
        Canvas { context, size in
            let points = (0...14).map { i -> CGPoint in
                let t = CGFloat(i) / 14
                return CGPoint(x: size.width * (0.08 + t * 0.84),
                               y: size.height * (0.67 - 0.32 * t + 0.15 * sin(t * .pi * 2)))
            }
            context.withCGContext { TrailRibbon(points, widthScale: 0.37)?.draw(skin: skin, opacity: 1, in: $0) }
        }
    }
}

/// Four cached vector silhouettes replace per-segment shadow passes.
struct TrailRibbon {
    let bloom, rim, body, core, railA, railB: CGPath
    let tip, tail: CGPoint

    init?(_ points: [CGPoint], widthScale: CGFloat = 1) {
        guard points.count > 1 else { return nil }
        tail = points[0]
        tip = points[points.count - 1]
        var curve = [points[0]]
        curve.reserveCapacity(points.count * 2)
        for (a, b) in zip(points, points.dropFirst()) {
            curve.append(CGPoint(x: a.x * 0.76 + b.x * 0.24, y: a.y * 0.76 + b.y * 0.24))
            curve.append(CGPoint(x: a.x * 0.24 + b.x * 0.76, y: a.y * 0.24 + b.y * 0.76))
        }
        curve.append(tip)
        let last = curve.count - 1
        let spine = curve.indices.map { i -> (point: CGPoint, normal: CGVector, taper: CGFloat) in
            let a = curve[max(0, i - 1)], b = curve[min(last, i + 1)]
            let dx = b.x - a.x, dy = b.y - a.y
            let len = max(0.01, hypot(dx, dy))
            let t = CGFloat(i) / CGFloat(last)
            return (curve[i], CGVector(dx: -dy / len, dy: dx / len), pow(t, 0.62))
        }
        func ribbon(_ width: CGFloat, offset: CGFloat = 0) -> CGPath {
            let path = CGMutablePath()
            func side(_ i: Int, _ sign: CGFloat) -> CGPoint {
                let (p, n, t) = spine[i]
                let d = (offset + sign * width * 0.5) * widthScale * max(0.035, t)
                return CGPoint(x: p.x + n.dx * d, y: p.y + n.dy * d)
            }
            path.move(to: side(0, 1))
            for i in 1...last { path.addLine(to: side(i, 1)) }
            let n = spine[last].normal
            let r = width * widthScale * 0.5
            let end = CGPoint(x: curve[last].x - n.dy * r * 1.5 + n.dx * offset * widthScale,
                              y: curve[last].y + n.dx * r * 1.5 + n.dy * offset * widthScale)
            path.addQuadCurve(to: side(last, -1), control: end)
            for i in stride(from: last - 1, through: 0, by: -1) { path.addLine(to: side(i, -1)) }
            path.closeSubpath()
            return path
        }
        bloom = ribbon(27)
        rim = ribbon(18)
        body = ribbon(11.5)
        core = ribbon(4.5)
        railA = ribbon(2.1, offset: -3.4)
        railB = ribbon(2.1, offset: 3.4)
    }

    private static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    private static let prism = CGGradient(colorsSpace: space, colors: [
        UIColor(red: 0.55, green: 0.30, blue: 1, alpha: 0.04).cgColor,
        UIColor(red: 0.96, green: 0.29, blue: 0.83, alpha: 0.84).cgColor,
        UIColor(red: 0.37, green: 0.89, blue: 1, alpha: 1).cgColor
    ] as CFArray, locations: [0, 0.48, 1])!
    private static let ember = CGGradient(colorsSpace: space, colors: [
        UIColor(red: 0.88, green: 0.10, blue: 0.06, alpha: 0.10).cgColor,
        UIColor(red: 1, green: 0.35, blue: 0.07, alpha: 0.94).cgColor,
        UIColor(red: 1, green: 0.89, blue: 0.48, alpha: 1).cgColor
    ] as CFArray, locations: [0, 0.53, 1])!

    private static func tint(_ skin: TrailSkin) -> UIColor {
        switch skin {
        case .white: UIColor(red: 0.61, green: 0.80, blue: 1, alpha: 1)
        case .mint: UIColor(red: 0.39, green: 1, blue: 0.77, alpha: 1)
        case .ember: UIColor(red: 1, green: 0.42, blue: 0.085, alpha: 1)
        case .prism: UIColor(red: 0.81, green: 0.43, blue: 1, alpha: 1)
        }
    }

    func draw(skin: TrailSkin, opacity: CGFloat, in c: CGContext) {
        let tint = Self.tint(skin)
        func fill(_ path: CGPath, _ color: UIColor, _ alpha: CGFloat) {
            c.setFillColor(color.withAlphaComponent(alpha * opacity).cgColor)
            c.addPath(path)
            c.fillPath()
        }
        c.saveGState()
        defer { c.restoreGState() }
        fill(bloom, tint, 0.11)
        fill(rim, tint, 0.24)
        if skin == .ember || skin == .prism, hypot(tip.x - tail.x, tip.y - tail.y) >= 2 {
            c.saveGState()
            c.addPath(body)
            c.clip()
            c.setAlpha(opacity)
            c.drawLinearGradient(skin == .ember ? Self.ember : Self.prism, start: tail, end: tip,
                                 options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
            c.restoreGState()
        } else {
            fill(body, skin == .white ? .white : tint, skin == .mint ? 0.38 : 0.73)
        }
        if skin == .mint {
            fill(railA, .white, 0.97)
            fill(railB, .white, 0.89)
        } else {
            fill(core, .white, 0.98)
        }
    }

    static func drawSparks(_ particles: [SwipeSpark], skin: TrailSkin, time: TimeInterval,
                           scale: CGFloat, in c: CGContext) {
        guard !particles.isEmpty else { return }
        let accent = skin == .white
            ? UIColor(red: 1, green: 0.66, blue: 0.36, alpha: 1)
            : tint(skin)
        c.saveGState()
        defer { c.restoreGState() }
        c.setLineCap(.round)
        func pixel(_ value: CGFloat) -> CGFloat { (value * scale).rounded() / scale }
        for spark in particles {
            let p = spark.position(at: time), past = spark.position(at: time - 0.032)
            let alpha = spark.opacity(at: time)
            let size = max(1 / scale, pixel(spark.size * (0.56 + 0.44 * alpha)))
            let light = spark.heat > 0.40 ? UIColor.white : accent
            c.setStrokeColor(accent.withAlphaComponent(0.64 * alpha).cgColor)
            c.setLineWidth(max(1 / scale, size * 0.55))
            c.beginPath()
            c.move(to: past)
            c.addLine(to: p)
            c.strokePath()
            c.setFillColor(light.withAlphaComponent(alpha).cgColor)
            c.fill(CGRect(x: pixel(p.x - size / 2), y: pixel(p.y - size / 2), width: size, height: size))
        }
    }
}
