import SwiftUI

/// Customize interface: OLED dark / light mode + theme selection.
struct CustomizeView: View {
    @ObservedObject private var engine = ThemeEngine.shared
    @ObservedObject var controller: MathGameController
    @Binding var textScale: Double
    @Environment(\.dismiss) private var dismiss

    private var darkThemes: [ThemeDefinition] {
        engine.catalog.filter { $0.appearance == .dark }
    }
    private var lightThemes: [ThemeDefinition] {
        engine.catalog.filter { $0.appearance == .light }
    }
    private var oledTheme: ThemeDefinition? {
        engine.catalog.first(where: { $0.id == "vantablack" }) ?? darkThemes.first
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                MatrixLogoView(size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mathesis")
                        .font(.display(20, weight: .bold))
                        .foregroundStyle(Theme.text)
                    Text("Customize your learning space")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.dim)
                }
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
            }

            Divider().overlay(Theme.stroke)

            // Mode quick picks
            Text("MODE")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(Theme.faint)
                .tracking(1)

            HStack(spacing: 10) {
                modeButton(title: "OLED Dark", subtitle: "Pure black", theme: oledTheme, systemImage: "moon.fill")
                modeButton(title: "Dark", subtitle: "Soft dark", theme: darkThemes.first(where: { $0.id != "vantablack" }) ?? darkThemes.first, systemImage: "moon.stars.fill")
                modeButton(title: "Light", subtitle: "Daylight", theme: lightThemes.first, systemImage: "sun.max.fill")
            }

            Divider().overlay(Theme.stroke)

            // Full theme picker (OmniKit)
            VStack(alignment: .leading, spacing: 8) {
                Text("THEME")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                    .tracking(1)
                ThemePickerRow()
                Text("Themes are shared across the Omni suite. A switch restyles every running Omni app.")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.faint)
            }

            Divider().overlay(Theme.stroke)

            // Text size
            VStack(alignment: .leading, spacing: 8) {
                Text("TEXT SIZE")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                    .tracking(1)
                HStack {
                    Text("A").font(.system(size: 12)).foregroundStyle(Theme.dim)
                    Slider(value: $textScale, in: 0.9...1.4, step: 0.05)
                        .tint(Theme.accent)
                    Text("A").font(.system(size: 20)).foregroundStyle(Theme.dim)
                    Text("\(Int(textScale * 100))%")
                        .font(.monoSmall(11))
                        .foregroundStyle(Theme.faint)
                        .frame(width: 44, alignment: .trailing)
                }
            }

            Divider().overlay(Theme.stroke)

            VStack(alignment: .leading, spacing: 8) {
                Text("YOUNG LEARNER SUPPORTS")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                    .tracking(1)
                Toggle("Baby mode (big, high-contrast, gentle)", isOn: Binding(
                    get: { controller.babyMode },
                    set: { controller.setBabyMode($0) }
                )).tint(Theme.accent)
                Toggle("Show visual supports (objects / shapes)", isOn: Binding(
                    get: { controller.visualSupportsEnabled },
                    set: { controller.setVisualSupports($0) }
                )).tint(Theme.accent)
                Toggle("Gentle sound feedback", isOn: Binding(
                    get: { controller.soundEnabled },
                    set: { controller.setSoundEnabled($0) }
                )).tint(Theme.accent)
                Toggle("Haptic feedback (correct/try again)", isOn: Binding(
                    get: { controller.hapticsEnabled },
                    set: { controller.setHapticsEnabled($0) }
                )).tint(Theme.accent)
                Toggle("Color-blind friendly visuals", isOn: Binding(
                    get: { controller.colorBlindMode },
                    set: { controller.setColorBlindMode($0) }
                )).tint(Theme.accent)
                Toggle("Reduced motion", isOn: Binding(
                    get: { controller.reducedMotion },
                    set: { controller.setReducedMotion($0) }
                )).tint(Theme.accent)
                Toggle("Show daily streaks", isOn: Binding(
                    get: { controller.streaksEnabled },
                    set: { controller.setStreaksEnabled($0) }
                )).tint(Theme.accent)
                Toggle("iCloud sync (opt-in, off by default)", isOn: Binding(
                    get: { controller.iCloudSyncEnabled },
                    set: { controller.setICloudSyncEnabled($0) }
                )).tint(Theme.accent)
                Toggle("Anonymous research telemetry (opt-in)", isOn: Binding(
                    get: { controller.telemetryOptIn },
                    set: { controller.setTelemetryOptIn($0) }
                )).tint(Theme.accent)
                Text("Privacy: progress stays on this device. iCloud sync is opt-in and not enabled in this local build. Telemetry is opt-in only, stores anonymized session metrics locally (no name/email/answers) for research; export/share is manual.")
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.faint)
            }

            Divider().overlay(Theme.stroke)

            VStack(alignment: .leading, spacing: 8) {
                Text("MATH SHORTCUTS")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.faint)
                    .tracking(1)
                shortcutRow("1-4", "Pick answer choice")
                shortcutRow("Enter", "Submit typed answer")
                shortcutRow("⌘N", "New/next problem")
                shortcutRow("⌘P", "Progress")
                shortcutRow("⌘,", "Customize")
                shortcutRow("⌃1 / ⌃2 / ⌃3", "Easy / Normal / Hard")
            }

            Spacer()
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 420)
        .background(Theme.bg)
        .foregroundStyle(Theme.text)
    }

    private func shortcutRow(_ keys: String, _ action: String) -> some View {
        HStack {
            Text(keys)
                .font(.monoSmall(11))
                .foregroundStyle(Theme.text)
                .frame(width: 110, alignment: .leading)
            Text(action)
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
        }
    }

    @ViewBuilder
    private func modeButton(title: String, subtitle: String, theme: ThemeDefinition?, systemImage: String) -> some View {
        let isActive = (theme?.id == engine.current.id)
        Button {
            if let theme { engine.select(theme.id) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: systemImage)
                        .font(.system(size: 14, weight: .semibold))
                    Spacer()
                    if isActive {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12))
                    }
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 10))
                    .foregroundStyle(isActive ? Theme.bg.opacity(0.8) : Theme.dim)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isActive ? Theme.accent : Theme.card)
            .foregroundStyle(isActive ? Theme.bg : Theme.text)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(isActive ? Theme.accent : Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(theme == nil)
    }
}
