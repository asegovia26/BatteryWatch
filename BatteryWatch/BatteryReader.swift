import Foundation
import IOKit
import IOKit.ps

/// Foto puntual de la batería. No se guarda historial.
struct BatterySnapshot: Equatable, Sendable {
    var voltageMV: Int64?
    var amperageMA: Int64?
    var instantAmperageMA: Int64?
    var cycleCount: Int64?
    var temperatureCentiC: Int64?
    var externalConnected = false
    var isCharging = false
    var fullyCharged = false
    var adapter: Adapter?
    /// Última vez que macOS renovó el registro (cada ~60 s).
    var registryUpdated: Date?
    /// Sensores en vivo; tienen prioridad sobre el registro.
    var live: SMC.Sample?

    struct Adapter: Equatable, Sendable {
        var watts: Int64?
        var voltageMV: Int64?
        var currentMA: Int64?
        var name: String?
        var description: String?
        var manufacturer: String?
    }

    enum State: Equatable {
        case charging, discharging, dischargingOnAdapter, full, idle, unknown

        var title: String {
            switch self {
            case .charging: "Cargando"
            case .discharging: "Descargando"
            case .dischargingOnAdapter: "Descargando con adaptador"
            case .full: "Carga completa"
            case .idle: "En reposo / límite de carga"
            case .unknown: "Sin datos"
            }
        }
    }

    /// (mV × mA) / 1 000 000. Positivo cargando, negativo descargando.
    var watts: Double? {
        guard let currentVoltageMV, let currentMA else { return nil }
        return Double(currentVoltageMV * currentMA) / 1_000_000
    }

    /// Corriente y tensión van juntas: o las dos del SMC o las dos del registro.
    var isLive: Bool { live?.batteryCurrentMA != nil && live?.batteryVoltageMV != nil }
    var currentMA: Int64? { isLive ? live?.batteryCurrentMA : amperageMA }
    var currentVoltageMV: Int64? { isLive ? live?.batteryVoltageMV : voltageMV }

    var temperatureC: Double? {
        temperatureCentiC.map { Double($0) / 100 }
    }

    var state: State {
        guard let watts else { return .unknown }
        // Por debajo de 0,05 W se muestra "0.0 W": es ruido, no carga ni descarga.
        if watts >= 0.05 { return .charging }
        if watts <= -0.05 { return externalConnected ? .dischargingOnAdapter : .discharging }
        if !externalConnected { return .idle }
        return fullyCharged ? .full : .idle
    }
}

extension BatterySnapshot {
    /// `properties` son las de `AppleSmartBattery`; `packData` es el
    /// `BatteryData` del nodo hijo `AppleSmartBatteryPack`, si existe.
    init(properties: [String: Any], packData: [String: Any]? = nil) {
        // El registro publica los negativos como enteros de 64 bits en
        // complemento a dos; `int64Value` recupera el signo.
        func int(_ dictionary: [String: Any]?, _ key: String) -> Int64? {
            (dictionary?[key] as? NSNumber)?.int64Value
        }
        func bool(_ key: String) -> Bool {
            (properties[key] as? NSNumber)?.boolValue ?? false
        }

        voltageMV = int(properties, "Voltage")
        amperageMA = int(properties, "Amperage")
        instantAmperageMA = int(properties, "InstantAmperage")
        cycleCount = int(properties, "CycleCount")
        // En versiones recientes de macOS la temperatura solo está en el nodo del pack.
        temperatureCentiC = int(properties, "Temperature") ?? int(packData, "Temperature")
        externalConnected = bool("ExternalConnected")
        isCharging = bool("IsCharging")
        fullyCharged = bool("FullyCharged")

        registryUpdated = int(properties, "UpdateTime").map { Date(timeIntervalSince1970: TimeInterval($0)) }

        // Sin cargador, `AdapterDetails` solo trae `FamilyCode`.
        if externalConnected, let details = properties["AdapterDetails"] as? [String: Any] {
            adapter = Adapter(details: details)
        }
    }
}

extension BatterySnapshot.Adapter {
    init(details: [String: Any]) {
        func int(_ key: String) -> Int64? { (details[key] as? NSNumber)?.int64Value }
        self.init(
            watts: int("Watts"),
            voltageMV: int("AdapterVoltage") ?? int("Voltage"),
            currentMA: int("Current"),
            name: details["Name"] as? String,
            description: details["Description"] as? String,
            manufacturer: details["Manufacturer"] as? String
        )
    }
}

enum BatteryReader {
    /// `nil` si el Mac no tiene batería.
    static func read(smc: SMC? = nil) -> BatterySnapshot? {
        guard let properties = properties(ofClass: "AppleSmartBattery") else { return nil }
        var packData: [String: Any]?
        if properties["Temperature"] == nil {
            packData = self.properties(ofClass: "AppleSmartBatteryPack")?["BatteryData"] as? [String: Any]
        }
        var snapshot = BatterySnapshot(properties: properties, packData: packData)
        snapshot.live = smc?.sample()

        // El registro tarda hasta un minuto en enterarse de que se ha enchufado
        // o desenchufado el cargador; esta API responde al momento.
        let details = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
        snapshot.externalConnected = details != nil
        snapshot.adapter = details.map(BatterySnapshot.Adapter.init(details:))
        return snapshot
    }

    private static func properties(ofClass name: String) -> [String: Any]? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(name))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        var unmanaged: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0) == KERN_SUCCESS else {
            return nil
        }
        return unmanaged?.takeRetainedValue() as? [String: Any]
    }
}
