import UIKit
import ObjectiveC

struct HIDEventData {
    let senderID: UInt64
    let isBuiltIn: Int
    let isDisplayIntegrated: Int
    let digitizerType: Int
    let eventMask: Int
    let range: Int
    let touch: Int
    let hidEventType: UInt32
    let quality: Double
    let density: Double
    let irregularity: Double
    let hidMajorRadius: Double
    let hidMinorRadius: Double
    let hidPressure: Double
    let twist: Double
    let tiltX: Double
    let tiltY: Double
    let digitizerX: Double
    let digitizerY: Double

    var senderIDHex: String {
        String(format: "0x%016llX", senderID)
    }

    var isLikelyVirtualDevice: Bool {
        isBuiltIn == 0 || isDisplayIntegrated == 0
    }

    var hasSyntheticFingerprint: Bool {
        quality == 0 && density == 0 && irregularity == 0
    }

    static let unavailable = HIDEventData(
        senderID: 0, isBuiltIn: -1, isDisplayIntegrated: -1,
        digitizerType: -1, eventMask: -1, range: -1, touch: -1,
        hidEventType: 0, quality: -1, density: -1, irregularity: -1,
        hidMajorRadius: -1, hidMinorRadius: -1, hidPressure: -1,
        twist: -1, tiltX: -1, tiltY: -1, digitizerX: -1, digitizerY: -1
    )
}

protocol HIDEventExtracting {
    func extractHIDData(from event: UIEvent) -> HIDEventData?
}

final class IOHIDEventExtractor: HIDEventExtracting {

    private let getType: GetTypeFn?
    private let getSenderID: GetSenderIDFn?
    private let getIntValue: GetIntValueFn?
    private let getFloatValue: GetFloatValueFn?

    private typealias GetTypeFn = @convention(c) (OpaquePointer) -> UInt32
    private typealias GetSenderIDFn = @convention(c) (OpaquePointer) -> UInt64
    private typealias GetIntValueFn = @convention(c) (OpaquePointer, UInt32) -> Int
    private typealias GetFloatValueFn = @convention(c) (OpaquePointer, UInt32) -> Double

    private typealias HIDEventGetter = @convention(c) (AnyObject, Selector) -> OpaquePointer?
    private let hidEventSelector = sel_registerName("_hidEvent")

    private enum BaseField {
        static let isBuiltIn: UInt32 = 4
    }

    private enum DigitizerField {
        static let base: UInt32 = 11 << 16
        static let x: UInt32 = base
        static let y: UInt32 = base + 1
        static let buttonMask: UInt32 = base + 3
        static let type: UInt32 = base + 4
        static let index: UInt32 = base + 5
        static let identity: UInt32 = base + 6
        static let eventMask: UInt32 = base + 7
        static let range: UInt32 = base + 8
        static let touch: UInt32 = base + 9
        static let pressure: UInt32 = base + 10
        static let twist: UInt32 = base + 12
        static let tiltX: UInt32 = base + 13
        static let tiltY: UInt32 = base + 14
        static let quality: UInt32 = base + 15
        static let density: UInt32 = base + 16
        static let irregularity: UInt32 = base + 17
        static let majorRadius: UInt32 = base + 18
        static let minorRadius: UInt32 = base + 19
        static let isDisplayIntegrated: UInt32 = base + 21
    }

    init() {
        let handle = dlopen(nil, RTLD_NOW)

        getType = IOHIDEventExtractor.loadSymbol(handle, "_IOHIDEventGetType")
            ?? IOHIDEventExtractor.loadSymbol(handle, "IOHIDEventGetType")

        getSenderID = IOHIDEventExtractor.loadSymbol(handle, "_IOHIDEventGetSenderID")
            ?? IOHIDEventExtractor.loadSymbol(handle, "IOHIDEventGetSenderID")

        getIntValue = IOHIDEventExtractor.loadSymbol(handle, "_IOHIDEventGetIntegerValue")
            ?? IOHIDEventExtractor.loadSymbol(handle, "IOHIDEventGetIntegerValue")

        getFloatValue = IOHIDEventExtractor.loadSymbol(handle, "_IOHIDEventGetFloatValue")
            ?? IOHIDEventExtractor.loadSymbol(handle, "IOHIDEventGetFloatValue")
    }

    func extractHIDData(from event: UIEvent) -> HIDEventData? {
        guard let hidRef = obtainHIDEventRef(from: event) else { return nil }

        let eventType = getType?(hidRef) ?? 0
        let senderID = getSenderID?(hidRef) ?? 0

        return HIDEventData(
            senderID: senderID,
            isBuiltIn: readInt(hidRef, BaseField.isBuiltIn),
            isDisplayIntegrated: readInt(hidRef, DigitizerField.isDisplayIntegrated),
            digitizerType: readInt(hidRef, DigitizerField.type),
            eventMask: readInt(hidRef, DigitizerField.eventMask),
            range: readInt(hidRef, DigitizerField.range),
            touch: readInt(hidRef, DigitizerField.touch),
            hidEventType: eventType,
            quality: readFloat(hidRef, DigitizerField.quality),
            density: readFloat(hidRef, DigitizerField.density),
            irregularity: readFloat(hidRef, DigitizerField.irregularity),
            hidMajorRadius: readFloat(hidRef, DigitizerField.majorRadius),
            hidMinorRadius: readFloat(hidRef, DigitizerField.minorRadius),
            hidPressure: readFloat(hidRef, DigitizerField.pressure),
            twist: readFloat(hidRef, DigitizerField.twist),
            tiltX: readFloat(hidRef, DigitizerField.tiltX),
            tiltY: readFloat(hidRef, DigitizerField.tiltY),
            digitizerX: readFloat(hidRef, DigitizerField.x),
            digitizerY: readFloat(hidRef, DigitizerField.y)
        )
    }

    private func obtainHIDEventRef(from event: UIEvent) -> OpaquePointer? {
        guard event.responds(to: hidEventSelector),
              let msgSendPtr = dlsym(dlopen(nil, RTLD_NOW), "objc_msgSend") else {
            return nil
        }

        let msgSend = unsafeBitCast(msgSendPtr, to: HIDEventGetter.self)
        return msgSend(event, hidEventSelector)
    }

    private func readInt(_ ref: OpaquePointer, _ field: UInt32) -> Int {
        getIntValue?(ref, field) ?? -1
    }

    private func readFloat(_ ref: OpaquePointer, _ field: UInt32) -> Double {
        getFloatValue?(ref, field) ?? -1
    }

    private static func loadSymbol<T>(_ handle: UnsafeMutableRawPointer?, _ name: String) -> T? {
        guard let ptr = dlsym(handle, name) else { return nil }
        return unsafeBitCast(ptr, to: T.self)
    }
}
