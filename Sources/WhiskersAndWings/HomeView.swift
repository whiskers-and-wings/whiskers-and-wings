import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct HomeView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    var body: some View {
        let todayKey = DailyChallenge.todayDateKey()
        let todayBest = appState.progress.dailyBestScores[todayKey]
        let activeStreak = appState.progress.activeDailyStreak(asOf: todayKey)
        let factsCount = appState.progress.discoveredFactIds(unlockAll: appState.preferences.unlockAllStages).count

        return ScrollView {
            VStack(spacing: 20) {
                VStack(spacing: 10) {
                    heroCompanions
                    Text("Whiskers & Wings")
                        .font(.system(.largeTitle, design: .serif, weight: .bold))
                        .multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("Red Pandas · Cats · Songbirds")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 14)

                VStack(spacing: 12) {
                    // Primary Puzzle Play CTA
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
                                        .opacity(0.92)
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
                                colors: [
                                    Color(red: 0.78, green: 0.34, blue: 0.16),
                                    Color(red: 0.62, green: 0.25, blue: 0.18),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Play Stage \(appState.progress.highestUnlockedStage)")

                    // Daily Seeded Challenge (#10)
                    Button {
                        appState.startDailyChallenge(dateKey: todayKey)
                    } label: {
                        HStack {
                            Image(systemName: todayBest != nil ? "checkmark.seal.fill" : "calendar")
                                .font(.title3)
                                .foregroundStyle(Color(red: 0.86, green: 0.52, blue: 0.12))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Daily Challenge")
                                    .font(.headline)
                                if let best = todayBest {
                                    Text("Cleared · Best \(best) · Streak \(activeStreak)d")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                } else {
                                    Text("\(todayKey) · Streak \(activeStreak)d")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity)
                        .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(cardBorder)
                    }
                    .buttonStyle(.plain)

                    // Field Guide (30 Verified Animal Facts)
                    Button {
                        appState.screen = .fieldGuide
                    } label: {
                        HStack {
                            Image(systemName: "book.closed.fill")
                                .font(.title3)
                                .foregroundStyle(Color(red: 0.22, green: 0.54, blue: 0.36))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Field Guide")
                                    .font(.headline)
                                Text("\(factsCount) / \(AnimalFactCatalog.facts.count) Animal Facts Discovered")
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
                        .overlay(cardBorder)
                    }
                    .buttonStyle(.plain)

                    // Worlds & Stages button
                    Button {
                        appState.screen = .worldSelect
                    } label: {
                        HStack {
                            Image(systemName: "map.fill")
                                .font(.title3)
                                .foregroundStyle(Color(red: 0.20, green: 0.54, blue: 0.78))
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Worlds & Stages")
                                    .font(.headline)
                                Text("3 Sanctuaries · \(appState.progress.totalStars) / 90 Stars")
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
                        .overlay(cardBorder)
                    }
                    .buttonStyle(.plain)

                    // Endless Arcade button
                    Button {
                        appState.startEndless()
                    } label: {
                        HStack {
                            Image(systemName: "infinity")
                                .font(.title3.weight(.bold))
                                .foregroundStyle(Color(red: 0.84, green: 0.42, blue: 0.16))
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
                        .overlay(cardBorder)
                    }
                    .buttonStyle(.plain)

                    // Settings & Accessibility button
                    Button {
                        appState.screen = .settings
                    } label: {
                        HStack {
                            Image(systemName: "slider.horizontal.3")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                                .frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Settings & Accessibility")
                                    .font(.headline)
                                Text("Sound, Ambient Pad, Symbols, Controls")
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
                        .overlay(cardBorder)
                    }
                    .buttonStyle(.plain)
                }
                .frame(maxWidth: 460)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    private var heroCompanions: some View {
        HStack(spacing: 14) {
            companionMedallion(world: .redPandaGrove, size: 64)
            companionMedallion(world: .sunlitCatLoft, size: 74)
                .offset(y: -6)
            companionMedallion(world: .songbirdCanopy, size: 64)
        }
        .accessibilityHidden(true)
    }

    private func companionMedallion(world: WorldTheme, size: CGFloat) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        return ZStack {
            Circle()
                .fill(colorScheme == .dark ? Color.white.opacity(0.10) : Color(red: 0.99, green: 0.97, blue: 0.92))
                .frame(width: size + 8, height: size + 8)
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.35 : 0.12), radius: 6, y: 3)
            CompanionPortraitView(world: world, mood: .idle, size: size)
            Circle()
                .stroke(accent.opacity(0.55), lineWidth: 2)
                .frame(width: size + 6, height: size + 6)
        }
    }

    private var cardSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(0.90)
    }

    private var cardBorder: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .stroke(
                colorSchemeContrast == .increased
                    ? (colorScheme == .dark ? Color.white.opacity(0.55) : Color.black.opacity(0.45))
                    : (colorScheme == .dark ? Color.white.opacity(0.12) : Color(red: 0.50, green: 0.44, blue: 0.34).opacity(0.18)),
                lineWidth: colorSchemeContrast == .increased ? 1.5 : 1.0
            )
    }
}
