import SwiftUI
#if canImport(BubbleCore)
import BubbleCore
#endif

struct WorldSelectView: View {
    @ObservedObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme

    private let columns = [
        GridItem(.adaptive(minimum: 132), spacing: 12),
    ]

    var body: some View {
        VStack(spacing: 0) {
            // Top bar
            HStack {
                Button {
                    appState.screen = .home
                } label: {
                    Label("Home", systemImage: "chevron.left")
                        .font(.headline)
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Worlds & Stages")
                    .font(.headline)
                Spacer()
                Text("\(appState.progress.totalStars)/90 ★")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            // World picker
            Picker("World", selection: $appState.selectedWorld) {
                ForEach(WorldTheme.allCases, id: \.self) { world in
                    Text(world.title).tag(world)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.bottom, 10)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(appState.selectedWorld.title)
                            .font(.title2.bold())
                        Text(appState.selectedWorld.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 4)

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(StageCatalog.stages(in: appState.selectedWorld)) { stage in
                            stageCard(for: stage)
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func stageCard(for stage: StageDefinition) -> some View {
        let unlocked = appState.progress.isStageUnlocked(
            stage.id,
            unlockAll: appState.preferences.unlockAllStages
        )
        let record = appState.progress.stageRecords[stage.id]
        let accent = BubblePalette.worldAccent(for: stage.world)

        return Button {
            if unlocked {
                appState.startPuzzle(stageId: stage.id)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Stage \(stage.id)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(unlocked ? accent : .secondary)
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

                Spacer(minLength: 2)

                HStack {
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
                    if stage.layout.values.contains(.stone) {
                        Image(systemName: "shield.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Includes Stone blockers")
                    }
                }
            }
            .padding(14)
            .frame(minHeight: 108, alignment: .topLeading)
            .background(
                (colorScheme == .dark ? Color.white.opacity(unlocked ? 0.10 : 0.04) : Color.white.opacity(unlocked ? 0.88 : 0.48)),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(unlocked ? accent.opacity(0.28) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .accessibilityLabel("Stage \(stage.id): \(stage.name), \(unlocked ? "\(record?.stars ?? 0) stars" : "locked")")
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
