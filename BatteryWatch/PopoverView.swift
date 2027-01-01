import AppKit
import SwiftUI

struct PopoverView: View {
    @Bindable var monitor: BatteryMonitor
    @State private var loginItem = LoginItem()

    var body: some View {
        GlassGroup {
            if let snapshot = monitor.snapshot {
                header(snapshot)
                details(snapshot)
                adapter(snapshot)
            } else {
                Text("No se ha encontrado ninguna batería en este Mac.")
                    .card()
            }
            settings
        }
        .padding(12)
        .frame(width: 320)
        .background(WindowVisibility { visible in
            monitor.popoverVisible = visible
            if visible { loginItem.refresh() }
        })
    }

    private func header(_ snapshot: BatterySnapshot) -> some View {
        VStack(spacing: 2) {
            Text(Format.watts(snapshot.watts))
                .font(.system(size: 36, weight: .semibold, design: .rounded))
                .monospacedDigit()
            Text(snapshot.state.title)
                .foregroundStyle(.secondary)
        }
        .card(alignment: .center)
    }

    private func details(_ snapshot: BatterySnapshot) -> some View {
        VStack(spacing: 6) {
            if snapshot.isLive {
                Row("Corriente", Format.current(snapshot.currentMA))
                Row("Tensión", Format.voltage(snapshot.currentVoltageMV))
                if let watts = snapshot.live?.systemWatts {
                    Row("Consumo del Mac", Format.power(watts))
                }
                if let watts = snapshot.live?.adapterInputWatts, snapshot.externalConnected {
                    Row("Entra del adaptador", Format.power(watts))
                }
                Divider()
            }
            Text(snapshot.registryUpdated.map { "Registro de macOS · \($0.formatted(date: .omitted, time: .standard))" } ?? "Registro de macOS")
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Row("Amperage", Format.current(snapshot.amperageMA))
            Row("InstantAmperage", Format.current(snapshot.instantAmperageMA))
            Row("Voltage", Format.voltage(snapshot.voltageMV))
            Divider()
            Row("Ciclos", snapshot.cycleCount.map(String.init) ?? Format.missing)
            Row("Temperatura", Format.temperature(snapshot.temperatureC))
        }
        .card()
    }

    private func adapter(_ snapshot: BatterySnapshot) -> some View {
        VStack(spacing: 6) {
            if let adapter = snapshot.adapter {
                Row("Adaptador", adapter.watts.map { "\($0) W" } ?? Format.missing)
                if let name = adapter.name { Row("Nombre", name) }
                if let description = adapter.description { Row("Tipo", description) }
                if let manufacturer = adapter.manufacturer { Row("Fabricante", manufacturer) }
                if let millivolts = adapter.voltageMV { Row("Tensión", Format.voltage(millivolts)) }
                if let milliamps = adapter.currentMA { Row("Corriente máx.", Format.current(milliamps)) }
            } else {
                Row("Adaptador", snapshot.externalConnected ? Format.missing : "Sin conectar")
            }
        }
        .card()
    }

    private var settings: some View {
        VStack(alignment: .leading, spacing: 8) {
            SwitchRow("Mostrar W en la barra", isOn: $monitor.showWattsInBar)
            SwitchRow("Abrir al iniciar sesión", isOn: Binding(
                get: { loginItem.isEnabled },
                set: { loginItem.setEnabled($0) }
            ))

            if loginItem.needsApproval {
                Button("Aprobar en Ajustes del Sistema…") { loginItem.openSystemSettings() }
                    .buttonStyle(.link)
            }
            if let message = loginItem.errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Picker("Actualizar cada", selection: $monitor.interval) {
                ForEach(BatteryMonitor.intervals, id: \.self) { seconds in
                    Text("\(seconds) s").tag(seconds)
                }
            }

            HStack {
                Spacer()
                Button("Salir") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
                    .glassButton()
            }
        }
        .card()
    }
}

private struct Row: View {
    let label: String
    let value: String

    init(_ label: String, _ value: String) {
        self.label = label
        self.value = value
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }
}

private struct SwitchRow: View {
    let label: String
    @Binding var isOn: Bool

    init(_ label: String, isOn: Binding<Bool>) {
        self.label = label
        _isOn = isOn
    }

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            Toggle(label, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }
}

private extension View {
    func card(alignment: Alignment = .leading) -> some View {
        frame(maxWidth: .infinity, alignment: alignment)
            .padding(12)
            .glassCard()
    }
}

/// `onDisappear` no es fiable en `MenuBarExtra(.window)`: la vista sigue viva
/// al cerrar el popover. Se observa la visibilidad real de la ventana.
private struct WindowVisibility: NSViewRepresentable {
    let onChange: @MainActor (Bool) -> Void

    func makeNSView(context: Context) -> Probe { Probe(onChange: onChange) }
    func updateNSView(_ view: Probe, context: Context) { view.onChange = onChange }

    final class Probe: NSView {
        var onChange: @MainActor (Bool) -> Void

        init(onChange: @escaping @MainActor (Bool) -> Void) {
            self.onChange = onChange
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("init(coder:) no se usa") }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            guard let window else { return }
            center.addObserver(
                self,
                selector: #selector(report),
                name: NSWindow.didChangeOcclusionStateNotification,
                object: window
            )
            report()
        }

        @objc private func report() {
            let visible = window?.occlusionState.contains(.visible) ?? false
            // Fuera del ciclo de actualización de SwiftUI.
            Task { @MainActor in onChange(visible) }
        }
    }
}
