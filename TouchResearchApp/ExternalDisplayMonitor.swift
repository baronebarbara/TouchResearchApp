import UIKit

protocol ExternalDisplayProviding: AnyObject {
    var hasExternalDisplay: Bool { get }
    var onExternalDisplayChanged: ((Bool) -> Void)? { get set }
}

final class UISceneExternalDisplayMonitor: ExternalDisplayProviding {
    
    private(set) var hasExternalDisplay: Bool = false {
        didSet {
            guard hasExternalDisplay != oldValue else { return }
            onExternalDisplayChanged?(hasExternalDisplay)
        }
    }
    
    var onExternalDisplayChanged: ((Bool) -> Void)?
    
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    
    init() {
        hasExternalDisplay = evaluateExternalDisplay()
        
        connectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didActivateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hasExternalDisplay = self?.evaluateExternalDisplay() ?? false
        }
        
        disconnectObserver = NotificationCenter.default.addObserver(
            forName: UIScene.didDisconnectNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.hasExternalDisplay = self?.evaluateExternalDisplay() ?? false
        }
    }
    
    deinit {
        [connectObserver, disconnectObserver]
            .compactMap { $0 }
            .forEach { NotificationCenter.default.removeObserver($0) }
    }
    
    private func evaluateExternalDisplay() -> Bool {
        if #available(iOS 16.0, *) {
            return UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .contains { $0.session.role == .windowExternalDisplayNonInteractive }
        }
        return UIScreen.screens.count > 1
    }
}
