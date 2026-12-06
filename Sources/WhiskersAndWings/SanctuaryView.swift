import SwiftUI
#if canImport(WhiskersCore)
import WhiskersCore
#endif

/// Interactive 3-habitat Wingspan-style Sanctuary diorama where unlocked wildlife companions
/// gather in their watercolor habitats and can be auditioned, studied, or brought into play.
struct SanctuaryView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @State private var inspectedAnimal: SanctuaryAnimal?

    private let perchCoords: [(x: CGFloat, y: CGFloat)] = [
        (0.22, 0.30),
        (0.54, 0.24),
        (0.80, 0.36),
        (0.26, 0.68),
        (0.56, 0.64),
        (0.82, 0.72),
    ]

    var body: some View {
        let world = appState.selectedWorld
        let worldAnimals = SanctuaryCatalog.animals(in: world)
        let totalUnlocked = SanctuaryCatalog.animals.filter {
            appState.progress.isAnimalUnlocked($0.id, unlockAll: appState.preferences.unlockAllStages)
        }.count
        let activeComp = appState.activeCompanion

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
                Text("My Sanctuary")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Text("\(totalUnlocked)/\(SanctuaryCatalog.animals.count)")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("\(totalUnlocked) of \(SanctuaryCatalog.animals.count) sanctuary visitors welcomed")
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)

            Picker("Habitat", selection: $appState.selectedWorld) {
                ForEach(WorldTheme.allCases, id: \.self) { theme in
                    Text(theme.animalGroupName).tag(theme)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    activeCompanionBanner(companion: activeComp)
                    habitatPanorama(world: world, animals: worldAnimals, activeId: activeComp.id)

                    Text("\(world.title) Visitors")
                        .font(.system(.title3, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 158), spacing: 12)], spacing: 12) {
                        ForEach(worldAnimals) { animal in
                            animalCard(
                                animal: animal,
                                unlocked: isUnlocked(animal),
                                isActive: activeComp.id == animal.id
                            )
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
        }
        .sheet(item: $inspectedAnimal) { animal in
            SpecimenDetailSheet(
                animal: animal,
                unlocked: isUnlocked(animal),
                isActive: appState.activeCompanion.id == animal.id,
                progress: appState.progress,
                perksEnabled: appState.preferences.companionPerksEnabled,
                onHearCall: { appState.hearAnimalCall(animal) },
                onSelectCompanion: { appState.selectCompanion(animal) }
            )
        }
    }

    private func isUnlocked(_ animal: SanctuaryAnimal) -> Bool {
        appState.progress.isAnimalUnlocked(animal.id, unlockAll: appState.preferences.unlockAllStages)
    }

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    private func activeCompanionBanner(companion: SanctuaryAnimal) -> some View {
        let accent = BubblePalette.worldAccent(for: companion.world)
        let textAccent = BubblePalette.worldTextAccent(for: companion.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        return HStack(spacing: 12) {
            AnimalPortraitView(animal: companion, mood: .idle, size: 54)
                .overlay(Circle().stroke(accent, lineWidth: 2))
            VStack(alignment: .leading, spacing: 2) {
                Text("ACTIVE COMPANION")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(textAccent)
                Text("\(companion.name) · \(companion.species)")
                    .font(.system(.headline, design: .serif, weight: .bold))
                Text(
                    appState.preferences.companionPerksEnabled
                        ? "\(companion.trait.title): \(companion.trait.shortBadge)"
                        : "Classic Rules active (perks off in Settings)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Button {
                appState.hearAnimalCall(companion)
            } label: {
                Image(systemName: "speaker.wave.2.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(textAccent)
                    .frame(width: 44, height: 44)
                    .background(accent.opacity(0.14), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Hear \(companion.name)'s call")
        }
        .padding(14)
        .background(cardSurface(unlocked: true), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accent.opacity(increaseContrast ? 0.72 : 0.30), lineWidth: increaseContrast ? 1.6 : 1.2)
        )
    }

    private func habitatPanorama(world: WorldTheme, animals: [SanctuaryAnimal], activeId: String) -> some View {
        let accent = BubblePalette.worldAccent(for: world)
        return GeometryReader { geo in
            ZStack {
                if let backdrop = ArtAssets.image(named: world.backdropAssetName) {
                    backdrop
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .opacity(colorScheme == .dark ? 0.42 : 0.78)
                        .clipped()
                } else {
                    LinearGradient(
                        colors: BubblePalette.worldBackdropColors(for: world, dark: colorScheme == .dark),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }

                // Subtle vignette so perched medallions pop crisply
                LinearGradient(
                    colors: [
                        Color.black.opacity(colorScheme == .dark ? 0.30 : 0.04),
                        Color.black.opacity(colorScheme == .dark ? 0.48 : 0.14),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                ForEach(Array(animals.enumerated()), id: \.element.id) { index, animal in
                    let coord = perchCoords[index % perchCoords.count]
                    let unlocked = isUnlocked(animal)
                    let isActive = animal.id == activeId
                    let prog = animal.unlockGoal.progress(for: appState.progress)

                    Button {
                        if unlocked {
                            appState.hearAnimalCall(animal)
                        }
                        inspectedAnimal = animal
                    } label: {
                        VStack(spacing: 3) {
                            ZStack(alignment: .topTrailing) {
                                AnimalPortraitView(
                                    animal: animal,
                                    mood: isActive ? .victory : .idle,
                                    size: isActive ? 60 : 52,
                                    locked: !unlocked
                                )
                                .overlay(
                                    Circle().stroke(
                                        isActive ? Color.orange : (unlocked ? accent.opacity(0.85) : Color.secondary.opacity(0.45)),
                                        lineWidth: isActive ? 2.8 : 1.8
                                    )
                                )
                                .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                            }

                            Text(unlocked ? animal.name : "\(prog.current)/\(prog.target)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(unlocked ? .primary : .secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .frame(minWidth: 48, minHeight: 48)
                    }
                    .buttonStyle(.plain)
                    .position(x: geo.size.width * coord.x, y: geo.size.height * coord.y)
                    .accessibilityLabel(
                        unlocked
                            ? "\(animal.name) the \(animal.species)\(isActive ? ", active companion" : "")"
                            : "Locked visitor, \(animal.unlockGoal.description), progress \(prog.current) of \(prog.target)"
                    )
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.34), lineWidth: 1.4)
            )
        }
        .frame(height: 230)
    }

    private func animalCard(animal: SanctuaryAnimal, unlocked: Bool, isActive: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let highlight = BubblePalette.highlightTextColor(dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let prog = animal.unlockGoal.progress(for: appState.progress)
        let frac = Double(prog.current) / Double(max(1, prog.target))

        return Button {
            if unlocked {
                appState.hearAnimalCall(animal)
            }
            inspectedAnimal = animal
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    AnimalPortraitView(animal: animal, mood: isActive ? .victory : .idle, size: 46, locked: !unlocked)
                        .overlay(Circle().stroke(isActive ? highlight : accent.opacity(unlocked ? 0.6 : 0.25), lineWidth: isActive ? 2.2 : 1.2))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(unlocked ? animal.name : "Hidden Visitor")
                            .font(.system(.subheadline, design: .serif, weight: .bold))
                            .foregroundStyle(unlocked ? .primary : .secondary)
                            .lineLimit(1)
                        Text(unlocked ? animal.species : animal.habitatTag)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }

                if unlocked {
                    HStack(spacing: 4) {
                        Image(systemName: isActive ? "checkmark.circle.fill" : "sparkles")
                            .font(.caption2)
                            .foregroundStyle(isActive ? highlight : textAccent)
                        Text(isActive ? "Active Companion" : animal.trait.shortBadge)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(isActive ? highlight : textAccent)
                            .lineLimit(1)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(animal.unlockGoal.description)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                        GeometryReader { barGeo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.secondary.opacity(0.18))
                                Capsule().fill(textAccent).frame(width: max(4, barGeo.size.width * frac))
                            }
                        }
                        .frame(height: 5)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 108, alignment: .topLeading)
            .background(cardSurface(unlocked: unlocked), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(
                        isActive
                            ? Color.orange.opacity(0.75)
                            : (unlocked ? accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.28) : Color.secondary.opacity(0.16)),
                        lineWidth: isActive ? 1.8 : 1.0
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            unlocked
                ? "\(animal.name) the \(animal.species), \(isActive ? "active companion" : animal.trait.shortBadge)"
                : "Locked visitor in \(animal.habitatTag), \(animal.unlockGoal.description), progress \(prog.current) of \(prog.target)"
        )
    }

    private func cardSurface(unlocked: Bool) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(unlocked ? 0.09 : 0.04)
        }
        return Color(red: 0.99, green: 0.97, blue: 0.92).opacity(unlocked ? 0.94 : 0.58)
    }
}

/// Illustrated Wingspan-style specimen sheet displaying animal metadata, trait, vocalization,
/// unlock goal progress, and 3 joyful verified naturalist facts.
struct SpecimenDetailSheet: View {
    let animal: SanctuaryAnimal
    let unlocked: Bool
    let isActive: Bool
    let progress: PlayerProgress
    let perksEnabled: Bool
    let onHearCall: () -> Void
    let onSelectCompanion: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var increaseContrast: Bool {
        colorSchemeContrast == .increased
    }

    var body: some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let buttonFill = BubblePalette.worldButtonFill(for: animal.world, increaseContrast: increaseContrast)
        let activeButtonFill = BubblePalette.highlightButtonFill(increaseContrast: increaseContrast)
        let goalProgress = animal.unlockGoal.progress(for: progress)

        return VStack(spacing: 0) {
            HStack {
                Text(animal.world.title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(textAccent)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.headline)
                    .frame(minWidth: 44, minHeight: 44)
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 16) {
                        AnimalPortraitView(animal: animal, mood: isActive ? .victory : .idle, size: 88, locked: !unlocked)
                            .overlay(Circle().stroke(accent.opacity(0.7), lineWidth: 2.2))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(unlocked ? animal.name : "Undiscovered Visitor")
                                .font(.system(.title2, design: .serif, weight: .bold))
                            Text(unlocked ? animal.species : "Sanctuary Silhouette")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(textAccent)
                            if unlocked {
                                Text(animal.latinName)
                                    .font(.caption.italic())
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer(minLength: 0)
                    }

                    if unlocked {
                        // Wingspan metadata strip (stacks cleanly at accessibility text sizes)
                        if dynamicTypeSize.isAccessibilitySize {
                            VStack(spacing: 8) {
                                metaPill(title: "Active", value: animal.activeTime)
                                metaPill(title: "Size", value: animal.sizeLabel)
                                metaPill(title: "Diet", value: animal.dietLabel)
                            }
                        } else {
                            HStack(spacing: 8) {
                                metaPill(title: "Active", value: animal.activeTime)
                                metaPill(title: "Size", value: animal.sizeLabel)
                                metaPill(title: "Diet", value: animal.dietLabel)
                            }
                        }

                        // Companion trait + action buttons
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Image(systemName: "sparkles")
                                    .foregroundStyle(textAccent)
                                Text("\(animal.trait.title) · \(animal.trait.shortBadge)")
                                    .font(.subheadline.weight(.bold))
                            }
                            Text(animal.trait.summary + (perksEnabled ? "" : " (Enable Companion Traits in Settings to activate.)"))
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 10) {
                                Button(action: onHearCall) {
                                    Label("Hear Call", systemImage: "speaker.wave.2.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .foregroundStyle(textAccent)
                                }
                                .buttonStyle(.plain)

                                Button(action: onSelectCompanion) {
                                    Label(isActive ? "Active Companion" : "Bring Along", systemImage: isActive ? "checkmark.circle.fill" : "pawprint.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(isActive ? activeButtonFill : buttonFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .foregroundStyle(.white)
                                }
                                .buttonStyle(.plain)
                                .disabled(isActive)
                            }
                        }
                        .padding(14)
                        .background(noteSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        // 3 Joyful Naturalist Field Notes
                        Text("Naturalist Field Notes")
                            .font(.system(.headline, design: .serif, weight: .bold))

                        ForEach(animal.facts) { note in
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(note.category.label.uppercased())
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(textAccent)
                                    Spacer()
                                }
                                Text(note.title)
                                    .font(.system(.subheadline, design: .serif, weight: .bold))
                                Text(note.body)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(noteSurface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("SANCTUARY INVITATION GOAL")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(textAccent)
                            Text(animal.unlockGoal.description)
                                .font(.headline)
                            ProgressView(value: Double(goalProgress.current), total: Double(max(1, goalProgress.target)))
                                .tint(textAccent)
                            Text("Progress: \(goalProgress.current) / \(goalProgress.target)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text("Habitat: \(animal.habitatTag)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(noteSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(20)
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 520)
        #endif
    }

    private func metaPill(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.caption2.weight(.bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(noteSurface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var noteSurface: Color {
        colorScheme == .dark ? Color.white.opacity(0.08) : Color(red: 0.98, green: 0.95, blue: 0.89)
    }
}
