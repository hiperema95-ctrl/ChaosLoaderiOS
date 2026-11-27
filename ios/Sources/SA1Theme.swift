import AudioToolbox
import SwiftUI
import UIKit

enum SA1Palette {
    static let abyss = Color(red: 0.024, green: 0.078, blue: 0.180)
    static let deepCobalt = Color(red: 0.043, green: 0.133, blue: 0.322)
    static let panelTop = Color(red: 0.063, green: 0.180, blue: 0.400)
    static let panelBottom = Color(red: 0.035, green: 0.106, blue: 0.251)
    static let borderSky = Color(red: 0.439, green: 0.706, blue: 1.0).opacity(0.35)
    static let gold = Color(red: 0.980, green: 0.800, blue: 0.082)
    static let goldDark = Color(red: 0.792, green: 0.541, blue: 0.016)
    static let crimson = Color(red: 0.882, green: 0.114, blue: 0.282)
    static let emerald = Color(red: 0.204, green: 0.827, blue: 0.600)
    static let mutedSky = Color(red: 0.729, green: 0.875, blue: 1.0).opacity(0.78)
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

struct SA1GoldButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .rounded).weight(.heavy).italic())
            .foregroundColor(SA1Palette.abyss)
            .padding(.horizontal, 18)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.99, green: 0.88, blue: 0.28), SA1Palette.gold, SA1Palette.goldDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: 10))
            .overlay(
                SA1BevelShape(slant: 10)
                    .stroke(Color.white.opacity(0.55), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SA1CobaltButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .rounded).weight(.bold).italic())
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.114, green: 0.392, blue: 0.847), Color(red: 0.055, green: 0.239, blue: 0.580)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: 10))
            .overlay(
                SA1BevelShape(slant: 10)
                    .stroke(Color.white.opacity(0.32), lineWidth: 1)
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
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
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
