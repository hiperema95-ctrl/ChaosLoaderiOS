import AudioToolbox
import AVFoundation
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
    var onOpenLanguage: (() -> Void)? = nil
    @ObservedObject private var bgm = SA1BackgroundMusic.shared

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [SA1Palette.chromeLight, SA1Palette.chromeMid, SA1Palette.chromeDark],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 12)

            HStack(spacing: 8) {
                Text(title)
                    .font(.system(.headline, design: .rounded).weight(.black))
                    .tracking(2.2)
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.75), radius: 2, y: 1)
                Spacer()
                if let onOpenLanguage = onOpenLanguage {
                    Button {
                        SA1Feedback.move()
                        onOpenLanguage()
                    } label: {
                        Image(systemName: "globe")
                            .font(.callout.weight(.bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 30)
                            .background(Color.black.opacity(0.35))
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    bgm.toggleMute()
                } label: {
                    Image(systemName: bgm.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.callout.weight(.bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 30)
                        .background(Color.black.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                }
                .buttonStyle(.plain)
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
            .font(.system(.body, design: .rounded).weight(.heavy))
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .foregroundColor(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 13)
            .frame(minHeight: 48)
            .background(
                LinearGradient(
                    colors: [SA1Palette.crimsonLight, SA1Palette.crimson, SA1Palette.crimsonDark],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: 8))
            .overlay(
                SA1BevelShape(slant: 8)
                    .stroke(Color.white.opacity(0.45), lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct SA1CobaltButtonStyle: ButtonStyle {
    var compact: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(compact ? .callout : .body, design: .rounded).weight(.bold))
            .lineLimit(1)
            .minimumScaleFactor(0.82)
            .foregroundColor(.white)
            .padding(.horizontal, compact ? 14 : 20)
            .padding(.vertical, compact ? 9 : 13)
            .frame(minHeight: compact ? 38 : 48)
            .background(
                LinearGradient(
                    colors: [Color(red: 0.075, green: 0.329, blue: 0.788), Color(red: 0.020, green: 0.122, blue: 0.361)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(SA1BevelShape(slant: compact ? 7 : 8))
            .overlay(
                SA1BevelShape(slant: compact ? 7 : 8)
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

@MainActor
final class SA1BackgroundMusic: ObservableObject {
    static let shared = SA1BackgroundMusic()
    private static let mutedPrefKey = "chaosloaderios_bgm_muted"

    @Published var isMuted: Bool {
        didSet {
            UserDefaults.standard.set(isMuted, forKey: Self.mutedPrefKey)
            if isMuted {
                player?.pause()
            } else {
                ensureStarted()
            }
        }
    }

    private var player: AVAudioPlayer?

    private init() {
        self.isMuted = UserDefaults.standard.bool(forKey: Self.mutedPrefKey)
    }

    func start() {
        guard !isMuted else { return }
        ensureStarted()
    }

    func toggleMute() {
        isMuted.toggle()
    }

    func handleScenePhase(_ phase: ScenePhase) {
        switch phase {
        case .active:
            if !isMuted {
                ensureStarted()
            }
        case .background, .inactive:
            if player?.isPlaying == true {
                player?.pause()
                AppDiagnosticLogger.shared.log(
                    "AUDIO",
                    "SA1BackgroundMusic paused for phase=\(phase == .background ? "background" : "inactive") keepAliveActive=\(BackgroundDownloadKeepAlive.shared.isActive)"
                )
            }
        @unknown default:
            break
        }
    }

    private func ensureStarted() {
        if let existing = player {
            if !existing.isPlaying {
                let played = existing.play()
                AppDiagnosticLogger.shared.log("AUDIO", "SA1BackgroundMusic resumed played=\(played)")
            }
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            let category: AVAudioSession.Category = BackgroundDownloadKeepAlive.shared.isActive ? .playback : .ambient
            try session.setCategory(category, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            AppDiagnosticLogger.shared.log("AUDIO", "SA1BackgroundMusic setCategory=\(category.rawValue) ok")
        } catch {
            AppDiagnosticLogger.shared.log("AUDIO", "SA1BackgroundMusic setCategory failed: \(error.localizedDescription)")
        }

        guard let url = Bundle.main.url(forResource: "bgm_menu", withExtension: "mp3") else {
            return
        }

        do {
            let audioPlayer = try AVAudioPlayer(contentsOf: url)
            audioPlayer.numberOfLoops = -1
            audioPlayer.volume = 0.38
            audioPlayer.prepareToPlay()
            audioPlayer.play()
            self.player = audioPlayer
        } catch {
            self.player = nil
            AppDiagnosticLogger.shared.log("AUDIO", "SA1BackgroundMusic player init failed: \(error.localizedDescription)")
        }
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

    /// Silent haptic-only confirmation on save (save chime removed per user request).
    static func save() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
    }

    static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.error)
    }
}
