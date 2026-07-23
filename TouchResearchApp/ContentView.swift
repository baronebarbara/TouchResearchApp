import SwiftUI

struct ContentView: View {

    @StateObject private var analyzer = TouchAnalyzer()
    @State private var selectedScenario: TestScenario = .normalTouch
    @State private var showingExportSheet = false
    @State private var exportedFileURL: URL?
    @State private var darwinMonitor = DarwinNotificationMonitor()
    @State private var darwinNotifications: [DarwinNotificationEntry] = []
    @State private var isDarwinMonitoring = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 16) {
                    environmentStatusBar
                    if let touchData = analyzer.lastTouchData {
                        touchDataSection(touchData)
                        hidEventSection
                        contextSignalsSection(touchData)
                        strategyResultsSection(touchData)
                        detectionVerdictSection(touchData)
                    } else {
                        placeholderSection
                    }
                    statisticsSection
                    darwinNotificationSection
                    testControlsSection
                }
                .padding()
            }
            .navigationTitle("Remote Control POC v3")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { setupTouchInterceptor() }
            .sheet(isPresented: $showingExportSheet) {
                if let url = exportedFileURL {
                    ShareSheet(items: [url])
                }
            }
        }
    }

    // MARK: - Environment Status

    private var environmentStatusBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                envIndicator("Captured", active: analyzer.isScreenCaptured, color: .orange)
                envIndicator("Call", active: analyzer.hasActiveCall, color: .purple)
                envIndicator("SharePlay", active: analyzer.isEligibleForGroupSession, color: .pink)
                envIndicator("External", active: analyzer.hasExternalDisplay, color: .blue)
            }
        }
        .padding(10)
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private func envIndicator(_ label: String, active: Bool, color: Color) -> some View {
        VStack(spacing: 4) {
            Circle()
                .fill(active ? color : Color.gray.opacity(0.3))
                .frame(width: 10, height: 10)
            Text(label)
                .font(.system(size: 9))
                .foregroundColor(active ? color : .secondary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Touch Data

    private func touchDataSection(_ data: TouchAnalyzer.TouchData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Touch Properties")
            Divider()
            dataRow("Phase", value: analyzer.phaseString(data.phase))
            dataRow("TouchType", value: analyzer.touchTypeString(data.touchType), highlight: data.isTouchTypeDetected)
            dataRow("MajorRadius", value: formatPx(data.majorRadius, percent: data.majorRadiusPercent), highlight: data.isMajorRadiusDetected)
            dataRow("Tolerance", value: String(format: "%.4f px", data.majorRadiusTolerance), highlight: data.isToleranceAnomalyDetected)
            dataRow("Tolerance/Radius", value: String(format: "%.6f", data.toleranceRadiusRatio), highlight: data.isToleranceAnomalyDetected)
            dataRow("Force", value: String(format: "%.2f / %.2f", data.force, data.maximumPossibleForce))
            dataRow("Altitude", value: String(format: "%.4f rad", data.altitudeAngle))
            dataRow("Azimuth", value: String(format: "%.4f rad", data.azimuthAngle))
            dataRow("Estimations", value: data.hasEstimations ? "Yes" : "None", highlight: !data.hasEstimations)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    // MARK: - IOHIDEvent (Low-Level)

    private var hidEventSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("IOHIDEvent (Private/Low-Level)")
            Divider()

            if let hid = analyzer.lastHIDData {
                dataRow("SenderID", value: hid.senderIDHex, highlight: true)
                dataRow("BuiltIn", value: "\(hid.isBuiltIn)", highlight: hid.isBuiltIn == 0)
                dataRow("DisplayIntegrated", value: "\(hid.isDisplayIntegrated)", highlight: hid.isDisplayIntegrated == 0)
                dataRow("DigitizerType", value: "\(hid.digitizerType)")
                dataRow("EventType", value: "\(hid.hidEventType)")
                dataRow("EventMask", value: "\(hid.eventMask)")

                Divider()
                Text("Digitizer Fingerprint")
                    .font(.caption2)
                    .foregroundColor(.secondary)

                dataRow("Quality", value: String(format: "%.4f", hid.quality), highlight: hid.quality == 0)
                dataRow("Density", value: String(format: "%.4f", hid.density), highlight: hid.density == 0)
                dataRow("Irregularity", value: String(format: "%.4f", hid.irregularity), highlight: hid.irregularity == 0)
                dataRow("HID MajorRadius", value: String(format: "%.4f", hid.hidMajorRadius))
                dataRow("HID MinorRadius", value: String(format: "%.4f", hid.hidMinorRadius))
                dataRow("HID Pressure", value: String(format: "%.4f", hid.hidPressure))
                dataRow("Twist", value: String(format: "%.4f", hid.twist))
                dataRow("Digitizer X", value: String(format: "%.6f", hid.digitizerX))
                dataRow("Digitizer Y", value: String(format: "%.6f", hid.digitizerY))

                Divider()
                HStack {
                    hidVerdictBadge(
                        label: "Virtual Device",
                        triggered: hid.isLikelyVirtualDevice
                    )
                    hidVerdictBadge(
                        label: "Synthetic Touch",
                        triggered: hid.hasSyntheticFingerprint
                    )
                }
            } else {
                HStack {
                    Image(systemName: "lock.shield")
                        .foregroundColor(.gray)
                    Text("IOHIDEvent not available (private API)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private func hidVerdictBadge(label: String, triggered: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: triggered ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .font(.caption2)
            Text(label)
                .font(.caption2)
        }
        .foregroundColor(triggered ? .red : .green)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(triggered ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
        .cornerRadius(6)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Context Signals

    private func contextSignalsSection(_ data: TouchAnalyzer.TouchData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Context Signals")
            Divider()
            dataRow("Screen Captured", value: data.isScreenCaptured ? "YES" : "NO", highlight: data.isScreenCaptured)
            dataRow("Active Call (CallKit)", value: data.hasActiveCall ? "YES" : "NO", highlight: data.hasActiveCall)
            dataRow("SharePlay Eligible", value: data.isEligibleForGroupSession ? "YES" : "NO", highlight: data.isEligibleForGroupSession)
            dataRow("External Display", value: data.hasExternalDisplay ? "YES" : "NO", highlight: data.hasExternalDisplay)

            Divider()

            HStack {
                Text("Capture Source")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                Text(data.captureSource.rawValue)
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(captureSourceColor(data.captureSource))
            }

            if let interval = data.interTouchInterval {
                dataRow("Inter-Touch Interval", value: String(format: "%.4fs", interval), highlight: data.isTimingAnomalyDetected)
            }
            if let duration = data.touchDuration {
                dataRow("Touch Duration", value: String(format: "%.4fs", duration))
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private func captureSourceColor(_ source: TouchAnalyzer.CaptureSource) -> Color {
        switch source {
        case .none: return .gray
        case .faceTimeSharePlay: return .pink
        case .thirdPartyScreenShare: return .orange
        case .airPlayOrHDMI: return .blue
        case .screenRecording: return .secondary
        case .unknown: return .secondary
        }
    }

    // MARK: - Strategy Results

    private func strategyResultsSection(_ data: TouchAnalyzer.TouchData) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionHeader("Strategies (\(data.signalCount)/8)")
            Divider()
            strategyRow("1. MajorRadius (>90%)", detected: data.isMajorRadiusDetected)
            strategyRow("2. Tolerance Anomaly", detected: data.isToleranceAnomalyDetected)
            strategyRow("3. TouchType (indirect)", detected: data.isTouchTypeDetected)
            strategyRow("4. Estimation (empty)", detected: data.isEstimationDetected)
            strategyRow("5. Force Pattern", detected: data.isForcePatternDetected)
            strategyRow("6. Call + Capture", detected: data.isCallAndCaptureDetected)
            strategyRow("7. SharePlay + Capture", detected: data.isSharePlayDetected)
            strategyRow("8. Timing Anomaly", detected: data.isTimingAnomalyDetected)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    // MARK: - Detection Verdict

    private func detectionVerdictSection(_ data: TouchAnalyzer.TouchData) -> some View {
        VStack(spacing: 10) {
            HStack {
                Image(systemName: data.isRemoteControlDetected ? "exclamationmark.triangle.fill" : "checkmark.shield.fill")
                    .font(.title2)
                    .foregroundColor(data.isRemoteControlDetected ? .red : .green)

                VStack(alignment: .leading, spacing: 2) {
                    Text(data.isRemoteControlDetected ? "REMOTE CONTROL DETECTED" : "NORMAL TOUCH")
                        .font(.headline)
                        .foregroundColor(data.isRemoteControlDetected ? .red : .green)

                    Text("Confidence: \(data.confidenceLevel.rawValue)")
                        .font(.subheadline)
                        .foregroundColor(confidenceColor(data.confidenceLevel))

                    Text("Source: \(data.captureSource.rawValue)")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer()
            }

            confidenceBar(data.confidenceLevel)
        }
        .padding()
        .background(data.isRemoteControlDetected ? Color.red.opacity(0.08) : Color.green.opacity(0.08))
        .cornerRadius(10)
    }

    private func confidenceBar(_ level: TouchAnalyzer.ConfidenceLevel) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.gray.opacity(0.2))
                RoundedRectangle(cornerRadius: 4)
                    .fill(confidenceColor(level))
                    .frame(width: geo.size.width * confidenceProgress(level))
            }
        }
        .frame(height: 8)
    }

    private func confidenceProgress(_ level: TouchAnalyzer.ConfidenceLevel) -> CGFloat {
        switch level {
        case .none: return 0
        case .low: return 0.25
        case .medium: return 0.50
        case .high: return 0.75
        case .critical: return 1.0
        }
    }

    private func confidenceColor(_ level: TouchAnalyzer.ConfidenceLevel) -> Color {
        switch level {
        case .none: return .gray
        case .low: return .yellow
        case .medium: return .orange
        case .high: return .red
        case .critical: return .purple
        }
    }

    // MARK: - Placeholder

    private var placeholderSection: some View {
        VStack(spacing: 10) {
            Image(systemName: "hand.tap")
                .font(.system(size: 60))
                .foregroundColor(.gray)
            Text("Tap anywhere to start")
                .font(.headline)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(40)
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    // MARK: - Statistics

    private var statisticsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionHeader("Statistics")
            Divider()
            HStack {
                statBox(title: "Raw", value: "\(analyzer.eventCount)", color: .primary)
                statBox(title: "Debounce", value: "\(analyzer.eventCountWithDebounce)", color: .blue)
                statBox(title: "StateMachine", value: "\(analyzer.stateMachineEventCount)", color: .purple)
            }
            HStack {
                statBox(title: "Detected", value: "\(analyzer.detectedCount)", color: .red)
                statBox(title: "Rate", value: detectionRateString, color: .orange)
                statBox(title: "SM State", value: analyzer.remoteControlState.rawValue, color: stateMachineColor)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private var stateMachineColor: Color {
        switch analyzer.remoteControlState {
        case .idle: return .green
        case .detected: return .red
        case .cooldown: return .orange
        }
    }

    private func statBox(title: String, value: String, color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundColor(.secondary)
            Text(value)
                .font(.title3)
                .fontWeight(.bold)
                .foregroundColor(color)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Test Controls

    private var testControlsSection: some View {
        VStack(spacing: 12) {
            sectionHeader("Test Scenario")

            Picker("Scenario", selection: $selectedScenario) {
                ForEach(ScenarioCategory.allCases, id: \.self) { category in
                    Section(header: Text(category.rawValue)) {
                        ForEach(TestScenario.allCases.filter { $0.category == category }) { scenario in
                            Label(scenario.rawValue, systemImage: scenario.icon)
                                .tag(scenario)
                        }
                    }
                }
            }
            .pickerStyle(.menu)
            .padding(8)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(8)

            Text(selectedScenario.description)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            HStack(spacing: 12) {
                if analyzer.isRecording {
                    Button(action: stopRecording) {
                        Label("Stop & Export", systemImage: "stop.circle.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                } else {
                    Button(action: startRecording) {
                        Label("Start Recording", systemImage: "record.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)

                    Button(action: resetStats) {
                        Label("Reset", systemImage: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                }
            }

            if analyzer.isRecording {
                HStack {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                    Text("Recording \(selectedScenario.rawValue)...")
                        .font(.caption)
                        .foregroundColor(.red)
                }
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    // MARK: - Darwin Notifications

    private var darwinNotificationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionHeader("Darwin Notifications")
                Spacer()
                Text("\(darwinNotifications.count)")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(.systemGray5))
                    .cornerRadius(4)
            }

            Divider()

            HStack(spacing: 12) {
                Button(action: toggleDarwinMonitor) {
                    Label(
                        isDarwinMonitoring ? "Stop Monitor" : "Start Monitor",
                        systemImage: isDarwinMonitoring ? "antenna.radiowaves.left.and.right.slash" : "antenna.radiowaves.left.and.right"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(isDarwinMonitoring ? .red : .cyan)

                if !darwinNotifications.isEmpty {
                    Button(action: exportDarwinLog) {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                    .buttonStyle(.bordered)

                    Button(action: resetDarwinLog) {
                        Label("Clear", systemImage: "trash")
                    }
                    .buttonStyle(.bordered)
                    .tint(.gray)
                }
            }

            if isDarwinMonitoring {
                HStack {
                    Circle()
                        .fill(Color.cyan)
                        .frame(width: 8, height: 8)
                    Text("Listening for system notifications...")
                        .font(.caption)
                        .foregroundColor(.cyan)
                }
            }

            if !darwinNotifications.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(darwinNotifications.suffix(10).reversed(), id: \.timestamp) { entry in
                        HStack(alignment: .top, spacing: 6) {
                            Text(entry.formattedTime)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundColor(.secondary)
                            Text(entry.name)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundColor(.cyan)
                                .lineLimit(1)
                        }
                    }

                    if darwinNotifications.count > 10 {
                        Text("... +\(darwinNotifications.count - 10) earlier")
                            .font(.system(size: 9))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(8)
                .background(Color.black.opacity(0.05))
                .cornerRadius(6)
            }
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(10)
    }

    private func toggleDarwinMonitor() {
        if isDarwinMonitoring {
            darwinMonitor.stopMonitoring()
        } else {
            darwinMonitor.onNotificationReceived = { entry in
                darwinNotifications.append(entry)
            }
            darwinMonitor.startMonitoring()
        }
        isDarwinMonitoring = darwinMonitor.isMonitoring
    }

    private func exportDarwinLog() {
        if let url = darwinMonitor.exportLog() {
            exportedFileURL = url
            showingExportSheet = true
        }
    }

    private func resetDarwinLog() {
        darwinMonitor.reset()
        darwinNotifications.removeAll()
    }

    // MARK: - Shared Components

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.headline)
    }

    private func dataRow(_ label: String, value: String, highlight: Bool = false) -> some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.caption)
                .fontWeight(highlight ? .bold : .regular)
                .foregroundColor(highlight ? .orange : .primary)
        }
    }

    private func strategyRow(_ name: String, detected: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: detected ? "checkmark.circle.fill" : "circle")
                .font(.caption)
                .foregroundColor(detected ? .orange : .gray)
            Text(name)
                .font(.caption)
            Spacer()
            Text(detected ? "TRIGGERED" : "NO")
                .font(.caption2)
                .foregroundColor(detected ? .orange : .gray)
        }
    }

    // MARK: - Computed Properties

    private var detectionRateString: String {
        guard analyzer.eventCount > 0 else { return "0%" }
        let rate = (Double(analyzer.detectedCount) / Double(analyzer.eventCount)) * 100.0
        return String(format: "%.1f%%", rate)
    }

    private func formatPx(_ value: CGFloat, percent: Double) -> String {
        String(format: "%.1f px (%.1f%%)", value, percent)
    }

    // MARK: - Actions

    private func setupTouchInterceptor() {
        TouchInterceptor.shared.setup { touch, event, view in
            analyzer.analyzeTouch(touch, event: event, in: view)
        }
    }

    private func startRecording() {
        analyzer.startRecording(scenario: selectedScenario)
    }

    private func stopRecording() {
        guard let session = analyzer.stopRecording() else { return }
        if let jsonURL = DataExporter.exportSession(session) {
            exportedFileURL = jsonURL
            showingExportSheet = true
        }
        _ = DataExporter.exportSessionAsCSV(session)
    }

    private func resetStats() {
        analyzer.reset()
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
