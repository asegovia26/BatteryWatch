import SwiftUI

// Liquid Glass en macOS 26 o posterior; materiales estándar en versiones anteriores.

extension View {
    @ViewBuilder
    func glassCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        if #available(macOS 26.0, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
        }
    }

    @ViewBuilder
    func glassButton() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glass)
        } else {
            buttonStyle(.bordered)
        }
    }
}

struct GlassGroup<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        if #available(macOS 26.0, *) {
            GlassEffectContainer(spacing: 8) { stack }
        } else {
            stack
        }
    }

    private var stack: some View {
        VStack(spacing: 10) { content }
    }
}
