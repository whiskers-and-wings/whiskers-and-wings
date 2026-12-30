import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

struct WorldSelectView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var selectedChapter: Int = 1
    @State private var extraUnlockedChapters: Int = 0

    private let columns = [
        GridItem(.adaptive(minimum: 136), spacing: 12),
    ]

    private var maxChapter: Int {
        min(
            SaveBounds.maxStageId / 10,
            max(
                appState.preferences.unlockAllStages ? (4 + extraUnlockedChapters) : 3,
                InfiniteLevelGenerator.chapterNumber(for: appState.progress.highestUnlockedStage)
            )
        )
    }

    private var selectedChapterWorld: WorldTheme {
        if selectedChapter <= 3 {
            return WorldTheme(rawValue: selectedChapter - 1) ?? .redPandaGrove
        }
        return InfiniteLevelGenerator.world(for: (selectedChapter - 1) * 10 + 1)
    }

    var body: some View {
        let starsLabel = maxChapter <= 3 ? "\(appState.progress.totalStars)/90 ★" : "\(appState.progress.totalStars) ★"
        let starsAccessibility = maxChapter <= 3
            ? "\(appState.progress.totalStars) of 90 stars"
            : "\(appState.progress.totalStars) total stars"

        return VStack(spacing: 0) {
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
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("worlds.homeButton")
                Spacer()
                Text("Worlds & Stages")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(starsLabel)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(starsAccessibility)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            if maxChapter <= 3 {
                Picker("Sanctuary World", selection: $appState.selectedWorld) {
                    ForEach(WorldTheme.allCases, id: \.self) { world in
                        Text(world.animalGroupName).tag(world)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .accessibilityIdentifier("worlds.worldPicker")
                .padding(.horizontal, 20)
                .padding(.bottom, 10)
                .onChange(of: appState.selectedWorld) { _, world in
                    selectedChapter = world.rawValue + 1
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 8) {
                        ForEach(1...maxChapter, id: \.self) { ch in
                            let isSelected = selectedChapter == ch
                            let title: String = {
                                if ch <= 3, let w = WorldTheme(rawValue: ch - 1) {
                                    return w.animalGroupName
                                }
                                let lo = (ch - 1) * 10 + 1
                                let hi = ch * 10
                                return "Ch \(ch) · \(lo)–\(hi)"
                            }()
                            Button {
                                selectedChapter = ch
                                appState.selectedWorld = selectedChapterWorld
                            } label: {
                                Text(title)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 44)
                                    .background(
                                        isSelected
                                            ? BubblePalette.worldButtonFill(for: selectedChapterWorld, increaseContrast: increaseContrast)
                                            : (colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06)),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(SanctuaryInteractiveButtonStyle())
                            .accessibilityIdentifier("worlds.chapter.\(ch)")
                        }
                        if appState.preferences.unlockAllStages && maxChapter < SaveBounds.maxStageId / 10 {
                            Button {
                                extraUnlockedChapters += 10
                            } label: {
                                Text("+10 Ch")
                                    .font(.caption.weight(.bold))
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 44)
                                    .background(colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.06), in: Capsule())
                            }
                            .buttonStyle(SanctuaryInteractiveButtonStyle())
                            .accessibilityLabel("Show 10 more infinite chapters")
                            .accessibilityIdentifier("worlds.moreChaptersButton")
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 10)
                .fixedSize(horizontal: false, vertical: true)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    worldBanner(for: selectedChapterWorld, chapter: selectedChapter)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(StageCatalog.stages(inChapter: selectedChapter)) { stage in
                            stageCard(for: stage)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            if selectedChapter <= 3 {
                selectedChapter = appState.selectedWorld.rawValue + 1
            } else if selectedChapter > maxChapter {
                selectedChapter = maxChapter
            }
        }
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private func worldBanner(for world: WorldTheme, chapter: Int) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let factsFound = AnimalFactCatalog.facts(in: world).filter {
            appState.progress.isFactUnlocked(stageId: $0.stageId, unlockAll: appState.preferences.unlockAllStages)
        }.count
        let chapterStars = StageCatalog.stages(inChapter: chapter).reduce(0) { sum, s in
            sum + (appState.progress.stageRecords[s.id]?.stars ?? 0)
        }
        let footerText = chapter > 3
            ? "Chapter \(chapter) · Infinite Sanctuary · \(chapterStars)/30 ★"
            : "Companion: \(world.companionName) (\(world.companionSpecies)) · \(factsFound)/10 Field Notes"

        return HStack(spacing: 14) {
            CompanionPortraitView(world: world, mood: .idle, size: 64)
                .overlay(
                    Circle().stroke(accent.opacity(0.55), lineWidth: 2)
                )
            VStack(alignment: .leading, spacing: 3) {
                Text(chapter > 3 ? "Ch. \(chapter) · \(world.title)" : world.title)
                    .font(.system(.title2, design: .serif, weight: .bold))
                Text(world.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(footerText)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(textAccent)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            (colorScheme == .dark ? Color.white.opacity(0.08) : Color(red: 0.99, green: 0.97, blue: 0.92).opacity(0.92)),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.70 : 0.30), lineWidth: increaseContrast ? 1.5 : 1.2)
        )
        .accessibilityElement(children: .combine)
    }

    private func stageCard(for stage: StageDefinition) -> some View {
        let unlocked = appState.progress.isStageUnlocked(
            stage.id,
            unlockAll: appState.preferences.unlockAllStages
        )
        let record = appState.progress.stageRecords[stage.id]
        let factDiscovered = appState.progress.isFactUnlocked(stageId: stage.id, unlockAll: appState.preferences.unlockAllStages)
        let accent = BubblePalette.worldAccent(for: stage.world)
        let textAccent = BubblePalette.worldTextAccent(for: stage.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let highlight = BubblePalette.highlightTextColor(dark: colorScheme == .dark, increaseContrast: increaseContrast)

        return Button {
            if unlocked {
                appState.requestStart(.puzzle(stageId: stage.id))
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Stage \(stage.id)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(unlocked ? textAccent : .secondary)
                    Spacer()
                    if unlocked {
                        starsRow(count: record?.stars ?? 0)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Text(stage.name)
                    .font(.headline)
                    .foregroundStyle(unlocked ? .primary : .secondary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)

                if stage.objective != .clearAll {
                    HStack(spacing: 4) {
                        Image(systemName: objectiveIcon(for: stage.objective))
                            .font(.caption2.weight(.bold))
                        Text(stage.objective.badgeTitle)
                            .font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(unlocked ? highlight : .secondary)
                    .lineLimit(1)
                }

                Spacer(minLength: 2)

                HStack(spacing: 6) {
                    if let record {
                        Text("Best \(record.bestScore)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("\(stage.palette.count) colors")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if factDiscovered {
                        Image(systemName: "book.fill")
                            .font(.caption2)
                            .foregroundStyle(textAccent)
                            .accessibilityHidden(true)
                    }
                    let mechanics = stageMechanics(for: stage)
                    ForEach(mechanics, id: \.icon) { item in
                        Image(systemName: item.icon)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(14)
            .frame(minHeight: 108, alignment: .topLeading)
            .background(
                (colorScheme == .dark ? Color.white.opacity(unlocked ? 0.10 : 0.04) : Color(red: 0.99, green: 0.98, blue: 0.94).opacity(unlocked ? 0.92 : 0.50)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(unlocked ? accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.30) : Color.clear, lineWidth: colorSchemeContrast == .increased ? 1.5 : 1)
            )
        }
        .buttonStyle(SanctuaryInteractiveButtonStyle())
        .disabled(!unlocked)
        .accessibilityLabel(stageAccessibilityLabel(stage: stage, unlocked: unlocked, record: record, factDiscovered: factDiscovered))
        .accessibilityIdentifier("worlds.stage.\(stage.id)")
    }

    private func stageMechanics(for stage: StageDefinition) -> [(icon: String, name: String)] {
        var result: [(String, String)] = []
        let vals = stage.layout.values
        if vals.contains(.stone) { result.append(("shield.fill", "Stone")) }
        if vals.contains(where: { if case .ice = $0 { return true }; return false }) { result.append(("snowflake", "Ice")) }
        if vals.contains(.lightning) { result.append(("bolt.fill", "Lightning")) }
        if vals.contains(where: { if case .chameleon = $0 { return true }; return false }) { result.append(("circle.lefthalf.filled", "Chameleon")) }
        if vals.contains(where: { if case .wood = $0 { return true }; return false }) { result.append(("square.grid.2x2.fill", "Wood")) }
        if vals.contains(.cloud) { result.append(("cloud.fill", "Cloud")) }
        if vals.contains(where: { if case .blackHole = $0 { return true }; return false }) { result.append(("circle.dashed.inset.filled", "Black Hole")) }
        if vals.contains(where: { if case .ghost = $0 { return true }; return false }) { result.append(("sparkles.rectangle.stack", "Ghost")) }
        if vals.contains(where: { if case .duo = $0 { return true }; return false }) { result.append(("circle.circle.fill", "Duo")) }
        if vals.contains(where: { if case .paint = $0 { return true }; return false }) { result.append(("drop.fill", "Paint")) }
        if vals.contains(.bomb) { result.append(("flame.fill", "Bomb")) }
        return result
    }

    private func stageAccessibilityLabel(
        stage: StageDefinition,
        unlocked: Bool,
        record: StageRecord?,
        factDiscovered: Bool
    ) -> String {
        var parts = ["Stage \(stage.id): \(stage.name)"]
        if stage.objective != .clearAll {
            parts.append(stage.objective.badgeTitle)
        }
        let mechNames = stageMechanics(for: stage).map(\.name)
        if !mechNames.isEmpty {
            parts.append("features " + mechNames.joined(separator: ", "))
        }
        parts.append(unlocked ? "\(record?.stars ?? 0) stars" : "locked")
        if factDiscovered {
            parts.append("field note discovered")
        }
        return parts.joined(separator: ", ")
    }

    private func objectiveIcon(for objective: StageObjective) -> String {
        switch objective {
        case .clearAll: return "sparkles"
        case .rescueLanterns: return "sun.max.fill"
        case .shotLimit: return "leaf.fill"
        case .clearTopRow: return "crown.fill"
        }
    }

    private func starsRow(count: Int) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: index < count ? "star.fill" : "star")
                    .font(.caption2)
                    .foregroundStyle(index < count ? Color.orange : Color.secondary.opacity(0.4))
            }
        }
    }
}
