import Foundation
import notify

protocol DarwinNotificationMonitoring: AnyObject {
    var capturedNotifications: [DarwinNotificationEntry] { get }
    var onNotificationReceived: ((DarwinNotificationEntry) -> Void)? { get set }
    var isMonitoring: Bool { get }
    func startMonitoring()
    func stopMonitoring()
    func reset()
    func exportLog() -> URL?
}

struct DarwinNotificationEntry: Codable {
    let timestamp: TimeInterval
    let name: String
    let formattedTime: String
}

final class DarwinNotificationMonitor: DarwinNotificationMonitoring {

    private(set) var capturedNotifications: [DarwinNotificationEntry] = []
    private(set) var isMonitoring = false
    var onNotificationReceived: ((DarwinNotificationEntry) -> Void)?

    private var registrationTokens: [Int32] = []
    private let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    private let notificationNames: [String] = [
        "com.apple.springboard.screenchanged",
        "com.apple.springboard.lockstate",
        "com.apple.springboard.lockcomplete",
        "com.apple.springboard.hasBlankedScreen",
        "com.apple.springboard.pluggedin",
        "com.apple.backboardd.displayStatus",

        "com.apple.system.config.network_change",
        "com.apple.iokit.hid.displayStatus",

        "com.apple.screencapture.isActive",
        "com.apple.screensharing.active",
        "com.apple.screensharing.started",
        "com.apple.screenrecording.started",

        "com.apple.facetime.activeChanged",
        "com.apple.facetime.callStateChanged",
        "com.apple.facetime.remoteControlStarted",
        "com.apple.facetime.remoteControlStopped",
        "com.apple.facetime.screenSharingStarted",
        "com.apple.facetime.screenSharingStopped",

        "com.apple.telephony.callStateChanged",
        "com.apple.telephony.callConnected",
        "com.apple.telephony.callDisconnected",

        "com.apple.callkit.callStateChanged",
        "com.apple.callkit.callStarted",

        "com.apple.AVFoundation.screenCaptureStateDidChange",

        "com.apple.sharingd.started",
        "com.apple.sharingd.peerConnected",

        "com.apple.accessibility.switchcontrol",
        "com.apple.accessibility.voiceover",
        "com.apple.accessibility.voicecontrol",
        "com.apple.accessibility.assistivetouch",

        "com.apple.airplay.statusChanged",
        "com.apple.airplay.isActive",
        "com.apple.airplay.connected",

        "com.apple.continuity.activity.start",
        "com.apple.continuity.activity.update",
        "com.apple.sidecar.stateChanged",

        "com.apple.remotecontrol.started",
        "com.apple.remotecontrol.stopped",
        "com.apple.remotecontrol.stateChanged",

        "com.apple.iphone.mirroring.started",
        "com.apple.iphone.mirroring.stopped",
        "com.apple.iphone.mirroring.stateChanged"
    ]

    func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true

        print("\n=== DARWIN NOTIFICATION MONITOR STARTED ===")
        print("Watching \(notificationNames.count) notification names")
        print("=============================================\n")

        for name in notificationNames {
            registerNotification(name)
        }
    }

    func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false

        for token in registrationTokens {
            notify_cancel(token)
        }
        registrationTokens.removeAll()

        print("\n=== DARWIN NOTIFICATION MONITOR STOPPED ===")
        print("Captured \(capturedNotifications.count) notifications")
        print("=============================================\n")
    }

    func reset() {
        capturedNotifications.removeAll()
    }

    func exportLog() -> URL? {
        guard !capturedNotifications.isEmpty else { return nil }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]

        guard let data = try? encoder.encode(capturedNotifications) else { return nil }

        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsURL.appendingPathComponent("darwin_notifications_\(formattedTimestamp()).json")

        do {
            try data.write(to: fileURL)
            print("Exported \(capturedNotifications.count) Darwin notifications to \(fileURL.lastPathComponent)")
            return fileURL
        } catch {
            return nil
        }
    }

    private func registerNotification(_ name: String) {
        var token: Int32 = 0

        let result = notify_register_dispatch(
            name,
            &token,
            DispatchQueue.main
        ) { [weak self] _ in
            self?.handleNotification(name: name)
        }

        if result == NOTIFY_STATUS_OK {
            registrationTokens.append(token)
        }
    }

    private func handleNotification(name: String) {
        let now = Date()
        let entry = DarwinNotificationEntry(
            timestamp: now.timeIntervalSince1970,
            name: name,
            formattedTime: timeFormatter.string(from: now)
        )

        capturedNotifications.append(entry)
        onNotificationReceived?(entry)

        print(">> DARWIN [\(entry.formattedTime)] \(name)")
    }

    private func formattedTimestamp() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return f.string(from: Date())
    }
}
