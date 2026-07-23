import UIKit

struct TouchEventData: Codable, Identifiable {
    let id = UUID()
    let timestamp: TimeInterval
    let touchTimestamp: TimeInterval
    let phase: String
    let majorRadius: CGFloat
    let majorRadiusTolerance: CGFloat
    let majorRadiusPercent: Double
    let toleranceRadiusRatio: Double
    let touchType: String
    let force: CGFloat
    let maximumPossibleForce: CGFloat
    let altitudeAngle: CGFloat
    let azimuthAngle: CGFloat
    let locationX: CGFloat
    let locationY: CGFloat
    let tapCount: Int
    let hasEstimations: Bool
    let hasExpectingUpdates: Bool
    let estimatedProperties: String
    let expectingUpdates: String
    let estimationUpdateIndex: Int?
    let coalescedTouchCount: Int
    let predictedTouchCount: Int
    let isScreenCaptured: Bool
    let sceneCaptureActive: Bool
    let isReplayKitRecording: Bool
    let isReplayKitBroadcasting: Bool
    let hasActiveCall: Bool
    let isCallOutgoing: Bool
    let isCallConnected: Bool
    let isEligibleForGroupSession: Bool
    let hasExternalDisplay: Bool
    let captureSource: String
    let interTouchInterval: TimeInterval?
    let touchDuration: TimeInterval?
    let detectionResult: DetectionResultData
    let hidEventData: HIDEventDataRecord?

    enum CodingKeys: String, CodingKey {
        case timestamp, touchTimestamp, phase
        case majorRadius, majorRadiusTolerance, majorRadiusPercent, toleranceRadiusRatio
        case touchType, force, maximumPossibleForce
        case altitudeAngle, azimuthAngle
        case locationX, locationY, tapCount
        case hasEstimations, hasExpectingUpdates, estimatedProperties, expectingUpdates
        case estimationUpdateIndex, coalescedTouchCount, predictedTouchCount
        case isScreenCaptured, sceneCaptureActive, isReplayKitRecording, isReplayKitBroadcasting
        case hasActiveCall, isCallOutgoing, isCallConnected
        case isEligibleForGroupSession, hasExternalDisplay, captureSource
        case interTouchInterval, touchDuration
        case detectionResult
        case hidEventData
    }
}

struct HIDEventDataRecord: Codable {
    let senderID: String
    let isBuiltIn: Int
    let isDisplayIntegrated: Int
    let digitizerType: Int
    let eventMask: Int
    let hidEventType: Int
    let quality: Double
    let density: Double
    let irregularity: Double
    let hidMajorRadius: Double
    let hidMinorRadius: Double
    let hidPressure: Double
    let twist: Double
    let digitizerX: Double
    let digitizerY: Double
    let isLikelyVirtualDevice: Bool
    let hasSyntheticFingerprint: Bool
}

struct DetectionResultData: Codable {
    let detected: Bool
    let triggeredStrategies: [String]
    let signalCount: Int
    let confidenceLevel: String
    let withDebounce: Bool
}

struct TestSession: Codable {
    let testId: String
    let scenario: String
    let device: String
    let deviceIdentifier: String
    let iosVersion: String
    let screenSize: CGSize
    let nativeBoundsSize: CGSize
    let nativeScale: CGFloat
    let debounceDelay: TimeInterval
    let startTime: Date
    var endTime: Date?
    var events: [TouchEventData]
    var darwinNotifications: [DarwinNotificationRecord]

    var eventCount: Int { events.count }
}

struct DarwinNotificationRecord: Codable {
    let name: String
    let timestamp: TimeInterval
}

enum TestScenario: String, CaseIterable, Identifiable {
    case normalTouch = "Normal Touch"
    case fastScroll = "Fast Scroll"
    case multiTouch = "Multi-touch (Pinch/Zoom)"
    case rapidTap = "Rapid Tap"
    case assistiveTouch = "AssistiveTouch"
    case voiceOver = "VoiceOver"
    case switchControl = "Switch Control"
    case fullKeyboardAccess = "Full Keyboard Access"
    case facetimeScreenShare = "FaceTime Screen Share"
    case facetimeRemoteControl = "FaceTime Remote Control"
    case airplay = "AirPlay Mirroring"
    case hdmiCable = "HDMI Cable"
    case autoClickSwitchRecipe = "Auto-Click (Switch Recipe)"
    case autoClickAssistiveGesture = "Auto-Click (AssistiveTouch Gesture)"
    case voiceControlTap = "Voice Control Tap"
    case sharePlayNoControl = "SharePlay (No Control)"
    case sharePlayWithControl = "SharePlay (With Control)"
    case whatsappScreenShare = "WhatsApp Screen Share"
    case zoomScreenShare = "Zoom Screen Share"
    case iphoneMirroring = "iPhone Mirroring (macOS Sequoia)"
    case iphoneMirroringTouch = "iPhone Mirroring + Touch from Mac"
    case displayZoom = "Display Zoom ON + Normal Touch"
    case applePencil = "Apple Pencil (iPad)"
    case xcuitestTap = "XCUITest Synthetic Tap"
    case xcuitestSwipe = "XCUITest Synthetic Swipe"
    case xcuitestLongPress = "XCUITest Long Press"
    case quicktimeMirroring = "QuickTime Mirroring via USB"
    case jailbreakRemote = "Jailbreak Remote Access App"
    case fridaInjection = "Frida Touch Injection"

    var id: String { rawValue }

    var description: String {
        switch self {
        case .normalTouch:
            return "Navigate normally, tap buttons, scroll"
        case .fastScroll:
            return "Scroll very fast up and down"
        case .multiTouch:
            return "Pinch to zoom, two-finger gestures"
        case .rapidTap:
            return "Tap repeatedly as fast as possible"
        case .assistiveTouch:
            return "Settings > Accessibility > Touch > AssistiveTouch"
        case .voiceOver:
            return "Settings > Accessibility > VoiceOver"
        case .switchControl:
            return "Settings > Accessibility > Switch Control"
        case .fullKeyboardAccess:
            return "Settings > Accessibility > Keyboards > Full Keyboard Access"
        case .facetimeScreenShare:
            return "Share screen on FaceTime (view only, touch locally)"
        case .facetimeRemoteControl:
            return "Remote person controls device via FaceTime (iOS 18+)"
        case .airplay:
            return "Mirror screen to Apple TV"
        case .hdmiCable:
            return "Connect HDMI adapter and external display"
        case .autoClickSwitchRecipe:
            return "Switch Control > Recipes > create auto-tap recipe"
        case .autoClickAssistiveGesture:
            return "AssistiveTouch > Custom Gestures > replay recorded gesture"
        case .voiceControlTap:
            return "Voice Control > say 'tap <element>'"
        case .sharePlayNoControl:
            return "SharePlay session active, no remote control granted"
        case .sharePlayWithControl:
            return "SharePlay session active, remote control granted (iOS 18+)"
        case .whatsappScreenShare:
            return "WhatsApp video call + screen sharing (touch locally)"
        case .zoomScreenShare:
            return "Zoom call + screen sharing (touch locally)"
        case .iphoneMirroring:
            return "Mac controls iPhone via iPhone Mirroring (macOS 15+, iOS 18+)"
        case .iphoneMirroringTouch:
            return "Touch from Mac trackpad/mouse during iPhone Mirroring"
        case .displayZoom:
            return "Settings > Display > Display Zoom > Larger Text, then touch normally"
        case .applePencil:
            return "Use Apple Pencil on iPad (type, force, altitude, azimuth)"
        case .xcuitestTap:
            return "XCUITest programmatic tap via Xcode UI testing"
        case .xcuitestSwipe:
            return "XCUITest programmatic swipe (.moved events)"
        case .xcuitestLongPress:
            return "XCUITest programmatic long press (duration + force)"
        case .quicktimeMirroring:
            return "QuickTime Player screen mirroring via USB cable"
        case .jailbreakRemote:
            return "Remote access app on jailbroken device (Veency, etc)"
        case .fridaInjection:
            return "Frida IOHIDEvent touch injection on jailbroken device"
        }
    }

    var icon: String {
        switch self {
        case .normalTouch: return "hand.tap"
        case .fastScroll: return "arrow.up.arrow.down"
        case .multiTouch: return "hand.pinch"
        case .rapidTap: return "hand.tap.fill"
        case .assistiveTouch: return "accessibility"
        case .voiceOver: return "speaker.wave.3"
        case .switchControl: return "switch.2"
        case .fullKeyboardAccess: return "keyboard"
        case .facetimeScreenShare: return "video"
        case .facetimeRemoteControl: return "video.fill"
        case .airplay: return "airplayvideo"
        case .hdmiCable: return "cable.connector"
        case .autoClickSwitchRecipe: return "timer"
        case .autoClickAssistiveGesture: return "hand.draw"
        case .voiceControlTap: return "mic.fill"
        case .sharePlayNoControl: return "shareplay"
        case .sharePlayWithControl: return "shareplay"
        case .whatsappScreenShare: return "phone.arrow.up.right"
        case .zoomScreenShare: return "rectangle.inset.filled.and.person.filled"
        case .iphoneMirroring: return "macbook.and.iphone"
        case .iphoneMirroringTouch: return "hand.tap"
        case .displayZoom: return "textformat.size.larger"
        case .applePencil: return "applepencil.tip"
        case .xcuitestTap: return "ant"
        case .xcuitestSwipe: return "ant.fill"
        case .xcuitestLongPress: return "ant.circle"
        case .quicktimeMirroring: return "cable.connector.horizontal"
        case .jailbreakRemote: return "lock.open"
        case .fridaInjection: return "syringe"
        }
    }

    var category: ScenarioCategory {
        switch self {
        case .normalTouch, .fastScroll, .multiTouch, .rapidTap:
            return .normalInteraction
        case .assistiveTouch, .voiceOver, .switchControl, .fullKeyboardAccess:
            return .accessibility
        case .facetimeScreenShare, .facetimeRemoteControl:
            return .screenSharing
        case .airplay, .hdmiCable:
            return .externalDisplay
        case .autoClickSwitchRecipe, .autoClickAssistiveGesture, .voiceControlTap:
            return .autoClick
        case .sharePlayNoControl, .sharePlayWithControl:
            return .sharePlay
        case .whatsappScreenShare, .zoomScreenShare:
            return .thirdPartyScreenShare
        case .iphoneMirroring, .iphoneMirroringTouch:
            return .iphoneMirroring
        case .displayZoom, .applePencil:
            return .normalInteraction
        case .xcuitestTap, .xcuitestSwipe, .xcuitestLongPress:
            return .botAutomation
        case .quicktimeMirroring:
            return .externalDisplay
        case .jailbreakRemote, .fridaInjection:
            return .jailbreak
        }
    }
}

enum ScenarioCategory: String, CaseIterable {
    case normalInteraction = "Normal Interactions"
    case accessibility = "Accessibility"
    case screenSharing = "FaceTime Screen Sharing"
    case iphoneMirroring = "iPhone Mirroring"
    case externalDisplay = "External Display"
    case autoClick = "Auto-Click Simulation"
    case botAutomation = "Bot / Automation"
    case sharePlay = "SharePlay"
    case thirdPartyScreenShare = "3rd Party Screen Share"
    case jailbreak = "Jailbreak Tools"
}
