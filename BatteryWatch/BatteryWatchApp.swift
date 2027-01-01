import AppKit
import SwiftUI

@main
struct BatteryWatchApp: App {
    @State private var monitor = BatteryMonitor()

    var body: some Scene {
        MenuBarExtra {
            PopoverView(monitor: monitor)
        } label: {
            Image(nsImage: MenuBarTitle.image(watts: barWatts))
                .accessibilityLabel(["BAT", barWatts].compactMap { $0 }.joined(separator: " "))
        }
        .menuBarExtraStyle(.window)
    }

    private var barWatts: String? {
        guard monitor.showWattsInBar, let watts = monitor.snapshot?.watts else { return nil }
        return Format.watts(watts)
    }
}

/// La etiqueta de `MenuBarExtra` ignora modificadores de fuente como
/// `.monospacedDigit()`, así que el texto se dibuja como imagen plantilla
/// (se adapta solo a barra clara u oscura).
enum MenuBarTitle {
    /// Sin W: "BAT" en una línea. Con W: dos líneas para ocupar poco ancho.
    static func image(watts: String?) -> NSImage {
        guard let watts else {
            return render([line("BAT", size: 11, weight: .semibold)], minimumWidth: 0)
        }
        // Ancho reservado para dos cifras, así los vecinos de la barra no se mueven.
        let reserved = line("−88.8 W", size: 10, weight: .medium).size().width
        return render(
            [line("BAT", size: 8, weight: .bold), line(watts, size: 10, weight: .medium)],
            minimumWidth: reserved
        )
    }

    private static func line(_ text: String, size: CGFloat, weight: NSFont.Weight) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor.black
        ])
    }

    private static func render(_ lines: [NSAttributedString], minimumWidth: CGFloat) -> NSImage {
        let width = ceil(max(minimumWidth, lines.map { $0.size().width }.max() ?? 0))
        let height: CGFloat = lines.count == 1 ? 14 : 21
        let image = NSImage(size: NSSize(width: width, height: height), flipped: true) { rect in
            let step = rect.height / CGFloat(lines.count)
            for (index, text) in lines.enumerated() {
                let size = text.size()
                text.draw(at: NSPoint(
                    x: (rect.width - size.width) / 2,
                    y: step * CGFloat(index) + (step - size.height) / 2
                ))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
