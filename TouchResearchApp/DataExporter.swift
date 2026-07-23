import Foundation
import UIKit

final class DataExporter {

    static func exportSession(_ session: TestSession) -> URL? {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let jsonData = try? encoder.encode(session) else { return nil }

        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsURL.appendingPathComponent("test_\(session.testId).json")

        do {
            try jsonData.write(to: fileURL)
            print("💾 Exported JSON: test_\(session.testId).json (\(session.events.count) events)")
            return fileURL
        } catch {
            return nil
        }
    }

    static func exportSessionAsCSV(_ session: TestSession) -> URL? {
        let headers = [
            "timestamp", "touchTimestamp", "phase",
            "majorRadius", "majorRadiusTolerance", "majorRadiusPercent", "toleranceRadiusRatio",
            "touchType", "force", "maximumPossibleForce",
            "altitudeAngle", "azimuthAngle",
            "locationX", "locationY", "tapCount",
            "hasEstimations", "hasExpectingUpdates", "estimatedProperties", "expectingUpdates",
            "estimationUpdateIndex", "coalescedTouchCount", "predictedTouchCount",
            "isScreenCaptured", "sceneCaptureActive", "isReplayKitRecording", "isReplayKitBroadcasting",
            "hasActiveCall", "isCallOutgoing", "isCallConnected",
            "isEligibleForGroupSession", "hasExternalDisplay", "captureSource",
            "interTouchInterval", "touchDuration",
            "detected", "signalCount", "confidenceLevel", "triggeredStrategies",
            "hid_senderID", "hid_isBuiltIn", "hid_isDisplayIntegrated",
            "hid_digitizerType", "hid_eventType",
            "hid_quality", "hid_density", "hid_irregularity",
            "hid_majorRadius", "hid_minorRadius", "hid_pressure",
            "hid_twist", "hid_digitizerX", "hid_digitizerY",
            "hid_isLikelyVirtualDevice", "hid_hasSyntheticFingerprint"
        ]

        var csvString = headers.joined(separator: ",") + "\n"

        for event in session.events {
            var row = [
                "\(event.timestamp)",
                "\(event.touchTimestamp)",
                event.phase,
                "\(event.majorRadius)",
                "\(event.majorRadiusTolerance)",
                "\(event.majorRadiusPercent)",
                "\(event.toleranceRadiusRatio)",
                event.touchType,
                "\(event.force)",
                "\(event.maximumPossibleForce)",
                "\(event.altitudeAngle)",
                "\(event.azimuthAngle)",
                "\(event.locationX)",
                "\(event.locationY)",
                "\(event.tapCount)",
                "\(event.hasEstimations)",
                "\(event.hasExpectingUpdates)",
                event.estimatedProperties,
                event.expectingUpdates,
                event.estimationUpdateIndex.map { "\($0)" } ?? "",
                "\(event.coalescedTouchCount)",
                "\(event.predictedTouchCount)",
                "\(event.isScreenCaptured)",
                "\(event.sceneCaptureActive)",
                "\(event.isReplayKitRecording)",
                "\(event.isReplayKitBroadcasting)",
                "\(event.hasActiveCall)",
                "\(event.isCallOutgoing)",
                "\(event.isCallConnected)",
                "\(event.isEligibleForGroupSession)",
                "\(event.hasExternalDisplay)",
                event.captureSource,
                event.interTouchInterval.map { "\($0)" } ?? "",
                event.touchDuration.map { "\($0)" } ?? "",
                "\(event.detectionResult.detected)",
                "\(event.detectionResult.signalCount)",
                event.detectionResult.confidenceLevel,
                event.detectionResult.triggeredStrategies.joined(separator: "|")
            ]

            if let hid = event.hidEventData {
                row.append(contentsOf: [
                    hid.senderID,
                    "\(hid.isBuiltIn)",
                    "\(hid.isDisplayIntegrated)",
                    "\(hid.digitizerType)",
                    "\(hid.hidEventType)",
                    "\(hid.quality)",
                    "\(hid.density)",
                    "\(hid.irregularity)",
                    "\(hid.hidMajorRadius)",
                    "\(hid.hidMinorRadius)",
                    "\(hid.hidPressure)",
                    "\(hid.twist)",
                    "\(hid.digitizerX)",
                    "\(hid.digitizerY)",
                    "\(hid.isLikelyVirtualDevice)",
                    "\(hid.hasSyntheticFingerprint)"
                ])
            } else {
                row.append(contentsOf: Array(repeating: "", count: 16))
            }

            csvString += row.joined(separator: ",") + "\n"
        }

        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let fileURL = documentsURL.appendingPathComponent("test_\(session.testId).csv")

        do {
            try csvString.write(to: fileURL, atomically: true, encoding: .utf8)
            print("💾 Exported CSV: test_\(session.testId).csv (\(session.events.count) rows)")
            return fileURL
        } catch {
            return nil
        }
    }
}
