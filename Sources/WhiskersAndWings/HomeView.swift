import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-inspired Sanctuary Home screen featuring an illustrated habitat hero panorama,
/// daily naturalist whisper, prominent Continue Stage CTA, 2-up Daily/Endless cards,
/// and a clean bottom navigation dock for Sanctuary, Worlds, Field Guide & Settings.
struct HomeView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    var body: some View {
        let todayKey = DailyChallenge.todayDateKey()
        let todayBest = appState.progress.dailyBestScores[todayKey]
        let activeStreak = appState.progress.activeDailyStreak(asOf: todayKey)
        let dailyFact = AnimalFactCatalog.dailyFact(forDateKey: todayKey)
        let factsCount = appState.progress.discoveredFactIds(unlockAll: appState.preferences.unlockAllStages).count
        let visitorsCount = SanctuaryCatalog.animals.filter {
            appState.progress.isAnimalUnlocked($0.id, unlockAll: appState.preferences.unlockAllStages)
        }.count
        let nextStage = StageCatalog.stage(id: appState.progress.highestUnlockedStage)
        let companion = appState.activeCompanion
        let world = nextStage?.world ?? .redPandaGrove
        let accent = BubblePalette.worldAccent(for: world)

        return VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    // 1. Living Sanctuary Hero Panorama
                    sanctuaryHeroCard(
                        world: world,
                        companion: companion,
                        visitorsCount: visitorsCount,
                        dailyFact: dailyFact,
                        accent: accent
                    )

                    // 2. Primary Puzzle Play CTA
                    Button {
                        appState.startNextAvailablePuzzle()
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Play Stage \(appState.progress.highestUnlockedStage)")
                                    .font(.title3.weight(.bold))
                                if let stage = nextStage {
                                    Text("\(stage.world.title) · \(stage.name)")
                                        .font(.subheadline)
                                        .opacity(0.92)
                                    if stage.objective != .clearAll {
                                        Text(stage.objective.badgeTitle)
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .background(Color.white.opacity(0.20), in: Capsule())
                                            .padding(.top, 2)
                                    }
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
                                colors: increaseContrast
                                    ? [
                                        Color(red: 0.50, green: 0.15, blue: 0.04),
                                        Color(red: 0.38, green: 0.11, blue: 0.05),
                                    ]
                                    : [
                                        Color(red: 0.64, green: 0.23, blue: 0.09),
                                        Color(red: 0.50, green: 0.18, blue: 0.11),
                                    ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                        )
                        .foregroundStyle(.white)
                        .shadow(color: accent.opacity(0.26), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)

                    // 3. Compact 2-Up Action Row (stacks cleanly at accessibility Dynamic Type sizes)
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(spacing: 12) {
                            dailyCard(todayKey: todayKey, todayBest: todayBest, activeStreak: activeStreak)
                            endlessCard
                        }
                    } else {
                        HStack(spacing: 12) {
                            dailyCard(todayKey: todayKey, todayBest: todayBest, activeStreak: activeStreak)
                            endlessCard
                        }
                    }

                    // 4. Quick Sanctuary & Guide Progress Strip
                    VStack(spacing: 10) {
                        quickRowButton(
                            icon: "pawprint.fill",
                            tint: Color(red: 0.78, green: 0.34, blue: 0.16),
                            title: "My Sanctuary",
                            subtitle: "\(visitorsCount)/\(SanctuaryCatalog.animals.count) Visitors · Active: \(companion.name)"
                        ) {
                            appState.screen = .sanctuary
                        }

                        quickRowButton(
                            icon: "book.closed.fill",
                            tint: Color(red: 0.22, green: 0.54, blue: 0.36),
                            title: "Field Guide",
                            subtitle: "\(factsCount)/\(AnimalFactCatalog.facts.count) Stage Notes · \(visitorsCount * 3)/\(SanctuaryCatalog.animals.reduce(0) { $0 + $1.facts.count }) Species Facts"
                        ) {
                            appState.screen = .fieldGuide
                        }

                        quickRowButton(
                            icon: "map.fill",
                            tint: Color(red: 0.20, green: 0.54, blue: 0.78),
                            title: "Worlds & Stages",
                            subtitle: "3 Sanctuaries · \(appState.progress.totalStars)/90 Stars"
                        ) {
                            appState.screen = .worldSelect
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 18)
                .frame(maxWidth: 540)
                .frame(maxWidth: .infinity)
            }

            // 5. Clean Bottom Navigation Dock
            bottomNavigationDock
        }
    }

    private func sanctuaryHeroCard(
        world: WorldTheme,
        companion: SanctuaryAnimal,
        visitorsCount: Int,
        dailyFact: AnimalFact,
        accent: Color
    ) -> some View {
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return VStack(spacing: 12) {
            HStack(spacing: 14) {
                Button {
                    appState.hearAnimalCall(companion)
                } label: {
                    AnimalPortraitView(animal: companion, mood: .idle, size: 68)
                        .overlay(Circle().stroke(accent, lineWidth: 2.2))
                        .shadow(color: .black.opacity(0.16), radius: 6, y: 3)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(companion.name) the \(companion.species), tap to hear call")

                VStack(alignment: .leading, spacing: 3) {
                    Text("Whiskers & Wings")
                        .font(.system(.title, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)
                    Text("Red Pandas · Cats · Songbirds")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(textAccent)
                    Text("\(visitorsCount)/\(SanctuaryCatalog.animals.count) Sanctuary Visitors · \(appState.progress.totalStars) ★")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }

            // Today's Naturalist Whisper
            VStack(alignment: .leading, spacing: 3) {
                Text("FIELD WHISPER · \(dailyFact.title.uppercased())")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(textAccent)
                Text(dailyFact.body)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                (colorScheme == .dark ? Color.black.opacity(0.32) : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(0.88)),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .padding(16)
        .background {
            ZStack {
                cardSurface
                if let backdrop = ArtAssets.image(named: world.backdropAssetName) {
                    backdrop
                        .resizable()
                        .scaledToFill()
                        .opacity(colorScheme == .dark ? 0.28 : 0.44)
                        .allowsHitTesting(false)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.30), lineWidth: colorSchemeContrast == .increased ? 1.6 : 1.1)
        )
    }

    private func dailyCard(todayKey: String, todayBest: Int?, activeStreak: Int) -> some View {
        let highlight = BubblePalette.highlightTextColor(dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return Button {
            appState.startDailyChallenge(dateKey: todayKey)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: todayBest != nil ? "checkmark.seal.fill" : "calendar")
                        .font(.title3)
                        .foregroundStyle(highlight)
                    Spacer()
                    Text("\(activeStreak)d")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(highlight.opacity(colorScheme == .dark ? 0.20 : 0.14), in: Capsule())
                        .foregroundStyle(highlight)
                        .accessibilityLabel("\(activeStreak) day streak")
                }
                Text("Daily Challenge")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(todayBest != nil ? "Best \(todayBest!)" : todayKey)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(cardBorder)
        }
        .buttonStyle(.plain)
    }

    private var endlessCard: some View {
        Button {
            appState.startEndless()
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "infinity")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(Color(red: 0.84, green: 0.42, blue: 0.16))
                    Spacer()
                }
                Text("Endless Arcade")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(
                    appState.progress.endlessHighScore > 0
                        ? "Best \(appState.progress.endlessHighScore)"
                        : "Seeded survival"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(cardBorder)
        }
        .buttonStyle(.plain)
    }

    private func quickRowButton(
        icon: String,
        tint: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(tint)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity)
            .background(cardSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(cardBorder)
        }
        .buttonStyle(.plain)
    }

    private var bottomNavigationDock: some View {
        HStack(spacing: 4) {
            dockTab(icon: "pawprint.fill", title: "Sanctuary") { appState.screen = .sanctuary }
            dockTab(icon: "map.fill", title: "Worlds") { appState.screen = .worldSelect }
            dockTab(icon: "book.closed.fill", title: "Guide") { appState.screen = .fieldGuide }
            dockTab(icon: "slider.horizontal.3", title: "Settings") { appState.screen = .settings }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: 540)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Divider()
        }
    }

    private func dockTab(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.body.weight(.semibold))
                Text(title)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private var cardSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(0.92)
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
