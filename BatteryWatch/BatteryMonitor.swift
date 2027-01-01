import Foundation
import Observation

/// Sondea la batería solo cuando alguien va a ver el dato:
/// con el popover abierto o con los W activados en la barra.
@MainActor
@Observable
final class BatteryMonitor {
    static let intervals = [1, 2, 5, 10, 30]

    private(set) var snapshot: BatterySnapshot?

    var showWattsInBar: Bool {
        didSet {
            UserDefaults.standard.set(showWattsInBar, forKey: "showWattsInBar")
            restart()
        }
    }

    var interval: Int {
        didSet {
            UserDefaults.standard.set(interval, forKey: "refreshInterval")
            restart()
        }
    }

    var popoverVisible = false {
        didSet { if popoverVisible != oldValue { restart() } }
    }

    @ObservationIgnored private let smc = SMC()
    @ObservationIgnored private var polling: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: ["showWattsInBar": true, "refreshInterval": 2])
        showWattsInBar = defaults.bool(forKey: "showWattsInBar")
        let stored = defaults.integer(forKey: "refreshInterval")
        interval = Self.intervals.contains(stored) ? stored : 2
        restart()
    }

    private func refresh() {
        let new = BatteryReader.read(smc: smc)
        if new != snapshot { snapshot = new }
    }

    private func restart() {
        polling?.cancel()
        polling = nil
        refresh()
        guard showWattsInBar || popoverVisible else { return }

        // Con el popover abierto se actualiza cada segundo.
        let seconds = popoverVisible ? 1 : Double(interval)
        polling = Task { [weak self] in
            while !Task.isCancelled {
                // La tolerancia permite a macOS agrupar despertares.
                try? await Task.sleep(for: .seconds(seconds), tolerance: .seconds(seconds * 0.2))
                guard !Task.isCancelled else { return }
                self?.refresh()
            }
        }
    }
}
