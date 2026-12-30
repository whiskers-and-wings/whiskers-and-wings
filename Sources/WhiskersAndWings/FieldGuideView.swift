import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-style naturalist Field Guide focused on archival reading:
/// browse the 30 stage Field Notes and 54 uplifting Species Lore entries by Sanctuary habitat,
/// with direct links to My Sanctuary for auditioning calls and equipping companions.
struct FieldGuideView: View {
    enum GuideFilter: String, CaseIterable {
        case stageNotes = "Stage Notes"
        case speciesLore = "Species Lore"
    }

    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var filter: GuideFilter = .stageNotes

    var body: some View {
        let worldFacts = AnimalFactCatalog.facts(in: appState.selectedWorld)
        let worldAnimals = SanctuaryCatalog.animals(in: appState.selectedWorld)
        let totalDiscoveredNotes = appState.progress.discoveredFactIds(unlockAll: appState.preferences.unlockAllStages).count
        let totalSpeciesFacts = SanctuaryCatalog.animals.filter { isAnimalVisible($0) }.count * 3
        let totalAllFacts = AnimalFactCatalog.facts.count + SanctuaryCatalog.animals.count * 3
        let worldDiscoveredNotes = worldFacts.filter { isFactVisible($0) }.count
        let worldSpeciesUnlocked = worldAnimals.filter { isAnimalVisible($0) }.count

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
                .accessibilityIdentifier("guide.homeButton")
                Spacer()
                Text("Field Guide")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(totalDiscoveredNotes + totalSpeciesFacts)/\(totalAllFacts)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(totalDiscoveredNotes + totalSpeciesFacts) of \(totalAllFacts) naturalist facts discovered")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            Picker("Animal Group", selection: $appState.selectedWorld) {
                ForEach(WorldTheme.allCases, id: \.self) { world in
                    Text(world.animalGroupName).tag(world)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .accessibilityIdentifier("guide.worldPicker")
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    guideHeader(
                        world: appState.selectedWorld,
                        subtitle: "\(worldDiscoveredNotes)/\(worldFacts.count) Stage Notes · \(worldSpeciesUnlocked * 3)/\(worldAnimals.count * 3) Species Lore"
                    )

                    // Editorial filter chips (distinct from the top world segmented control)
                    HStack(spacing: 8) {
                        filterChip(
                            title: "Stage Notes (\(worldDiscoveredNotes)/\(worldFacts.count))",
                            selected: filter == .stageNotes,
                            world: appState.selectedWorld,
                            identifier: "guide.stageNotesChip"
                        ) {
                            filter = .stageNotes
                        }
                        filterChip(
                            title: "Species Lore (\(worldSpeciesUnlocked)/\(worldAnimals.count))",
                            selected: filter == .speciesLore,
                            world: appState.selectedWorld,
                            identifier: "guide.speciesLoreChip"
                        ) {
                            filter = .speciesLore
                        }
                        Spacer(minLength: 0)
                    }

                    if filter == .stageNotes {
                        ForEach(worldFacts) { fact in
                            specimenCard(for: fact, unlocked: isFactVisible(fact))
                        }
                    } else {
                        ForEach(worldAnimals) { animal in
                            speciesLoreCard(for: animal, unlocked: isAnimalVisible(animal))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func filterChip(title: String, selected: Bool, world: WorldTheme, identifier: String, action: @escaping () -> Void) -> some View {
        let fill = BubblePalette.worldButtonFill(for: world, increaseContrast: increaseContrast)
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return Button(action: action) {
            Text(title)
                .font(.caption.weight(.bold))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(
                    selected ? fill : cardSurface(unlocked: true),
                    in: Capsule()
                )
                .overlay(
                    Capsule().stroke(
                        selected ? Color.clear : textAccent.opacity(0.30),
                        lineWidth: 1
                    )
                )
                .foregroundStyle(selected ? Color.white : textAccent)
        }
        .buttonStyle(SanctuaryInteractiveButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    private func isFactVisible(_ fact: AnimalFact) -> Bool {
        appState.progress.isFactUnlocked(stageId: fact.stageId, unlockAll: appState.preferences.unlockAllStages)
    }

    private func isAnimalVisible(_ animal: SanctuaryAnimal) -> Bool {
        appState.progress.isAnimalUnlocked(animal.id, unlockAll: appState.preferences.unlockAllStages)
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private func guideHeader(world: WorldTheme, subtitle: String) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        let textAccent = BubblePalette.worldTextAccent(for: world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return HStack(spacing: 14) {
            CompanionPortraitView(world: world, mood: .idle, size: 70)
                .overlay(Circle().stroke(accent.opacity(0.6), lineWidth: 2))
            VStack(alignment: .leading, spacing: 4) {
                Text(world.title)
                    .font(.system(.title2, design: .serif, weight: .bold))
                Text("Founding Companion: \(world.companionName) the \(world.companionSpecies)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(textAccent)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(cardSurface(unlocked: true), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.72 : 0.30), lineWidth: increaseContrast ? 1.5 : 1.2)
        )
        .accessibilityElement(children: .combine)
    }

    private func speciesLoreCard(for animal: SanctuaryAnimal, unlocked: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let goal = animal.unlockGoal.progress(for: appState.progress, asOf: appState.todayKey)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AnimalPortraitView(animal: animal, mood: .idle, size: 58, locked: !unlocked)
                    .overlay(Circle().stroke(accent.opacity(unlocked ? 0.65 : 0.25), lineWidth: 1.8))

                VStack(alignment: .leading, spacing: 2) {
                    Text(unlocked ? "\(animal.name) · \(animal.species)" : "Undiscovered Species")
                        .font(.system(.headline, design: .serif, weight: .bold))
                        .foregroundStyle(unlocked ? .primary : .secondary)
                    Text(unlocked ? "\(animal.latinName) · \(animal.habitatTag)" : animal.habitatTag)
                        .font(.caption.italic())
                        .foregroundStyle(.secondary)
                    if unlocked {
                        Text("\(animal.activeTime) · \(animal.sizeLabel) · \(animal.dietLabel)")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer(minLength: 0)
            }

            if unlocked {
                ForEach(animal.facts) { note in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(note.category.label)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(textAccent)
                            Text("· \(note.title)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                        }
                        Text(note.body)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        (colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.03)),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }

                HStack {
                    Text("\(animal.trait.title) · \(animal.trait.shortBadge)")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        appState.selectedWorld = animal.world
                        appState.screen = .sanctuary
                    } label: {
                        Label("Visit in Sanctuary", systemImage: "pawprint.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(textAccent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(accent.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(SanctuaryInteractiveButtonStyle())
                    .accessibilityIdentifier("guide.visitSanctuary.\(animal.id)")
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Invitation Goal: \(animal.unlockGoal.description)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(animal.unlockGoal.sourceHint)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    ProgressView(value: Double(goal.current), total: Double(max(1, goal.target)))
                        .tint(textAccent)
                    Text("\(goal.current) / \(goal.target)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface(unlocked: unlocked), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    unlocked
                        ? accent.opacity(increaseContrast ? 0.70 : 0.26)
                        : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.08)),
                    lineWidth: increaseContrast ? 1.5 : 1.0
                )
        )
    }

    private func specimenCard(for fact: AnimalFact, unlocked: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: fact.world)
        let textAccent = BubblePalette.worldTextAccent(for: fact.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("NO. \(String(format: "%02d", fact.id)) · STAGE \(fact.stageId)")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(unlocked ? textAccent : .secondary)
                Spacer()
                Image(systemName: unlocked ? "checkmark.seal.fill" : "lock.fill")
                    .font(.caption)
                    .foregroundStyle(unlocked ? textAccent : .secondary)
            }

            if unlocked {
                Text(fact.title)
                    .font(.system(.headline, design: .serif, weight: .bold))
                    .foregroundStyle(.primary)
                Text("\(fact.world.animalSingularName) · \(fact.latinName)")
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                Text(fact.body)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Undiscovered Field Note")
                    .font(.system(.headline, design: .serif, weight: .semibold))
                    .foregroundStyle(.secondary)
                Text("Clear Stage \(fact.stageId) in \(fact.world.title) to unlock this \(fact.world.animalSingularName.lowercased()) fact.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardSurface(unlocked: unlocked), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(
                    unlocked
                        ? accent.opacity(colorSchemeContrast == .increased ? 0.70 : 0.26)
                        : (colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.08)),
                    lineWidth: colorSchemeContrast == .increased ? 1.5 : 1.0
                )
        )
        .accessibilityElement(children: .combine)
    }

    private func cardSurface(unlocked: Bool) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(unlocked ? 0.09 : 0.04)
        }
        return Color(red: 0.99, green: 0.97, blue: 0.92).opacity(unlocked ? 0.94 : 0.56)
    }
}
