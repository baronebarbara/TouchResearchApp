import UIKit
import ObjectiveC

final class TouchInterceptor {

    static var shared = TouchInterceptor()
    static var onTouchReceived: ((UITouch, UIEvent, UIView) -> Void)?

    private var isSetup = false

    func setup(handler: @escaping (UITouch, UIEvent, UIView) -> Void) {
        TouchInterceptor.onTouchReceived = handler

        guard !isSetup else { return }
        isSetup = true
        setupSwizzling()
    }

    func teardown() {
        isSetup = false
        TouchInterceptor.onTouchReceived = nil
    }

    private func setupSwizzling() {
        guard let originalMethod = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.sendEvent(_:))),
              let swizzledMethod = class_getInstanceMethod(UIWindow.self, #selector(UIWindow.poc_sendEvent(_:))) else {
            return
        }
        method_exchangeImplementations(originalMethod, swizzledMethod)
    }
}

extension UIWindow {

    @objc func poc_sendEvent(_ event: UIEvent) {
        poc_sendEvent(event)

        guard event.type == .touches,
              let touches = event.allTouches else { return }

        let relevantTouches = touches.filter { $0.phase == .began || $0.phase == .moved }

        for touch in relevantTouches {
            let view = touch.view ?? self
            TouchInterceptor.onTouchReceived?(touch, event, view)
        }
    }
}
