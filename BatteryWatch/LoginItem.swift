import Observation
import ServiceManagement

/// "Abrir al iniciar sesión". El estado real lo tiene siempre el sistema.
@MainActor
@Observable
final class LoginItem {
    private(set) var isEnabled = false
    private(set) var needsApproval = false
    private(set) var errorMessage: String?

    func refresh() {
        let status = SMAppService.mainApp.status
        isEnabled = status == .enabled || status == .requiresApproval
        needsApproval = status == .requiresApproval
    }

    func setEnabled(_ enabled: Bool) {
        errorMessage = nil
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Puede fallar en builds sin firma o fuera de /Applications.
            errorMessage = "No se pudo cambiar: \(error.localizedDescription) Copia la app a /Applications e inténtalo de nuevo."
        }
        refresh()
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
