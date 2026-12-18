import SwiftUI
import TwinTrailsEngine

private func formattedSaveDate(_ save: SavedGameSummary) -> String {
    save.savedAt.formatted(date: .abbreviated, time: .shortened)
}

/// One named save in a list: its title, when it was saved, and match snapshot info.
private struct SaveSlotRow: View {
    let save: SavedGameSummary
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(save.name)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(1)
            HStack(spacing: 6) {
                Text(formattedSaveDate(save))
                Text("·")
                Text("Turn \(save.turnNumber)")
                Text("·")
                Text("\(save.purpleName) \(save.purpleVP) – \(save.greenVP) \(save.greenName)")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isHovered ? Color.accentColor.opacity(0.10) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }
}

/// Names and keeps a copy of the current game (up to 5 named slots).
/// When all 5 slots are used, the player must click one to replace it or delete one to make room.
public struct SaveGameSheet: View {
    let viewModel: GameSessionViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var saves: [SavedGameSummary]
    @State private var replacing: SavedGameSummary?
    @State private var deleting: SavedGameSummary?
    @State private var problem: String?

    public init(viewModel: GameSessionViewModel) {
        self.viewModel = viewModel
        self._name = State(initialValue: viewModel.suggestedSaveName)
        self._saves = State(initialValue: viewModel.savedGames())
    }

    private var isFull: Bool { saves.count >= SaveLimit.maxSaves }
    private var nameIsBlank: Bool { SaveLimit.clipped(name).isEmpty }

    private func save(replacing target: UUID? = nil) {
        do {
            try viewModel.saveGame(named: name, replacing: target)
            dismiss()
        } catch {
            problem = "That game could not be saved. \(error.localizedDescription)"
        }
    }

    private func delete(_ save: SavedGameSummary) {
        do {
            try viewModel.deleteSavedGame(id: save.id)
            saves = viewModel.savedGames()
            problem = nil
        } catch {
            problem = "\"\(save.name)\" could not be deleted. \(error.localizedDescription)"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Save Game")
                    .font(.title2.bold())
                Spacer()
                Text("\(saves.count) / \(SaveLimit.maxSaves)")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
                .onChange(of: name) { _, typed in
                    if typed.count > SaveLimit.maxNameLength {
                        name = String(typed.prefix(SaveLimit.maxNameLength))
                    }
                }

            if let problem {
                Text(problem)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !saves.isEmpty {
                Text(
                    isFull
                        ? "All \(SaveLimit.maxSaves) saves are used. Click one to replace it, or delete one to make room."
                        : "Click a save to replace it."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: 0) {
                    ForEach(Array(saves.enumerated()), id: \.element.id) { index, save in
                        HStack(spacing: 6) {
                            Button {
                                replacing = save
                            } label: {
                                SaveSlotRow(save: save)
                            }
                            .buttonStyle(.plain)
                            .disabled(nameIsBlank)

                            Button {
                                deleting = save
                            } label: {
                                Image(systemName: "trash")
                                    .frame(width: 30, height: 30)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.borderless)
                            .foregroundStyle(.red)
                            .padding(.trailing, 4)
                            .help("Delete \"\(save.name)\"")
                        }
                        if index < saves.count - 1 {
                            Divider()
                                .padding(.horizontal, 8)
                        }
                    }
                }
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.primary.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                )
            }

            HStack {
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button("Save") { save() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isFull || nameIsBlank)
            }
        }
        .padding(20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .alert(
            replacing.map { "Replace \"\($0.name)\"?" } ?? "",
            isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }),
            presenting: replacing
        ) { target in
            Button("Replace", role: .destructive) { save(replacing: target.id) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("The saved game will be overwritten.")
        }
        .alert(
            deleting.map { "Delete \"\($0.name)\"?" } ?? "",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { target in
            Button("Delete", role: .destructive) { delete(target) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This can't be undone.")
        }
    }
}

/// Lists the named saves. Clicking one confirms when a match is in progress, because loading replaces it.
public struct LoadGameSheet: View {
    let viewModel: GameSessionViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var saves: [SavedGameSummary]
    @State private var pendingLoad: SavedGameSummary?
    @State private var problem: String?

    public init(viewModel: GameSessionViewModel) {
        self.viewModel = viewModel
        self._saves = State(initialValue: viewModel.savedGames())
    }

    private func load(_ save: SavedGameSummary) {
        do {
            try viewModel.loadGame(id: save.id)
            dismiss()
        } catch {
            problem = "\"\(save.name)\" could not be loaded. \(error.localizedDescription)"
        }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Load Game")
                .font(.title2.bold())

            if let problem {
                Text(problem)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if saves.isEmpty {
                Text("No saved games yet.")
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(saves.enumerated()), id: \.element.id) { index, save in
                        Button {
                            if viewModel.state != nil {
                                pendingLoad = save
                            } else {
                                load(save)
                            }
                        } label: {
                            SaveSlotRow(save: save)
                        }
                        .buttonStyle(.plain)
                        if index < saves.count - 1 {
                            Divider()
                                .padding(.horizontal, 8)
                        }
                    }
                }
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.primary.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.primary.opacity(0.10), lineWidth: 1)
                )
            }

            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .alert(
            pendingLoad.map { "Load \"\($0.name)\"?" } ?? "",
            isPresented: Binding(get: { pendingLoad != nil }, set: { if !$0 { pendingLoad = nil } }),
            presenting: pendingLoad
        ) { save in
            Button("Load") { load(save) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This replaces the game you're playing.")
        }
    }
}
