import SwiftUI
import UIKit

/// Receives touch samples directly, without waiting for a drag recognizer.
struct BoardTouchSurface: UIViewRepresentable {
    let cell: CGFloat
    let send: (String) -> Void

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.isMultipleTouchEnabled = false
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.cell = cell
        view.send = send
    }

    static func dismantleUIView(_ view: TouchView, coordinator: ()) {
        view.reset()
        view.send = nil
    }

    final class TouchView: UIView {
        var cell: CGFloat = 1
        var send: ((String) -> Void)?
        private var tracked: UITouch?
        private var origin = CGPoint.zero
        private var gesture = BoardSwipe()

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard tracked == nil, let touch = touches.first else { return }
            tracked = touch
            origin = touch.location(in: self)
            _ = gesture.update(translation: .zero, time: time(of: touch), cell: cell)
        }

        override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = tracked, touches.contains(touch) else { return }
            let commands = gesture.update(translation: offset(of: touch), time: time(of: touch), cell: cell)
            for command in commands { send?(command) }
        }

        override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
            guard let touch = tracked, touches.contains(touch) else { return }
            let commands = gesture.finish(translation: offset(of: touch), time: time(of: touch), cell: cell)
            reset()
            for command in commands { send?(command) }
        }

        override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let touch = tracked, touches.contains(touch) { reset() }
        }

        func reset() {
            tracked = nil
            gesture = BoardSwipe()
        }

        private func offset(of touch: UITouch) -> CGSize {
            let point = touch.location(in: self)
            return CGSize(width: point.x - origin.x, height: point.y - origin.y)
        }

        private func time(of touch: UITouch) -> Date {
            Date(timeIntervalSinceReferenceDate: touch.timestamp)
        }
    }
}
