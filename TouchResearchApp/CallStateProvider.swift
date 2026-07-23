import CallKit

struct CallState {
    let isActive: Bool
    let isOutgoing: Bool
    let hasConnected: Bool
    let isOnHold: Bool
    let activeCallCount: Int
}

protocol CallStateProviding: AnyObject {
    var hasActiveCall: Bool { get }
    var callState: CallState { get }
    var onCallStateChanged: ((Bool) -> Void)? { get set }
}

final class CallKitStateProvider: CallStateProviding {

    private(set) var hasActiveCall: Bool = false {
        didSet {
            guard hasActiveCall != oldValue else { return }
            onCallStateChanged?(hasActiveCall)
        }
    }

    private(set) var callState: CallState = CallState(
        isActive: false, isOutgoing: false, hasConnected: false, isOnHold: false, activeCallCount: 0
    )

    var onCallStateChanged: ((Bool) -> Void)?

    private let callObserver = CXCallObserver()
    private let delegateProxy: CallObserverDelegateProxy

    init() {
        delegateProxy = CallObserverDelegateProxy()
        delegateProxy.onCallChanged = { [weak self] calls in
            self?.evaluateCallState(calls)
        }
        callObserver.setDelegate(delegateProxy, queue: .main)
        evaluateCallState(callObserver.calls)
    }

    private func evaluateCallState(_ calls: [CXCall]) {
        let activeCalls = calls.filter { !$0.hasEnded }
        hasActiveCall = !activeCalls.isEmpty

        if let primary = activeCalls.first {
            callState = CallState(
                isActive: true,
                isOutgoing: primary.isOutgoing,
                hasConnected: primary.hasConnected,
                isOnHold: primary.isOnHold,
                activeCallCount: activeCalls.count
            )
        } else {
            callState = CallState(
                isActive: false, isOutgoing: false, hasConnected: false, isOnHold: false, activeCallCount: 0
            )
        }
    }
}

private final class CallObserverDelegateProxy: NSObject, CXCallObserverDelegate {

    var onCallChanged: (([CXCall]) -> Void)?

    func callObserver(_ callObserver: CXCallObserver, callChanged call: CXCall) {
        onCallChanged?(callObserver.calls)
    }
}
