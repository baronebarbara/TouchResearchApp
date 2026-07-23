import UIKit
import ReplayKit

protocol ScreenCaptureProviding: AnyObject {
    var isCaptured: Bool { get }
    var sceneCaptureActive: Bool { get }
    var isReplayKitRecording: Bool { get }
    var isReplayKitBroadcasting: Bool { get }
    var onCaptureStateChanged: ((Bool) -> Void)? { get set }
}

final class UIScreenCaptureMonitor: ScreenCaptureProviding {

    private(set) var isCaptured: Bool = false {
        didSet {
            guard isCaptured != oldValue else { return }
            onCaptureStateChanged?(isCaptured)
        }
    }

    var sceneCaptureActive: Bool {
        if #available(iOS 17.0, *) {
            guard let windowScene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }),
                  let window = windowScene.windows.first(where: { $0.isKeyWindow })
                    ?? windowScene.windows.first else {
                return false
            }
            return window.traitCollection.sceneCaptureState == .active
        }
        return false
    }

    var isReplayKitRecording: Bool {
        RPScreenRecorder.shared().isRecording
    }

    var isReplayKitBroadcasting: Bool {
        RPScreenRecorder.shared().isRecording
    }

    var onCaptureStateChanged: ((Bool) -> Void)?

    private var notificationObserver: NSObjectProtocol?

    init() {
        isCaptured = UIScreen.main.isCaptured

        notificationObserver = NotificationCenter.default.addObserver(
            forName: UIScreen.capturedDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.isCaptured = UIScreen.main.isCaptured
        }
    }

    deinit {
        if let observer = notificationObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
