import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Wingspan-style naturalist Field Guide displaying all 30 verified facts across
/// Red Panda Grove, Sunlit Cat Loft, and Songbird Canopy.
struct FieldGuideView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    var body: some View {
        let worldFacts = AnimalFactCatalog.facts(in: appState.selectedWorld)
        let totalDiscovered = appState.progress.discoveredFactIds(unlockAll: appState.preferences.unlockAllStages).count
        let worldDiscovered = worldFacts.filter { isFactVisible($0) }.count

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
                Text("\(totalDiscovered)/\(AnimalFactCatalog.facts.count)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(totalDiscovered) of \(AnimalFactCatalog.facts.count) animal facts discovered")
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
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    guideHeader(world: appState.selectedWorld, discovered: worldDiscovered, total: worldFacts.count)

                    ForEach(worldFacts) { fact in
                        specimenCard(for: fact, unlocked: isFactVisible(fact))
                    }
                }
                .padding(20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func isFactVisible(_ fact: AnimalFact) -> Bool {
        appState.progress.isFactUnlocked(stageId: fact.stageId, unlockAll: appState.preferences.unlockAllStages)
    }

    private func guideHeader(world: WorldTheme, discovered: Int, total: Int) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        return HStack(spacing: 14) {
            CompanionPortraitView(world: world, mood: .idle, size: 72)
                .overlay(Circle().stroke(accent.opacity(0.6), lineWidth: 2))
            VStack(alignment: .leading, spacing: 4) {
                Text(world.title)
                    .font(.system(.title2, design: .serif, weight: .bold))
                Text("Companion: \(world.companionName) the \(world.companionSpecies)")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(accent)
                Text("\(discovered) of \(total) naturalist field notes discovered")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(cardSurface(unlocked: true), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.30), lineWidth: 1.2)
        )
        .accessibilityElement(children: .combine)
    }

    private func specimenCard(for fact: AnimalFact, unlocked: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: fact.world)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("NO. \(String(format: "%02d", fact.id)) · STAGE \(fact.stageId)")
                    .font(.caption2.weight(.bold).monospacedDigit())
                    .foregroundStyle(unlocked ? accent : .secondary)
                Spacer()
                Image(systemName: unlocked ? "checkmark.seal.fill" : "lock.fill")
                    .font(.caption)
                    .foregroundStyle(unlocked ? accent : .secondary)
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
