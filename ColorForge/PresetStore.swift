import Foundation

struct SavedPreset: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var settings: AdjustmentSettings
}

@MainActor
final class PresetStore: ObservableObject {
    @Published private(set) var presets: [SavedPreset] = []

    private let key = "ColorForgeSavedPresets"

    init() {
        load()
    }

    func save(name: String, settings: AdjustmentSettings) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let presetName = trimmed.isEmpty ? "Preset \(presets.count + 1)" : trimmed
        presets.insert(SavedPreset(name: presetName, settings: settings), at: 0)
        persist()
    }

    func delete(_ preset: SavedPreset) {
        presets.removeAll { $0.id == preset.id }
        persist()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([SavedPreset].self, from: data) else {
            presets = []
            return
        }
        presets = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(presets) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }
}
