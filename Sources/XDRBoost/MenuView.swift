import SwiftUI

struct MenuView: View {
    let controller: BoostController

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HeaderRow(controller: controller)
            PresetPicker(controller: controller)
            Divider()
            VStack(spacing: 10) {
                SettingRow(title: "Only when plugged in", systemImage: "powerplug.portrait",
                           isOn: Binding(get: { controller.onlyWhenPluggedIn },
                                         set: { controller.setOnlyWhenPluggedIn($0) }))
                SettingRow(title: "Launch at login", systemImage: "arrow.right.circle",
                           isOn: Binding(get: { controller.launchAtLogin },
                                         set: { controller.setLaunchAtLogin($0) }))
            }
            Button {
                NSApp.terminate(nil)
            } label: {
                Text("Quit XDR Boost")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
            .keyboardShortcut("q")
        }
        .padding(16)
        .frame(width: 280)
        .onAppear { controller.refreshLaunchAtLogin() }
    }
}

private struct HeaderRow: View {
    let controller: BoostController

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: controller.isActive ? "sun.max.fill" : "sun.max")
                .font(.title2)
                .foregroundStyle(controller.isActive ? AnyShapeStyle(.yellow) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 40, height: 40)
                .glassEffect(controller.isActive ? .regular.tint(.yellow.opacity(0.25)) : .regular,
                             in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("XDR Boost")
                    .font(.headline)
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }

            Spacer(minLength: 0)

            Toggle("XDR Boost", isOn: Binding(get: { controller.isEnabled },
                                              set: { controller.setEnabled($0) }))
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .animation(.smooth, value: controller.isActive)
        .animation(.smooth, value: statusText)
    }

    private var statusText: String {
        guard controller.isEnabled else { return "Off" }
        if controller.isPausedOnBattery { return "Paused on battery" }
        guard let applied = controller.appliedBoost else { return "Starting…" }
        let target = controller.preset.rawValue
        if applied < target - 0.05 {
            return String(format: "Boosting %.1f× · limited by brightness", applied)
        }
        return "Boosting \(controller.preset.label)"
    }
}

private struct PresetPicker: View {
    let controller: BoostController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Boost")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(BoostPreset.allCases) { preset in
                        PresetButton(preset: preset,
                                     isSelected: preset == controller.preset) {
                            controller.setPreset(preset)
                        }
                    }
                }
            }
            .disabled(!controller.isEnabled)
            .opacity(controller.isEnabled ? 1 : 0.5)
        }
        .animation(.smooth, value: controller.preset)
    }
}

private struct PresetButton: View {
    let preset: BoostPreset
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(preset.label)
                .font(.body.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .glassEffect(isSelected ? .regular.tint(.accentColor).interactive() : .regular.interactive(),
                     in: .capsule)
        .accessibilityLabel("\(preset.label) boost")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct SettingRow: View {
    let title: String
    let systemImage: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
    }
}
