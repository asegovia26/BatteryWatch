// Genera el icono de la app: swift Tools/make-icon.swift salida.png
import AppKit

let side = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side, pixelsHigh: side, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

// Cuadrícula de iconos de macOS: placa de 824 px centrada en 1024.
let plate = NSRect(x: 100, y: 100, width: 824, height: 824)
let shape = NSBezierPath(roundedRect: plate, xRadius: 186, yRadius: 186)
NSGradient(starting: color(0x0B1026), ending: color(0x243B6B))!.draw(in: shape, angle: 90)

let center = NSPoint(x: 512, y: 490)
func arc(from: CGFloat, to: CGFloat) -> NSBezierPath {
    let path = NSBezierPath()
    path.appendArc(withCenter: center, radius: 280, startAngle: from, endAngle: to, clockwise: true)
    path.lineWidth = 64
    path.lineCapStyle = .round
    return path
}

// Medidor: fondo tenue y tramo encendido.
color(0xFFFFFF, 0.14).setStroke()
arc(from: 225, to: -45).stroke()

let context = NSGraphicsContext.current!.cgContext
context.saveGState()
context.addPath(arc(from: 225, to: 35).cgPath.copy(strokingWithWidth: 64, lineCap: .round, lineJoin: .round, miterLimit: 10))
context.clip()
NSGradient(starting: color(0x2EE6A6), ending: color(0x3FC8FF))!.draw(in: plate, angle: 0)
context.restoreGState()

// Rayo central.
let bolt = NSBezierPath()
bolt.move(to: NSPoint(x: 560, y: 680))
for point in [(390, 465), (495, 465), (462, 300), (636, 530), (527, 530)] {
    bolt.line(to: NSPoint(x: point.0, y: point.1))
}
bolt.close()
bolt.lineJoinStyle = .round
bolt.lineWidth = 22
color(0xFFFFFF).set()
bolt.fill()
bolt.stroke()

try! rep.representation(using: .png, properties: [:])!
    .write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
