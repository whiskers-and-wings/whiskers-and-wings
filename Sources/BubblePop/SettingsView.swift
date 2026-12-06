import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

struct SettingsView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    appState.screen = .home
                } label: {
                    Label("Home", systemImage: "chevron.left")
                        .font(.headline)
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Settings")
                    .font(.headline)
                Spacer()
                Text("v0.1")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            ScrollView {
                VStack(spacing: 16) {
                    sectionCard(title: "Audio & Feedback") {
                        Toggle("Sound Effects", isOn: $appState.preferences.soundEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onChange(of: appState.preferences.soundEnabled) { _, _ in
                                appState.savePreferences()
                            }
                        #if os(iOS)
                        Divider()
                        Toggle("Haptics", isOn: $appState.preferences.hapticsEnabled)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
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
                        }
                    }

                    sectionCard(title: "Stage Access") {
                        Toggle("Unlock All Stages", isOn: $appState.preferences.unlockAllStages)
                            .toggleStyle(.switch)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .onChange(of: appState.preferences.unlockAllStages) { _, _ in
                                appState.savePreferences()
                            }
                        Text("Jump freely to any of the 30 Puzzle stages across all three worlds.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    sectionCard(title: "Controls") {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Touch / Mouse: Drag to aim with 1-bounce preview, release to shoot. Drag below the cannon to cancel.")
                            Text("Keyboard (Mac): Left / Right aim, Up or Return fire, Space or Tab swap, P pause, R restart.")
                        }
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(20)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func sectionCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            VStack(spacing: 10) {
                content()
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .background(
                (colorScheme == .dark ? Color.white.opacity(0.09) : Color.white.opacity(0.86)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
    }
}
