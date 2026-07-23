import UIKit

final class TouchAnalyzer: ObservableObject {

    @Published var lastTouchData: TouchData?
    @Published var isRecording = false
    @Published var eventCount = 0
    @Published var eventCountWithDebounce = 0
    @Published var stateMachineEventCount = 0
    @Published var detectedCount = 0
    @Published var falsePositiveCount = 0
    @Published var hasActiveCall = false
    @Published var isScreenCaptured = false
    @Published var isEligibleForGroupSession = false
    @Published var hasExternalDisplay = false
    @Published var remoteControlState: RemoteControlState = .idle
    @Published var lastHIDData: HIDEventData?

    var debounceDelay: TimeInterval = 0.5
    var enableDebounce: Bool = true
    var cooldownDelay: TimeInterval = 0.5

    private var callStateProvider: CallStateProviding
    private var screenCaptureProvider: ScreenCaptureProviding
    private var sharePlayProvider: SharePlayStateProviding
    private var externalDisplayProvider: ExternalDisplayProviding
    private var hidEventExtractor: HIDEventExtracting

    var darwinMonitor: DarwinNotificationMonitoring?

    private var debounceWorkItem: DispatchWorkItem?
    private var cooldownWorkItem: DispatchWorkItem?
    private var currentSession: TestSession?
    private var forceHistory: [CGFloat] = []
    private var touchTimestamps: [TimeInterval] = []
    private var beganEndedPairs: [(began: TimeInterval, ended: TimeInterval?)] = []

    private let maxForceHistory = 5
    private let maxTimestampHistory = 10

    enum RemoteControlState: String {
        case idle = "Idle"
        case detected = "Detected"
        case cooldown = "Cooldown"
    }

    struct TouchData {
        let timestamp: TimeInterval
        let touchTimestamp: TimeInterval
        let phase: UITouch.Phase
        let majorRadius: CGFloat
        let majorRadiusTolerance: CGFloat
        let majorRadiusPercent: Double
        let toleranceRadiusRatio: Double
        let touchType: UITouch.TouchType
        let force: CGFloat
        let maximumPossibleForce: CGFloat
        let altitudeAngle: CGFloat
        let azimuthAngle: CGFloat
        let locationX: CGFloat
        let locationY: CGFloat
        let tapCount: Int
        let hasEstimations: Bool
        let hasExpectingUpdates: Bool
        let estimatedPropertiesDescription: String
        let expectingUpdatesDescription: String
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
        let interTouchInterval: TimeInterval?
        let touchDuration: TimeInterval?

        let isMajorRadiusDetected: Bool
        let isToleranceAnomalyDetected: Bool
        let isTouchTypeDetected: Bool
        let isEstimationDetected: Bool
        let isForcePatternDetected: Bool
        let isCallAndCaptureDetected: Bool
        let isSharePlayDetected: Bool
        let isTimingAnomalyDetected: Bool
        let isRemoteControlDetected: Bool
        let signalCount: Int
        let confidenceLevel: ConfidenceLevel
        let captureSource: CaptureSource
        let hidData: HIDEventData?
    }

    enum ConfidenceLevel: String {
        case none = "None"
        case low = "Low"
        case medium = "Medium"
        case high = "High"
        case critical = "Critical"
    }

    enum CaptureSource: String {
        case none = "None"
        case faceTimeSharePlay = "FaceTime/SharePlay"
        case thirdPartyScreenShare = "3rd Party Screen Share"
        case airPlayOrHDMI = "AirPlay/HDMI"
        case screenRecording = "Screen Recording"
        case unknown = "Unknown Capture"
    }

    init(
        callStateProvider: CallStateProviding = CallKitStateProvider(),
        screenCaptureProvider: ScreenCaptureProviding = UIScreenCaptureMonitor(),
        sharePlayProvider: SharePlayStateProviding = GroupActivitiesSharePlayMonitor(),
        externalDisplayProvider: ExternalDisplayProviding = UISceneExternalDisplayMonitor(),
        hidEventExtractor: HIDEventExtracting = IOHIDEventExtractor()
    ) {
        self.callStateProvider = callStateProvider
        self.screenCaptureProvider = screenCaptureProvider
        self.sharePlayProvider = sharePlayProvider
        self.externalDisplayProvider = externalDisplayProvider
        self.hidEventExtractor = hidEventExtractor
        bindProviders()
    }

    private func bindProviders() {
        callStateProvider.onCallStateChanged = { [weak self] active in
            DispatchQueue.main.async { self?.hasActiveCall = active }
        }
        screenCaptureProvider.onCaptureStateChanged = { [weak self] captured in
            DispatchQueue.main.async { self?.isScreenCaptured = captured }
        }
        sharePlayProvider.onEligibilityChanged = { [weak self] eligible in
            DispatchQueue.main.async { self?.isEligibleForGroupSession = eligible }
        }
        externalDisplayProvider.onExternalDisplayChanged = { [weak self] external in
            DispatchQueue.main.async { self?.hasExternalDisplay = external }
        }
        hasActiveCall = callStateProvider.hasActiveCall
        isScreenCaptured = screenCaptureProvider.isCaptured
        isEligibleForGroupSession = sharePlayProvider.isEligibleForGroupSession
        hasExternalDisplay = externalDisplayProvider.hasExternalDisplay
    }

    func analyzeTouch(_ touch: UITouch, event: UIEvent, in view: UIView) {
        let screenWidth = UIScreen.main.bounds.width
        let now = Date().timeIntervalSince1970
        let majorRadius = touch.majorRadius
        let majorRadiusTolerance = touch.majorRadiusTolerance
        let majorRadiusPercent = (majorRadius / screenWidth) * 100.0
        let toleranceRatio = computeToleranceRatio(majorRadius: majorRadius, tolerance: majorRadiusTolerance)
        let interTouchInterval = computeInterTouchInterval(currentTimestamp: now)
        let touchDuration = computeTouchDuration(touch: touch, timestamp: now)
        let hidData = hidEventExtractor.extractHIDData(from: event)

        let capturedState = screenCaptureProvider.isCaptured
        let callState = callStateProvider.hasActiveCall
        let sharePlayState = sharePlayProvider.isEligibleForGroupSession
        let externalDisplayState = externalDisplayProvider.hasExternalDisplay

        let majorRadiusResult = evaluateMajorRadius(majorRadius, screenWidth: screenWidth)
        let toleranceResult = evaluateToleranceAnomaly(majorRadius: majorRadius, tolerance: majorRadiusTolerance)
        let touchTypeResult = evaluateTouchType(touch.type)
        let estimationResult = evaluateEstimation(touch.estimatedProperties)
        let forcePatternResult = evaluateForcePattern(touch.force)
        let callCaptureResult = evaluateCallAndCapture(isCaptured: capturedState, hasCall: callState)
        let sharePlayResult = evaluateSharePlay(isCaptured: capturedState, isEligible: sharePlayState)
        let timingResult = evaluateTimingAnomaly(interTouchInterval: interTouchInterval, touchDuration: touchDuration)

        let signalCount = [
            majorRadiusResult,
            toleranceResult,
            touchTypeResult,
            estimationResult,
            forcePatternResult,
            callCaptureResult,
            sharePlayResult,
            timingResult
        ].filter { $0 }.count

        let captureSource = identifyCaptureSource(
            isCaptured: capturedState,
            isEligible: sharePlayState,
            hasCall: callState,
            hasExternal: externalDisplayState
        )

        let confidence = computeConfidence(
            majorRadiusTriggered: majorRadiusResult,
            toleranceTriggered: toleranceResult,
            timingTriggered: timingResult,
            forceTriggered: forcePatternResult,
            isCaptured: capturedState,
            sharePlayTriggered: sharePlayResult,
            captureSource: captureSource
        )

        let isDetected = determineDetection(majorRadiusTriggered: majorRadiusResult)

        let hasEstimations = !touch.estimatedProperties.isEmpty

        printAnalysis(
            touch: touch,
            majorRadius: majorRadius,
            majorRadiusTolerance: majorRadiusTolerance,
            majorRadiusPercent: majorRadiusPercent,
            toleranceRatio: toleranceRatio,
            capturedState: capturedState,
            callState: callState,
            sharePlayState: sharePlayState,
            externalDisplayState: externalDisplayState,
            captureSource: captureSource,
            interTouchInterval: interTouchInterval,
            touchDuration: touchDuration,
            strategies: (majorRadiusResult, toleranceResult, touchTypeResult, estimationResult, forcePatternResult, callCaptureResult, sharePlayResult, timingResult),
            signalCount: signalCount,
            confidence: confidence,
            isDetected: isDetected,
            hidData: hidData
        )

        let location = touch.location(in: nil)

        let touchData = TouchData(
            timestamp: now,
            touchTimestamp: touch.timestamp,
            phase: touch.phase,
            majorRadius: majorRadius,
            majorRadiusTolerance: majorRadiusTolerance,
            majorRadiusPercent: majorRadiusPercent,
            toleranceRadiusRatio: toleranceRatio,
            touchType: touch.type,
            force: touch.force,
            maximumPossibleForce: touch.maximumPossibleForce,
            altitudeAngle: touch.altitudeAngle,
            azimuthAngle: touch.azimuthAngle(in: view),
            locationX: location.x,
            locationY: location.y,
            tapCount: touch.tapCount,
            hasEstimations: hasEstimations,
            hasExpectingUpdates: !touch.estimatedPropertiesExpectingUpdates.isEmpty,
            estimatedPropertiesDescription: estimationString(touch.estimatedProperties),
            expectingUpdatesDescription: estimationString(touch.estimatedPropertiesExpectingUpdates),
            estimationUpdateIndex: (touch.estimationUpdateIndex as? Int),
            coalescedTouchCount: event.coalescedTouches(for: touch)?.count ?? 0,
            predictedTouchCount: event.predictedTouches(for: touch)?.count ?? 0,
            isScreenCaptured: capturedState,
            sceneCaptureActive: screenCaptureProvider.sceneCaptureActive,
            isReplayKitRecording: screenCaptureProvider.isReplayKitRecording,
            isReplayKitBroadcasting: screenCaptureProvider.isReplayKitBroadcasting,
            hasActiveCall: callState,
            isCallOutgoing: callStateProvider.callState.isOutgoing,
            isCallConnected: callStateProvider.callState.hasConnected,
            isEligibleForGroupSession: sharePlayState,
            hasExternalDisplay: externalDisplayState,
            interTouchInterval: interTouchInterval,
            touchDuration: touchDuration,
            isMajorRadiusDetected: majorRadiusResult,
            isToleranceAnomalyDetected: toleranceResult,
            isTouchTypeDetected: touchTypeResult,
            isEstimationDetected: estimationResult,
            isForcePatternDetected: forcePatternResult,
            isCallAndCaptureDetected: callCaptureResult,
            isSharePlayDetected: sharePlayResult,
            isTimingAnomalyDetected: timingResult,
            isRemoteControlDetected: isDetected,
            signalCount: signalCount,
            confidenceLevel: confidence,
            captureSource: captureSource,
            hidData: hidData
        )

        DispatchQueue.main.async {
            self.lastTouchData = touchData
            self.lastHIDData = hidData
            self.eventCount += 1
            if isDetected { self.detectedCount += 1 }
            if self.isRecording { self.logEvent(touchData, withDebounce: false) }
            self.handleStateMachineTransition(isDetected: isDetected, touchData: touchData)
        }

        if enableDebounce {
            handleDebouncedEvent(touchData)
        }
    }

    // MARK: - Strategy Evaluators

    private func evaluateMajorRadius(_ majorRadius: CGFloat, screenWidth: CGFloat) -> Bool {
        majorRadius > screenWidth * 0.90
    }

    private func evaluateToleranceAnomaly(majorRadius: CGFloat, tolerance: CGFloat) -> Bool {
        guard majorRadius > 50 else { return false }
        return tolerance == 0 || (majorRadius > 0 && tolerance / majorRadius < 0.01)
    }

    private func evaluateTouchType(_ type: UITouch.TouchType) -> Bool {
        type == .indirect || type == .indirectPointer
    }

    private func evaluateEstimation(_ properties: UITouch.Properties) -> Bool {
        properties.isEmpty
    }

    private func evaluateForcePattern(_ force: CGFloat) -> Bool {
        forceHistory.append(force)
        if forceHistory.count > maxForceHistory {
            forceHistory.removeFirst()
        }
        let allZero = forceHistory.allSatisfy { $0 == 0.0 }
        let allSame = forceHistory.count >= 3 && forceHistory.allSatisfy { $0 == forceHistory.first }
        return allZero || allSame
    }

    private func evaluateCallAndCapture(isCaptured: Bool, hasCall: Bool) -> Bool {
        isCaptured && hasCall
    }

    private func evaluateSharePlay(isCaptured: Bool, isEligible: Bool) -> Bool {
        isCaptured && isEligible
    }

    private func evaluateTimingAnomaly(interTouchInterval: TimeInterval?, touchDuration: TimeInterval?) -> Bool {
        if let interval = interTouchInterval, interval < 0.01 {
            return true
        }
        if let duration = touchDuration, duration == 0 {
            return true
        }
        return false
    }

    // MARK: - Capture Source Identification

    private func identifyCaptureSource(
        isCaptured: Bool,
        isEligible: Bool,
        hasCall: Bool,
        hasExternal: Bool
    ) -> CaptureSource {
        guard isCaptured else { return .none }

        if isEligible {
            return .faceTimeSharePlay
        }
        if hasExternal {
            return .airPlayOrHDMI
        }
        if hasCall {
            return .thirdPartyScreenShare
        }
        return .screenRecording
    }

    // MARK: - Confidence and Detection

    private func computeConfidence(
        majorRadiusTriggered: Bool,
        toleranceTriggered: Bool,
        timingTriggered: Bool,
        forceTriggered: Bool,
        isCaptured: Bool,
        sharePlayTriggered: Bool,
        captureSource: CaptureSource
    ) -> ConfidenceLevel {
        guard majorRadiusTriggered else { return .none }

        var score = 1

        if toleranceTriggered { score += 1 }
        if timingTriggered { score += 1 }
        if forceTriggered { score += 1 }

        if sharePlayTriggered { score += 2 }
        else if isCaptured { score += 1 }

        switch score {
        case 1: return .low
        case 2: return .medium
        case 3: return .high
        default: return .critical
        }
    }

    private func determineDetection(majorRadiusTriggered: Bool) -> Bool {
        majorRadiusTriggered
    }

    // MARK: - Timing Helpers

    private func computeToleranceRatio(majorRadius: CGFloat, tolerance: CGFloat) -> Double {
        guard majorRadius > 0 else { return 0 }
        return Double(tolerance / majorRadius)
    }

    private func computeInterTouchInterval(currentTimestamp: TimeInterval) -> TimeInterval? {
        defer {
            touchTimestamps.append(currentTimestamp)
            if touchTimestamps.count > maxTimestampHistory {
                touchTimestamps.removeFirst()
            }
        }
        guard let lastTimestamp = touchTimestamps.last else { return nil }
        return currentTimestamp - lastTimestamp
    }

    private func computeTouchDuration(touch: UITouch, timestamp: TimeInterval) -> TimeInterval? {
        if touch.phase == .began {
            beganEndedPairs.append((began: timestamp, ended: nil))
            if beganEndedPairs.count > maxTimestampHistory {
                beganEndedPairs.removeFirst()
            }
            return nil
        }

        if touch.phase == .ended {
            if let lastIndex = beganEndedPairs.lastIndex(where: { $0.ended == nil }) {
                let duration = timestamp - beganEndedPairs[lastIndex].began
                beganEndedPairs[lastIndex].ended = timestamp
                return duration
            }
        }
        return nil
    }

    // MARK: - State Machine

    private func handleStateMachineTransition(isDetected: Bool, touchData: TouchData) {
        switch remoteControlState {
        case .idle:
            guard isDetected else { return }
            remoteControlState = .detected
            stateMachineEventCount += 1
            print("🔴 [StateMachine] IDLE → DETECTED (event #\(stateMachineEventCount))")
            if isRecording { logEvent(touchData, withDebounce: false) }

        case .detected:
            if isDetected {
                cooldownWorkItem?.cancel()
            } else {
                startCooldown(touchData: touchData)
            }

        case .cooldown:
            if isDetected {
                cooldownWorkItem?.cancel()
                remoteControlState = .detected
            }
        }
    }

    private func startCooldown(touchData: TouchData) {
        remoteControlState = .cooldown
        cooldownWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            DispatchQueue.main.async {
                self.remoteControlState = .idle
                self.stateMachineEventCount += 1
                print("🟢 [StateMachine] COOLDOWN → IDLE (event #\(self.stateMachineEventCount))")
                if self.isRecording { self.logEvent(touchData, withDebounce: true) }
            }
        }

        cooldownWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + cooldownDelay, execute: workItem)
    }

    // MARK: - Debounce

    private func handleDebouncedEvent(_ touchData: TouchData) {
        debounceWorkItem?.cancel()

        let workItem = DispatchWorkItem { [weak self] in
            guard let self else { return }
            DispatchQueue.main.async {
                self.eventCountWithDebounce += 1
                if self.isRecording { self.logEvent(touchData, withDebounce: true) }
            }
        }

        debounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + debounceDelay, execute: workItem)
    }

    // MARK: - Session Management

    private func logEvent(_ touchData: TouchData, withDebounce: Bool) {
        guard var session = currentSession else { return }

        var hidEventDataRecord: HIDEventDataRecord?
        if let hid = touchData.hidData {
            hidEventDataRecord = HIDEventDataRecord(
                senderID: hid.senderIDHex,
                isBuiltIn: hid.isBuiltIn,
                isDisplayIntegrated: hid.isDisplayIntegrated,
                digitizerType: hid.digitizerType,
                eventMask: hid.eventMask,
                hidEventType: Int(hid.hidEventType),
                quality: hid.quality,
                density: hid.density,
                irregularity: hid.irregularity,
                hidMajorRadius: hid.hidMajorRadius,
                hidMinorRadius: hid.hidMinorRadius,
                hidPressure: hid.hidPressure,
                twist: hid.twist,
                digitizerX: hid.digitizerX,
                digitizerY: hid.digitizerY,
                isLikelyVirtualDevice: hid.isLikelyVirtualDevice,
                hasSyntheticFingerprint: hid.hasSyntheticFingerprint
            )
        }

        let eventData = TouchEventData(
            timestamp: touchData.timestamp,
            touchTimestamp: touchData.touchTimestamp,
            phase: phaseString(touchData.phase),
            majorRadius: touchData.majorRadius,
            majorRadiusTolerance: touchData.majorRadiusTolerance,
            majorRadiusPercent: touchData.majorRadiusPercent,
            toleranceRadiusRatio: touchData.toleranceRadiusRatio,
            touchType: touchTypeString(touchData.touchType),
            force: touchData.force,
            maximumPossibleForce: touchData.maximumPossibleForce,
            altitudeAngle: touchData.altitudeAngle,
            azimuthAngle: touchData.azimuthAngle,
            locationX: touchData.locationX,
            locationY: touchData.locationY,
            tapCount: touchData.tapCount,
            hasEstimations: touchData.hasEstimations,
            hasExpectingUpdates: touchData.hasExpectingUpdates,
            estimatedProperties: touchData.estimatedPropertiesDescription,
            expectingUpdates: touchData.expectingUpdatesDescription,
            estimationUpdateIndex: touchData.estimationUpdateIndex,
            coalescedTouchCount: touchData.coalescedTouchCount,
            predictedTouchCount: touchData.predictedTouchCount,
            isScreenCaptured: touchData.isScreenCaptured,
            sceneCaptureActive: touchData.sceneCaptureActive,
            isReplayKitRecording: touchData.isReplayKitRecording,
            isReplayKitBroadcasting: touchData.isReplayKitBroadcasting,
            hasActiveCall: touchData.hasActiveCall,
            isCallOutgoing: touchData.isCallOutgoing,
            isCallConnected: touchData.isCallConnected,
            isEligibleForGroupSession: touchData.isEligibleForGroupSession,
            hasExternalDisplay: touchData.hasExternalDisplay,
            captureSource: touchData.captureSource.rawValue,
            interTouchInterval: touchData.interTouchInterval,
            touchDuration: touchData.touchDuration,
            detectionResult: DetectionResultData(
                detected: touchData.isRemoteControlDetected,
                triggeredStrategies: buildTriggeredList(touchData),
                signalCount: touchData.signalCount,
                confidenceLevel: touchData.confidenceLevel.rawValue,
                withDebounce: withDebounce
            ),
            hidEventData: hidEventDataRecord
        )

        session.events.append(eventData)
        currentSession = session
    }

    func startRecording(scenario: TestScenario) {
        let testId = generateTestId()
        var systemInfo = utsname()
        uname(&systemInfo)
        let deviceIdentifier = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }

        let session = TestSession(
            testId: testId,
            scenario: scenario.rawValue,
            device: UIDevice.current.model,
            deviceIdentifier: deviceIdentifier,
            iosVersion: UIDevice.current.systemVersion,
            screenSize: UIScreen.main.bounds.size,
            nativeBoundsSize: UIScreen.main.nativeBounds.size,
            nativeScale: UIScreen.main.nativeScale,
            debounceDelay: debounceDelay,
            startTime: Date(),
            endTime: nil,
            events: [],
            darwinNotifications: []
        )

        currentSession = session
        isRecording = true
        eventCount = 0
        eventCountWithDebounce = 0
        stateMachineEventCount = 0
        detectedCount = 0
        falsePositiveCount = 0
        remoteControlState = .idle
        cooldownWorkItem?.cancel()
        forceHistory.removeAll()
        darwinMonitor?.reset()
        darwinMonitor?.startMonitoring()
        touchTimestamps.removeAll()
        beganEndedPairs.removeAll()

        print("\n🎬 ===== RECORDING STARTED =====")
        print("📋 Test ID: \(testId)")
        print("📱 Scenario: \(scenario.rawValue)")
        print("📱 Device: \(UIDevice.current.model) - iOS \(UIDevice.current.systemVersion)")
        print("📞 Active Call: \(callStateProvider.hasActiveCall)")
        print("📺 Screen Captured: \(screenCaptureProvider.isCaptured)")
        print("🎭 SharePlay Eligible: \(sharePlayProvider.isEligibleForGroupSession)")
        print("🖥️ External Display: \(externalDisplayProvider.hasExternalDisplay)")
        print("================================\n")
    }

    func stopRecording() -> TestSession? {
        isRecording = false
        darwinMonitor?.stopMonitoring()
        guard var session = currentSession else { return nil }
        session.endTime = Date()

        if let monitor = darwinMonitor {
            session.darwinNotifications = monitor.capturedNotifications.map {
                DarwinNotificationRecord(name: $0.name, timestamp: $0.timestamp)
            }
        }

        currentSession = nil

        if let endTime = session.endTime {
            let duration = endTime.timeIntervalSince(session.startTime)
            print("\n🛑 ===== RECORDING STOPPED =====")
            print("📋 Test ID: \(session.testId)")
            print("⏱️ Duration: \(String(format: "%.1f", duration))s")
            print("📊 Total Events: \(session.events.count)")
            print("📊 Raw: \(eventCount) | Debounced: \(eventCountWithDebounce)")
            print("🚨 Detected: \(detectedCount)")
            print("================================\n")
        }

        return session
    }

    func reset() {
        lastTouchData = nil
        eventCount = 0
        eventCountWithDebounce = 0
        stateMachineEventCount = 0
        detectedCount = 0
        falsePositiveCount = 0
        forceHistory.removeAll()
        touchTimestamps.removeAll()
        beganEndedPairs.removeAll()
        debounceWorkItem?.cancel()
        cooldownWorkItem?.cancel()
        remoteControlState = .idle
        currentSession = nil
    }

    // MARK: - String Helpers

    private func generateTestId() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd_HH-mm-ss"
        return formatter.string(from: Date())
    }

    func phaseString(_ phase: UITouch.Phase) -> String {
        switch phase {
        case .began: return "began"
        case .moved: return "moved"
        case .stationary: return "stationary"
        case .ended: return "ended"
        case .cancelled: return "cancelled"
        case .regionEntered: return "regionEntered"
        case .regionMoved: return "regionMoved"
        case .regionExited: return "regionExited"
        @unknown default: return "unknown"
        }
    }

    func touchTypeString(_ type: UITouch.TouchType) -> String {
        switch type {
        case .direct: return "direct"
        case .indirect: return "indirect"
        case .pencil: return "pencil"
        case .indirectPointer: return "indirectPointer"
        @unknown default: return "unknown"
        }
    }

    private func estimationString(_ props: UITouch.Properties) -> String {
        var result: [String] = []
        if props.contains(.force) { result.append("force") }
        if props.contains(.azimuth) { result.append("azimuth") }
        if props.contains(.altitude) { result.append("altitude") }
        return result.isEmpty ? "none" : result.joined(separator: ", ")
    }

    private func buildTriggeredList(_ touchData: TouchData) -> [String] {
        var list: [String] = []
        if touchData.isMajorRadiusDetected { list.append("majorRadius") }
        if touchData.isToleranceAnomalyDetected { list.append("toleranceAnomaly") }
        if touchData.isTouchTypeDetected { list.append("touchType") }
        if touchData.isEstimationDetected { list.append("estimation") }
        if touchData.isForcePatternDetected { list.append("forcePattern") }
        if touchData.isCallAndCaptureDetected { list.append("callAndCapture") }
        if touchData.isSharePlayDetected { list.append("sharePlay") }
        if touchData.isTimingAnomalyDetected { list.append("timingAnomaly") }
        return list
    }

    // MARK: - Debug Logging

    private func printAnalysis(
        touch: UITouch,
        majorRadius: CGFloat,
        majorRadiusTolerance: CGFloat,
        majorRadiusPercent: Double,
        toleranceRatio: Double,
        capturedState: Bool,
        callState: Bool,
        sharePlayState: Bool,
        externalDisplayState: Bool,
        captureSource: CaptureSource,
        interTouchInterval: TimeInterval?,
        touchDuration: TimeInterval?,
        strategies: (Bool, Bool, Bool, Bool, Bool, Bool, Bool, Bool),
        signalCount: Int,
        confidence: ConfidenceLevel,
        isDetected: Bool,
        hidData: HIDEventData?
    ) {
        print("\n🔍 ===== TOUCH ANALYSIS (v3 + IOHIDEvent) =====")
        print("📍 Phase: \(phaseString(touch.phase))")
        print("📏 MajorRadius: \(String(format: "%.1f", majorRadius))px (\(String(format: "%.1f", majorRadiusPercent))%)")
        print("📐 Tolerance: \(String(format: "%.4f", majorRadiusTolerance))px | Ratio: \(String(format: "%.6f", toleranceRatio))")
        print("✋ TouchType: \(touchTypeString(touch.type))")
        print("💪 Force: \(String(format: "%.2f", touch.force)) / Max: \(String(format: "%.2f", touch.maximumPossibleForce))")
        print("📐 Altitude: \(String(format: "%.4f", touch.altitudeAngle)) rad")
        print("📺 Captured: \(capturedState) | Source: \(captureSource.rawValue)")
        print("📞 Call: \(callState) | SharePlay: \(sharePlayState) | External: \(externalDisplayState)")

        if let interval = interTouchInterval {
            print("⏱️ InterTouch: \(String(format: "%.4f", interval))s")
        }
        if let duration = touchDuration {
            print("⏱️ Duration: \(String(format: "%.4f", duration))s")
        }

        if let hid = hidData {
            print("\n🧬 ===== IOHIDEvent (Low-Level) =====")
            print("🆔 SenderID: \(hid.senderIDHex)")
            print("🏗️ BuiltIn: \(hid.isBuiltIn) | DisplayIntegrated: \(hid.isDisplayIntegrated)")
            print("🔢 EventType: \(hid.hidEventType) | DigitizerType: \(hid.digitizerType)")
            print("📊 Quality: \(String(format: "%.4f", hid.quality)) | Density: \(String(format: "%.4f", hid.density)) | Irregularity: \(String(format: "%.4f", hid.irregularity))")
            print("📏 HID MajorR: \(String(format: "%.4f", hid.hidMajorRadius)) | MinorR: \(String(format: "%.4f", hid.hidMinorRadius))")
            print("💪 HID Pressure: \(String(format: "%.4f", hid.hidPressure)) | Twist: \(String(format: "%.4f", hid.twist))")
            print("📐 HID TiltX: \(String(format: "%.4f", hid.tiltX)) | TiltY: \(String(format: "%.4f", hid.tiltY))")
            print("📍 HID X: \(String(format: "%.6f", hid.digitizerX)) | Y: \(String(format: "%.6f", hid.digitizerY))")
            print("⚠️ VirtualDevice: \(hid.isLikelyVirtualDevice) | SyntheticFingerprint: \(hid.hasSyntheticFingerprint)")
        } else {
            print("\n🧬 IOHIDEvent: UNAVAILABLE (private API not resolved)")
        }

        print("\n🎯 1-MajorRadius: \(strategies.0 ? "✅" : "❌") | 2-Tolerance: \(strategies.1 ? "✅" : "❌") | 3-TouchType: \(strategies.2 ? "✅" : "❌")")
        print("🎯 4-Estimation: \(strategies.3 ? "✅" : "❌") | 5-Force: \(strategies.4 ? "✅" : "❌") | 6-Call+Cap: \(strategies.5 ? "✅" : "❌")")
        print("🎯 7-SharePlay: \(strategies.6 ? "✅" : "❌") | 8-Timing: \(strategies.7 ? "✅" : "❌")")

        print("\n📊 SIGNALS: \(signalCount)/8 | Confidence: \(confidence.rawValue)")
        print("🚨 \(isDetected ? "🔴 REMOTE CONTROL DETECTED" : "🟢 NORMAL TOUCH")")
        print("==========================================\n")
    }
}
