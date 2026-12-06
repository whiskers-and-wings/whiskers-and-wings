import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-style naturalist Field Guide showcasing both the 30 stage Field Notes
/// and all 18 illustrated Species Cards (54 uplifting animal facts = 84 total verified facts).
struct FieldGuideView: View {
    enum GuideSection: String, CaseIterable {
        case fieldNotes = "Stage Notes"
        case speciesCards = "Species Cards"
    }

    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var section: GuideSection = .fieldNotes

    var body: some View {
        let worldFacts = AnimalFactCatalog.facts(in: appState.selectedWorld)
        let worldAnimals = SanctuaryCatalog.animals(in: appState.selectedWorld)
        let totalDiscoveredNotes = appState.progress.discoveredFactIds(unlockAll: appState.preferences.unlockAllStages).count
        let totalSpecies = SanctuaryCatalog.animals.filter { isAnimalVisible($0) }.count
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
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Field Guide")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text(
                    section == .fieldNotes
                        ? "\(totalDiscoveredNotes)/\(AnimalFactCatalog.facts.count)"
                        : "\(totalSpecies)/\(SanctuaryCatalog.animals.count)"
                )
                .font(.subheadline.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .accessibilityLabel(
                    section == .fieldNotes
                        ? "\(totalDiscoveredNotes) of \(AnimalFactCatalog.facts.count) stage field notes discovered"
                        : "\(totalSpecies) of \(SanctuaryCatalog.animals.count) sanctuary species welcomed"
                )
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            VStack(spacing: 8) {
                Picker("Guide Section", selection: $section) {
                    ForEach(GuideSection.allCases, id: \.self) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)

                Picker("Animal Group", selection: $appState.selectedWorld) {
                    ForEach(WorldTheme.allCases, id: \.self) { world in
                        Text(world.animalGroupName).tag(world)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if section == .fieldNotes {
                        guideHeader(
                            world: appState.selectedWorld,
                            subtitle: "\(worldDiscoveredNotes) of \(worldFacts.count) stage field notes discovered · \(worldSpeciesUnlocked)/\(worldAnimals.count) species welcomed"
                        )
                        ForEach(worldFacts) { fact in
                            specimenCard(for: fact, unlocked: isFactVisible(fact))
                        }
                    } else {
                        guideHeader(
                            world: appState.selectedWorld,
                            subtitle: "\(worldSpeciesUnlocked) of \(worldAnimals.count) species welcomed · \(worldSpeciesUnlocked * 3)/\(worldAnimals.count * 3) species facts"
                        )
                        ForEach(worldAnimals) { animal in
                            speciesGuideCard(for: animal, unlocked: isAnimalVisible(animal))
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 660)
                .frame(maxWidth: .infinity)
            }
        }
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

    private func speciesGuideCard(for animal: SanctuaryAnimal, unlocked: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let buttonFill = BubblePalette.worldButtonFill(for: animal.world, increaseContrast: increaseContrast)
        let activeButtonFill = BubblePalette.highlightButtonFill(increaseContrast: increaseContrast)
        let isActive = appState.activeCompanion.id == animal.id
        let goal = animal.unlockGoal.progress(for: appState.progress)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AnimalPortraitView(animal: animal, mood: isActive ? .victory : .idle, size: 60, locked: !unlocked)
                    .overlay(Circle().stroke(isActive ? Color.orange : accent.opacity(unlocked ? 0.65 : 0.25), lineWidth: 1.8))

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
                if unlocked {
                    Button {
                        appState.hearAnimalCall(animal)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(textAccent)
                            .frame(width: 44, height: 44)
                            .background(accent.opacity(0.14), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Hear \(animal.name)'s call")
                }
            }

            if unlocked {
                ForEach(animal.facts) { note in
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Text(note.category.label.uppercased())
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
                    Text("Trait: \(animal.trait.title) (\(animal.trait.shortBadge))")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        appState.selectCompanion(animal)
                    } label: {
                        Text(isActive ? "Active" : "Bring Along")
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(isActive ? activeButtonFill : buttonFill, in: Capsule())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .disabled(isActive)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Unlock Goal: \(animal.unlockGoal.description)")
                        .font(.subheadline)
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
