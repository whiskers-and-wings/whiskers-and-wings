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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var inspectedAnimal: SanctuaryAnimal?
    @State private var deferredGoalDestination: UnlockDestination?

    private let perchCoords: [(x: CGFloat, y: CGFloat)] = [
        (0.20, 0.30),
        (0.52, 0.25),
        (0.81, 0.34),
        (0.24, 0.69),
        (0.55, 0.66),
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
                        .contentShape(Rectangle())
                }
                .buttonStyle(SanctuaryInteractiveButtonStyle())
                .keyboardShortcut(inspectedAnimal == nil ? .cancelAction : nil)
                .accessibilityIdentifier("sanctuary.homeButton")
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
            .accessibilityIdentifier("sanctuary.habitatPicker")
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    activeCompanionBanner(companion: activeComp)
                    habitatPanorama(world: world, animals: worldAnimals, activeId: activeComp.id)

                    Text("\(world.title) Visitors")
                        .font(.system(.title3, design: .serif, weight: .bold))
                        .accessibilityAddTraits(.isHeader)

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 168), spacing: 12)], spacing: 12) {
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
        .sheet(
            item: $inspectedAnimal,
            onDismiss: {
                if let target = deferredGoalDestination {
                    deferredGoalDestination = nil
                    appState.requestUnlockDestination(target)
                }
            }
        ) { animal in
            SpecimenDetailSheet(
                animal: animal,
                unlocked: isUnlocked(animal),
                isActive: appState.activeCompanion.id == animal.id,
                isPinned: appState.isCompanionPinned,
                progress: appState.progress,
                todayKey: appState.todayKey,
                perksEnabled: appState.preferences.companionPerksEnabled,
                onHearCall: { appState.hearAnimalCall(animal) },
                onSelectCompanion: { appState.selectCompanion(animal) },
                onFollowWorldAuto: { appState.clearSelectedCompanion() },
                onGoPlayGoal: { destination in
                    deferredGoalDestination = destination
                    inspectedAnimal = nil
                }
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
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                AnimalPortraitView(animal: companion, mood: .idle, size: 54)
                    .overlay(Circle().stroke(accent, lineWidth: 2))
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.isCompanionPinned ? "Pinned Companion" : "World Founding Companion")
                        .font(.caption.weight(.bold))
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
                .buttonStyle(SanctuaryInteractiveButtonStyle(pressedScale: 0.94))
                .accessibilityLabel("Hear \(companion.name)'s call")
                .accessibilityIdentifier("sanctuary.hearCallButton")
            }

            if appState.isCompanionPinned {
                HStack(spacing: 8) {
                    Text("Pinned across all worlds")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        appState.clearSelectedCompanion()
                    } label: {
                        Label("Follow World Auto", systemImage: "arrow.uturn.backward")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(textAccent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 44)
                            .background(accent.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(SanctuaryInteractiveButtonStyle())
                    .accessibilityHint("Unpins \(companion.name) so Rusty, Mochi, and Pip accompany their home sanctuaries")
                    .accessibilityIdentifier("sanctuary.followWorldAutoButton")
                }
            }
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
                LinearGradient(
                    colors: BubblePalette.worldBackdropColors(for: world, dark: colorScheme == .dark),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .overlay(alignment: .top) {
                    if let backdrop = ArtAssets.image(named: world.backdropAssetName) {
                        backdrop
                            .resizable()
                            .scaledToFill()
                            .opacity(colorScheme == .dark ? 0.36 : 0.72)
                            .accessibilityHidden(true)
                    }
                }
                .clipped()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                // Wide-friendly botanical edge framing so landscape iPad/Mac panoramas stay lush
                Canvas { context, size in
                    WingspanArtwork.drawHabitatBackdrop(
                        in: &context,
                        rect: CGRect(origin: .zero, size: size),
                        world: world,
                        dark: colorScheme == .dark,
                        time: 0,
                        reduceMotion: true
                    )
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                // Subtle vignette so perched medallions pop crisply
                LinearGradient(
                    colors: [
                        Color.black.opacity(colorScheme == .dark ? 0.28 : 0.03),
                        Color.black.opacity(colorScheme == .dark ? 0.46 : 0.14),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                ForEach(Array(animals.enumerated()), id: \.element.id) { index, animal in
                    let coord = perchCoords[index % perchCoords.count]
                    let unlocked = isUnlocked(animal)
                    let isActive = animal.id == activeId
                    let prog = animal.unlockGoal.progress(for: appState.progress, asOf: appState.todayKey)

                    Button {
                        if unlocked {
                            appState.hearAnimalCall(animal)
                        }
                        inspectedAnimal = animal
                    } label: {
                        VStack(spacing: 3) {
                            AnimalPortraitView(
                                animal: animal,
                                mood: isActive ? .victory : .idle,
                                size: isActive ? 62 : 54,
                                locked: !unlocked
                            )
                            .overlay(
                                Circle().stroke(
                                    isActive ? Color.orange : (unlocked ? accent.opacity(0.85) : Color.secondary.opacity(0.45)),
                                    lineWidth: isActive ? 2.8 : 1.8
                                )
                            )
                            .shadow(color: .black.opacity(0.22), radius: 5, y: 2)

                            Text(unlocked ? animal.name : "\(prog.current)/\(prog.target)")
                                .font(.caption2.weight(.bold).monospacedDigit())
                                .foregroundStyle(unlocked ? .primary : .secondary)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .frame(minWidth: 48, minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(SanctuaryInteractiveButtonStyle(pressedScale: 0.94))
                    .position(x: geo.size.width * coord.x, y: geo.size.height * coord.y)
                    .accessibilityLabel(
                        unlocked
                            ? "\(animal.name) the \(animal.species)\(isActive ? ", active companion" : "")"
                            : "Locked visitor, \(animal.unlockGoal.description), progress \(prog.current) of \(prog.target)"
                    )
                    .accessibilityIdentifier("sanctuary.perch.\(animal.id)")
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(accent.opacity(colorSchemeContrast == .increased ? 0.72 : 0.34), lineWidth: 1.4)
            )
        }
        .frame(height: 256)
    }

    private func animalCard(animal: SanctuaryAnimal, unlocked: Bool, isActive: Bool) -> some View {
        let accent = BubblePalette.worldAccent(for: animal.world)
        let textAccent = BubblePalette.worldTextAccent(for: animal.world, dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let highlight = BubblePalette.highlightTextColor(dark: colorScheme == .dark, increaseContrast: increaseContrast)
        let prog = animal.unlockGoal.progress(for: appState.progress, asOf: appState.todayKey)
        let frac = Double(prog.current) / Double(max(1, prog.target))

        return Button {
            if unlocked {
                appState.hearAnimalCall(animal)
            }
            inspectedAnimal = animal
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    AnimalPortraitView(animal: animal, mood: isActive ? .victory : .idle, size: 48, locked: !unlocked)
                        .overlay(Circle().stroke(isActive ? highlight : accent.opacity(unlocked ? 0.6 : 0.25), lineWidth: isActive ? 2.2 : 1.2))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(unlocked ? animal.name : "Hidden Visitor")
                            .font(.system(.subheadline, design: .serif, weight: .bold))
                            .foregroundStyle(unlocked ? .primary : .secondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .minimumScaleFactor(0.82)
                        Text(unlocked ? animal.species : animal.habitatTag)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .minimumScaleFactor(0.82)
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
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                            .minimumScaleFactor(0.82)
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
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(SanctuaryInteractiveButtonStyle())
        .accessibilityLabel(
            unlocked
                ? "\(animal.name) the \(animal.species), \(isActive ? "active companion" : animal.trait.shortBadge)"
                : "Locked visitor in \(animal.habitatTag), \(animal.unlockGoal.description), progress \(prog.current) of \(prog.target)"
        )
        .accessibilityIdentifier("sanctuary.card.\(animal.id)")
    }

    private func cardSurface(unlocked: Bool) -> Color {
        if colorScheme == .dark {
            return Color.white.opacity(unlocked ? 0.09 : 0.04)
        }
        return Color(red: 0.99, green: 0.97, blue: 0.92).opacity(unlocked ? 0.94 : 0.58)
    }
}

/// Illustrated Wingspan-style specimen sheet displaying animal metadata, trait, vocalization,
/// unlock goal progress with contextual play shortcut, and 3 joyful verified naturalist facts.
struct SpecimenDetailSheet: View {
    let animal: SanctuaryAnimal
    let unlocked: Bool
    let isActive: Bool
    let isPinned: Bool
    let progress: PlayerProgress
    let todayKey: String
    let perksEnabled: Bool
    let onHearCall: () -> Void
    let onSelectCompanion: () -> Void
    let onFollowWorldAuto: () -> Void
    let onGoPlayGoal: (UnlockDestination) -> Void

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
        let goalProgress = animal.unlockGoal.progress(for: progress, asOf: todayKey)

        return VStack(spacing: 0) {
            HStack {
                Text(animal.world.title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(textAccent)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.headline)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(SanctuaryInteractiveButtonStyle())
                .keyboardShortcut(.cancelAction)
                .accessibilityIdentifier("specimen.doneButton")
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
                                .buttonStyle(SanctuaryInteractiveButtonStyle())
                                .accessibilityIdentifier("specimen.hearCallButton")

                                let alreadyPinnedHere = isActive && isPinned
                                Button(action: onSelectCompanion) {
                                    Label(
                                        alreadyPinnedHere ? "Pinned Companion" : (isActive ? "Pin Everywhere" : "Bring Along"),
                                        systemImage: alreadyPinnedHere ? "checkmark.circle.fill" : "pawprint.fill"
                                    )
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(alreadyPinnedHere ? activeButtonFill : buttonFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(.white)
                                }
                                .buttonStyle(SanctuaryInteractiveButtonStyle())
                                .disabled(alreadyPinnedHere)
                                .accessibilityIdentifier("specimen.selectCompanionButton")
                            }

                            if isActive && isPinned {
                                Button(action: onFollowWorldAuto) {
                                    Label("Return to World Founding Companions", systemImage: "arrow.uturn.backward")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity, minHeight: 44)
                                        .background(accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .foregroundStyle(textAccent)
                                }
                                .buttonStyle(SanctuaryInteractiveButtonStyle())
                                .accessibilityIdentifier("specimen.followWorldAutoButton")
                            }
                        }
                        .padding(14)
                        .background(noteSurface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                        Text("Naturalist Field Notes")
                            .font(.system(.headline, design: .serif, weight: .bold))

                        ForEach(animal.facts) { note in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(note.category.label)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(textAccent)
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
                            Text("Sanctuary Invitation Goal")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(textAccent)
                            Text(animal.unlockGoal.description)
                                .font(.headline)
                            ProgressView(value: Double(goalProgress.current), total: Double(max(1, goalProgress.target)))
                                .tint(textAccent)
                            Text("Progress: \(goalProgress.current) / \(goalProgress.target)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                            Text(animal.unlockGoal.sourceHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Habitat: \(animal.habitatTag)")
                                .font(.caption)
                                .foregroundStyle(.secondary)

                            Button {
                                onGoPlayGoal(animal.unlockGoal.destination)
                            } label: {
                                Label(animal.unlockGoal.destination.buttonTitle, systemImage: "play.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .background(buttonFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(SanctuaryInteractiveButtonStyle())
                            .padding(.top, 4)
                            .accessibilityIdentifier("specimen.goPlayButton")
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
            Text(title)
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
