import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var showResetAlert: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    appState.screen = .home
                } label: {
                    Label("Home", systemImage: "chevron.left")
                        .font(.headline)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(SanctuaryInteractiveButtonStyle())
                .keyboardShortcut(showResetAlert ? nil : .cancelAction)
                .accessibilityIdentifier("settings.homeButton")
                Spacer()
                Text("Settings & Accessibility")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(appVersionLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Version \(appVersionNumber)")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            ScrollView {
                VStack(spacing: 16) {
                    sectionCard(title: "Audio & Feedback") {
                        Toggle("Sound Effects", isOn: $appState.preferences.soundEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.soundToggle")
                            .onChange(of: appState.preferences.soundEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        Divider()
                        Toggle("Ambient Sanctuary Pad", isOn: $appState.preferences.ambientEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.ambientToggle")
                            .onChange(of: appState.preferences.ambientEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        #if os(iOS)
                        Divider()
                        Toggle("Haptics", isOn: $appState.preferences.hapticsEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.hapticsToggle")
                            .onChange(of: appState.preferences.hapticsEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        #endif
                    }

                    sectionCard(title: "Colorblind Symbols") {
                        VStack(alignment: .leading, spacing: 12) {
                            Picker("Colorblind Symbols", selection: $appState.preferences.colorblindMode) {
                                ForEach(ColorblindSymbolMode.allCases, id: \.self) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("settings.colorblindPicker")
                            .onChange(of: appState.preferences.colorblindMode) { _, _ in
                                appState.savePreferences()
                            }

                            HStack(spacing: 10) {
                                ForEach(BubbleColor.allCases, id: \.self) { color in
                                    BubbleBadgeView(
                                        kind: .color(color),
                                        symbolMode: appState.preferences.colorblindMode,
                                        diameter: 36
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 4)
                            .accessibilityHidden(true)

                            if differentiateWithoutColor {
                                Text("System Differentiate Without Color is active — High Contrast symbols are automatically enabled.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    sectionCard(title: "Apple Accessibility Status") {
                        VStack(alignment: .leading, spacing: 8) {
                            accessibilityRow(title: "Reduce Motion", active: reduceMotion, detail: "Calms screen shake, tremors & drifting petals")
                            Divider()
                            accessibilityRow(title: "Differentiate Without Color", active: differentiateWithoutColor, detail: "Auto-boosts bubble shape symbols")
                            Divider()
                            accessibilityRow(title: "Increase Contrast", active: colorSchemeContrast == .increased, detail: "Strengthens borders, outlines & aim dots")
                            Divider()
                            Text("VoiceOver: Swipe up or down on the playfield to adjust aim, double-tap to fire, and hear live pop & field-note callouts.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    sectionCard(title: "Sanctuary & Stage Access") {
                        Toggle("Companion Traits", isOn: $appState.preferences.companionPerksEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.traitsToggle")
                            .onChange(of: appState.preferences.companionPerksEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        Text("Enable your active companion's gentle bonus trait (turn off for pure Classic rules).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        Toggle("Adaptive Assists", isOn: $appState.preferences.adaptiveAssistsEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.assistsToggle")
                            .onChange(of: appState.preferences.adaptiveAssistsEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        Text("Offers an optional Companion Care Package (+3 to +5 shots & a free booster) after repeated losses on a tough stage.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        Toggle("Unlock All Stages", isOn: $appState.preferences.unlockAllStages)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("settings.unlockAllToggle")
                            .onChange(of: appState.preferences.unlockAllStages) { _, _ in
                                appState.savePreferences()
                            }
                        Text("Jump freely to any of the 30 curated stages, Infinite Chapters (Stage 31+), 18 sanctuary companions, and 84 naturalist facts.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Curated Pack Milestone")
                                .font(.subheadline.weight(.medium))
                            Picker("Curated Pack Milestone", selection: $appState.preferences.packMilestoneChoice) {
                                Text("Ask Once").tag(PackMilestoneChoice.unasked)
                                Text("Always").tag(PackMilestoneChoice.alwaysAskOnPackEnd)
                                Text("Off").tag(PackMilestoneChoice.neverAsk)
                            }
                            .labelsHidden()
                            .pickerStyle(.segmented)
                            .accessibilityIdentifier("settings.milestonePicker")
                            .onChange(of: appState.preferences.packMilestoneChoice) { _, _ in
                                appState.savePreferences()
                            }
                            Text("Zero background telemetry. Controls whether clearing Stage 30 offers a manual draft note containing only pack=curated-v1.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if appState.preferences.unlockAllStages {
                            Label("Sandbox Mode Active — all stages & companions are temporarily unlocked.", systemImage: "lock.open.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(
                                    BubblePalette.highlightTextColor(
                                        dark: colorScheme == .dark,
                                        increaseContrast: colorSchemeContrast == .increased
                                    )
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    sectionCard(title: "Controls") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Touch / Mouse: Drag to aim with 2-bounce preview, release to shoot. Tap the launcher ring to swap, or drag below the cannon to cancel.")
                            Text("Keyboard (Mac): Left / Right aim (hold Shift for 1° fine aim), Up or Return fire, Space swap, Tab move focus, 1–4 Booster Dock, B Column Beam, S Super Beam, F smart Beam toggle, C or Esc cancel booster, P pause, R restart.")
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    sectionCard(title: "Progress Data") {
                        Button(role: .destructive) {
                            showResetAlert = true
                        } label: {
                            Label("Reset Sanctuary Progress", systemImage: "trash")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(Color.red.opacity(colorScheme == .dark ? 0.22 : 0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundStyle(Color.red)
                        }
                        .buttonStyle(SanctuaryInteractiveButtonStyle())
                        .accessibilityIdentifier("settings.resetButton")
                        Text("Clears stage stars, visitor unlocks, streaks, and saved runs while keeping your audio and accessibility settings.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
        .alert("Reset All Progress?", isPresented: $showResetAlert) {
            Button("Reset Progress", role: .destructive) {
                appState.resetAllProgress()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This resets your unlocked stages, star records, Daily streaks, and Sanctuary visitors back to Stage 1. Your audio and accessibility preferences will stay unchanged.")
        }
    }

    private var appVersionNumber: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        let trimmed = version?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "0.4.1" : trimmed
    }

    private var appVersionLabel: String {
        "v\(appVersionNumber)"
    }

    private func accessibilityRow(title: String, active: Bool, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(active ? "On" : "System Off")
                .font(.caption.weight(.semibold))
                .foregroundStyle(
                    active
                        ? BubblePalette.statusPositiveTextColor(
                            dark: colorScheme == .dark,
                            increaseContrast: colorSchemeContrast == .increased
                        )
                        : .secondary
                )
        }
        .accessibilityElement(children: .combine)
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 10) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                (colorScheme == .dark ? Color.white.opacity(0.09) : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(0.90)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
    }
}
