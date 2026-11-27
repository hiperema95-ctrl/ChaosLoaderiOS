import AudioToolbox
import SwiftUI
import UIKit

/// Sonic the Hedgehog (2006) — Authentic Brushed Chrome, Crimson Scanline & Royal Cobalt Chevron Palette
enum SA1Palette {
    static let abyss = Color(red: 0.008, green: 0.047, blue: 0.165)
    static let deepCobalt = Color(red: 0.000, green: 0.176, blue: 0.541)
    static let royalBlue = Color(red: 0.000, green: 0.369, blue: 0.878)
    static let panelTop = Color(red: 0.024, green: 0.102, blue: 0.290)
    static let panelBottom = Color(red: 0.012, green: 0.059, blue: 0.180)
    static let borderSky = Color(red: 0.690, green: 0.800, blue: 0.961).opacity(0.32)
    static let chromeLight = Color(red: 0.922, green: 0.937, blue: 0.953)
    static let chromeMid = Color(red: 0.725, green: 0.761, blue: 0.796)
    static let chromeDark = Color(red: 0.549, green: 0.588, blue: 0.631)
    static let crimsonLight = Color(red: 0.831, green: 0.110, blue: 0.051)
    static let crimson = Color(red: 0.616, green: 0.035, blue: 0.035)
    static let crimsonDark = Color(red: 0.349, green: 0.016, blue: 0.016)
    static let cyanGlow = Color(red: 0.220, green: 0.741, blue: 0.973)
    static let gold = Color(red: 0.220, green: 0.741, blue: 0.973)
    static let emerald = Color(red: 0.204, green: 0.827, blue: 0.600)
    static let mutedSky = Color(red: 0.780, green: 0.890, blue: 1.0).opacity(0.82)
}

struct SA1BevelShape: Shape {
    var slant: CGFloat = 10

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let s = min(slant, rect.width * 0.2)
        path.move(to: CGPoint(x: s, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width - s, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

struct Sonic06ChevronBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [SA1Palette.abyss, SA1Palette.deepCobalt, SA1Palette.royalBlue],
                startPoint: .top,
                endPoint: .bottom
            )
            GeometryReader { geo in
                Path { path in
                    let step: CGFloat = 110
                    let h = geo.size.height
                    for i in -2..<Int(geo.size.width / step) + 4 {
                        let x = CGFloat(i) * step
                        path.move(to: CGPoint(x: x, y: 0))
                        path.addLine(to: CGPoint(x: x + 70, y: h * 0.5))
                        path.addLine(to: CGPoint(x: x, y: h))
                        path.addLine(to: CGPoint(x: x + 38, y: h))
                        path.addLine(to: CGPoint(x: x + 108, y: h * 0.5))
                        path.addLine(to: CGPoint(x: x + 38, y: 0))
                        path.closeSubpath()
                    }
                }
                .fill(Color.black.opacity(0.18))
            }
        }
        .ignoresSafeArea()
    }
}

struct Sonic06HeaderChrome: View {
    let title: String

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 12)

            HStack {
                Text(title)
                    .font(.system(.headline, design: .rounded).weight(.black))
                    .tracking(2.2)
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.75), radius: 2, y: 1)
                Spacer()
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 9)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimson, SA1Palette.crimsonLight, SA1Palette.crimsonDark],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .overlay(Rectangle().fill(Color.white.opacity(0.35)).frame(height: 1), alignment: .top)
            .overlay(Rectangle().fill(Color.black.opacity(0.75)).frame(height: 2), alignment: .bottom)
        }
    }
}

struct SA1GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .rounded).weight(.heavy))
            .tracking(0.8)
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimsonLight, SA1Palette.crimson, SA1Palette.crimsonDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: 10))
            .overlay(
                SA1BevelShape(slant: 10)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SA1CobaltButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .rounded).weight(.bold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.075, green: 0.329, blue: 0.788), Color(red: 0.020, green: 0.122, blue: 0.361)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: 10))
            .overlay(
                SA1BevelShape(slant: 10)
                    .stroke(SA1Palette.cyanGlow.opacity(0.55), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SA1PanelModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                LinearGradient(
                    colors: [SA1Palette.panelTop.opacity(0.94), SA1Palette.panelBottom.opacity(0.97)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(SA1Palette.borderSky, lineWidth: 1)
            )
    }
}

extension View {
    func sa1Panel() -> some View {
        modifier(SA1PanelModifier())
    }
}

enum SA1Feedback {
    static func move() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
        AudioServicesPlaySystemSound(1104)
    }

    static func confirm() {
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
        AudioServicesPlaySystemSound(1057)
    }

    static func save() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
        AudioServicesPlaySystemSound(1025)
    }

    static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.error)
    }
}
