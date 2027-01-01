import Foundation
import IOKit

/// Lectura (solo lectura) de sensores del SMC, que cambian cada segundo.
/// Las claves no están documentadas: si una falta, se devuelve `nil`.
final class SMC {
    struct Sample: Equatable, Sendable {
        /// Corriente de la batería con signo (`B0AC`).
        var batteryCurrentMA: Int64?
        /// Tensión de la batería (`B0AV`).
        var batteryVoltageMV: Int64?
        /// Consumo total del sistema (`PSTR`).
        var systemWatts: Double?
        /// Potencia que entra por el adaptador (`PDTR`).
        var adapterInputWatts: Double?
    }

    // Disposición de la estructura de 80 bytes que espera `AppleSMC`.
    private enum Layout {
        static let size = 80
        static let dataSize = 28
        static let result = 40
        static let command = 42
        static let bytes = 48
    }

    private let connection: io_connect_t

    init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != IO_OBJECT_NULL else { return nil }
        defer { IOObjectRelease(service) }

        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else { return nil }
        self.connection = connection
    }

    deinit { IOServiceClose(connection) }

    func sample() -> Sample {
        Sample(
            batteryCurrentMA: integer("B0AC", type: "si16").map { Int64(Int16(bitPattern: $0)) },
            batteryVoltageMV: integer("B0AV", type: "ui16").map(Int64.init),
            systemWatts: float("PSTR"),
            adapterInputWatts: float("PDTR")
        )
    }

    private func integer(_ key: String, type: String) -> UInt16? {
        guard let bytes = read(key, type: type), bytes.count == 2 else { return nil }
        // Apple Silicon publica estos enteros en little-endian; Intel, en big-endian.
        #if arch(arm64)
        return UInt16(bytes[1]) << 8 | UInt16(bytes[0])
        #else
        return UInt16(bytes[0]) << 8 | UInt16(bytes[1])
        #endif
    }

    private func float(_ key: String) -> Double? {
        guard let bytes = read(key, type: "flt "), bytes.count == 4 else { return nil }
        let value = bytes.withUnsafeBytes { $0.loadUnaligned(as: Float.self) }
        return value.isFinite ? Double(value) : nil
    }

    private func read(_ key: String, type: String) -> [UInt8]? {
        var request = [UInt8](repeating: 0, count: Layout.size)
        let code = key.utf8.reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        withUnsafeBytes(of: code) { request.replaceSubrange(0..<4, with: $0) }

        request[Layout.command] = 9 // información de la clave
        guard let info = call(request) else { return nil }
        let size = Int(info[Layout.dataSize])
        let typeBytes = info[32..<36].reversed()
        guard size > 0, size <= 32, typeBytes.elementsEqual(type.utf8) else { return nil }

        request[Layout.dataSize] = info[Layout.dataSize]
        request[Layout.command] = 5 // leer valor
        guard let output = call(request) else { return nil }
        return Array(output[Layout.bytes..<Layout.bytes + size])
    }

    private func call(_ input: [UInt8]) -> [UInt8]? {
        var output = [UInt8](repeating: 0, count: Layout.size)
        var size = Layout.size
        let status = IOConnectCallStructMethod(connection, 2, input, Layout.size, &output, &size)
        return status == KERN_SUCCESS && output[Layout.result] == 0 ? output : nil
    }
}
