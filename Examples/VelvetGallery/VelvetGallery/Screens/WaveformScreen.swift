import SwiftUI
import VelvetUI

/// Repeatable stand-in loudness, so every launch draws the same clip.
enum WaveformData {
    /// Speech: syllables in phrases, with pauses between them.
    static func speech(_ count: Int) -> [Double] {
        (0..<count).map { index -> Double in
            let t = Double(index)
            let phrase: Double = max(0, sin(t / 9))
            let syllable: Double = abs(sin(t * 0.9) * cos(t * 0.37))
            return phrase * (0.35 + 0.65 * syllable)
        }
    }

    /// Music: a steadier body with beats.
    static func music(_ count: Int) -> [Double] {
        (0..<count).map { index -> Double in
            let t = Double(index)
            let body: Double = 0.45 + 0.3 * abs(sin(t / 14))
            let beat: Double = index % 8 == 0 ? 0.25 : 0.1 * abs(cos(t))
            return body + beat
        }
    }

    static func clock(_ seconds: Double) -> String {
        Duration.seconds(seconds.rounded()).formatted(.time(pattern: .minuteSecond))
    }
}

struct WaveformScreen: View {
    private let voice = WaveformData.speech(140)
    private let episode = WaveformData.music(220)
    @State private var message = 0.0
    @State private var isPlaying = false
    @State private var episodeProgress = 0.62
    @State private var lastSeek: Double?
    @State private var isEnabled = false

    var body: some View {
        GalleryScreen(title: "Waveform", caption: "Scrub through a clip by its loudness") {
            LabeledExample("Voice message — 0:42") {
                DSCard {
                    HStack(spacing: DSSpacing.sm) {
                        DSIconButton(icon: isPlaying ? "pause.fill" : "play.fill",
                                     accessibilityLabel: isPlaying ? "Pause" : "Play") {
                            if message >= 1 { message = 0 }
                            isPlaying.toggle()
                        }
                        DSWaveform(voice, progress: $message, duration: 42,
                                   accessibilityLabel: "Voice message") { position in
                            lastSeek = position * 42
                        }
                        Text(WaveformData.clock(message * 42))
                            .ds(.numeric, color: DSColors.textSecondary)
                    }
                }
                if let lastSeek {
                    Text("onSeek: \(WaveformData.clock(lastSeek))")
                        .ds(.footnote, color: DSColors.textTertiary)
                }
            }

            LabeledExample("Podcast — a custom accent, 52 minutes") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.sm) {
                        Text("Episode 12 · Slow mornings").ds(.title3)
                        DSWaveform(episode, progress: $episodeProgress, duration: 3_120,
                                   accent: DSColors.secondary, accessibilityLabel: "Episode")
                        HStack {
                            Text(WaveformData.clock(episodeProgress * 3_120))
                                .ds(.caption1, color: DSColors.textSecondary)
                            Spacer()
                            Text("-" + WaveformData.clock((1 - episodeProgress) * 3_120))
                                .ds(.caption1, color: DSColors.textSecondary)
                        }
                    }
                }
            }

            LabeledExample("States") {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.lg) {
                        DSWaveform([], progress: $message, accessibilityLabel: "Waveform, states demo")
                            .disabled(!isEnabled)
                        DSToggle("Enable the waveform above (no samples: a row of dots)", isOn: $isEnabled,
                                 onColor: DSColors.textSecondary)
                    }
                }
            }

            Text("Tap anywhere to jump, or drag to scrub: a playhead appears and the bars under your finger swell. Playback doesn't fight the finger, and onSeek runs once when you let go. On a device the playhead ticks when you catch it and the ends give a firm detent. With VoiceOver on, swipe up or down to skip a few seconds.")
                .ds(.caption1, color: DSColors.textTertiary)
        }
        .task(id: isPlaying) {
            guard isPlaying else { return }
            while isPlaying, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                message = min(1, message + 0.1 / 42)
                if message >= 1 { isPlaying = false }
            }
        }
    }
}

/// Recording stage: a 0:42 voice message at the start, one adjustable element
/// "Voice message" whose value ("0:21 of 0:42") the UI test reads back; the
/// read-out beside it is the same time. Autoplay plays it, then scrubs back.
struct WaveformStage: View {
    let autoplay: Bool
    private let voice = WaveformData.speech(140)
    @State private var progress = 0.0

    var body: some View {
        DSCard {
            HStack(spacing: DSSpacing.sm) {
                Image(systemName: "waveform")
                    .foregroundStyle(DSColors.textSecondary)
                    .accessibilityHidden(true)
                DSWaveform(voice, progress: $progress, duration: 42, accessibilityLabel: "Voice message")
                Text(WaveformData.clock(progress * 42))
                    .ds(.numeric, color: DSColors.textSecondary)
            }
        }
        .environment(\.locale, Locale(identifier: "en_US"))
        .task(id: autoplay) {
            guard autoplay else { return }
            await stageLoop {
                progress = 0
                await stagePause(0.8)
                while progress < 0.6, !Task.isCancelled {
                    try? await Task.sleep(for: .milliseconds(50))
                    progress = min(1, progress + 0.05 / 6)
                }
                await stagePause(0.8)
                if Task.isCancelled { return }
                withAnimation(DSAnimation.springSmooth) { progress = 0.25 }
                await stagePause(1.2)
                if Task.isCancelled { return }
                withAnimation(DSAnimation.springSmooth) { progress = 1 }
                await stagePause(1.2)
            }
        }
    }
}
