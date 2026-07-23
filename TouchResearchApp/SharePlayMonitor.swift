import GroupActivities
import Combine
import Foundation

protocol SharePlayStateProviding: AnyObject {
    var isEligibleForGroupSession: Bool { get }
    var onEligibilityChanged: ((Bool) -> Void)? { get set }
}

final class GroupActivitiesSharePlayMonitor: SharePlayStateProviding {

    private(set) var isEligibleForGroupSession: Bool = false {
        didSet {
            guard isEligibleForGroupSession != oldValue else { return }
            onEligibilityChanged?(isEligibleForGroupSession)
        }
    }

    var onEligibilityChanged: ((Bool) -> Void)?

    private let groupStateObserver = GroupStateObserver()
    private var cancellable: AnyCancellable?

    init() {
        isEligibleForGroupSession = groupStateObserver.isEligibleForGroupSession

        cancellable = groupStateObserver.$isEligibleForGroupSession
            .receive(on: DispatchQueue.main)
            .sink { [weak self] eligible in
                self?.isEligibleForGroupSession = eligible
            }
    }
}
