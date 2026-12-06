import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

struct HomeView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 12) {
                    heroCluster
                    Text("Bubble Pop")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .multilineTextAlignment(.center)
                    Text("Classic Bubble Shooter")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 16)

                // Primary Puzzle Play CTA
                VStack(spacing: 12) {
                    Button {
                        appState.startNextAvailablePuzzle()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Play Stage \(appState.progress.highestUnlockedStage)")
                                    .font(.title3.weight(.bold))
                                if let stage = StageCatalog.stage(id: appState.progress.highestUnlockedStage) {
                                    Text("\(stage.world.title) · \(stage.name)")
                                        .font(.subheadline)
                                        .opacity(0.9)
                                }
                            }
                            Spacer()
                            Image(systemName: "play.fill")
                                .font(.title2)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 16)
                        .frame(maxWidth: .infinity)
                        .background(
                            LinearGradient(
                                colors: [Color(red: 0.14, green: 0.56, blue: 0.96), Color(red: 0.44, green: 0.34, blue: 0.94)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play Stage \(appState.progress.highestUnlockedStage)")

                    // Worlds & Stages button
                    Button {
                        appState.screen = .worldSelect
                    } label: {
                        HStack {
                            Image(systemName: "map.fill")
                                .font(.title3)
                                .foregroundStyle(Color(red: 0.12, green: 0.56, blue: 0.88))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Worlds & Stages")
                                    .font(.headline)
                                Text("3 Worlds · \(appState.progress.totalStars) / 90 Stars")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    // Endless Arcade button
                    Button {
                        appState.startEndless()
                    } label: {
                        HStack {
                            Image(systemName: "infinity")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color(red: 0.92, green: 0.44, blue: 0.16))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Endless Arcade")
                                    .font(.headline)
                                Text(
                                    appState.progress.endlessHighScore > 0
                                        ? "Best Score: \(appState.progress.endlessHighScore)"
                                        : "Seeded survival · Beat your best"
                                )
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    // Settings button
                    Button {
                        appState.screen = .settings
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Settings")
                                    .font(.headline)
                                Text("Sound, Haptics, Colorblind Symbols")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: 460)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    private var heroCluster: some View {
        HStack(spacing: -8) {
            BubbleBadgeView(kind: .color(.red), symbolMode: appState.preferences.colorblindMode, diameter: 42)
            BubbleBadgeView(kind: .color(.yellow), symbolMode: appState.preferences.colorblindMode, diameter: 48)
                .offset(y: -8)
            BubbleBadgeView(kind: .rainbow, symbolMode: appState.preferences.colorblindMode, diameter: 56)
            BubbleBadgeView(kind: .color(.blue), symbolMode: appState.preferences.colorblindMode, diameter: 48)
                .offset(y: -8)
            BubbleBadgeView(kind: .color(.green), symbolMode: appState.preferences.colorblindMode, diameter: 42)
        }
        .accessibilityHidden(true)
    }

    private var cardSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color.white.opacity(0.84)
    }
}
