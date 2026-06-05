import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case japanese = "ja"
    case english = "en"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .japanese: return "日本語"
        case .english: return "English"
        }
    }

    func text(_ key: TextKey) -> String {
        switch (self, key) {
        case (.japanese, .importPhoto): return "読み込み"
        case (.english, .importPhoto): return "Import"
        case (.japanese, .save): return "保存"
        case (.english, .save): return "Save"
        case (.japanese, .share): return "共有"
        case (.english, .share): return "Share"
        case (.japanese, .choosePhoto): return "写真を選ぶ"
        case (.english, .choosePhoto): return "Choose Photo"
        case (.japanese, .resetAdjustments): return "調整をリセット"
        case (.english, .resetAdjustments): return "Reset Adjustments"
        case (.japanese, .noImage): return "画像なし"
        case (.english, .noImage): return "No Image"
        case (.japanese, .chooseToStart): return "写真を選んで編集を始めます。"
        case (.english, .chooseToStart): return "Choose a photo to start editing."
        case (.japanese, .language): return "言語"
        case (.english, .language): return "Language"
        case (.japanese, .before): return "補正前"
        case (.english, .before): return "Before"
        case (.japanese, .after): return "補正後"
        case (.english, .after): return "After"
        case (.japanese, .presets): return "プリセット"
        case (.english, .presets): return "Presets"
        case (.japanese, .presetName): return "プリセット名"
        case (.english, .presetName): return "Preset name"
        case (.japanese, .savePreset): return "プリセット保存"
        case (.english, .savePreset): return "Save Preset"
        case (.japanese, .apply): return "適用"
        case (.english, .apply): return "Apply"
        case (.japanese, .delete): return "削除"
        case (.english, .delete): return "Delete"
        case (.japanese, .managePresets): return "管理"
        case (.english, .managePresets): return "Manage"
        case (.japanese, .presetManagement): return "プリセット管理"
        case (.english, .presetManagement): return "Preset Management"
        case (.japanese, .done): return "完了"
        case (.english, .done): return "Done"
        case (.japanese, .noPresetsSaved): return "保存済みプリセットはありません。"
        case (.english, .noPresetsSaved): return "No saved presets."
        case (.japanese, .lut): return "LUT"
        case (.english, .lut): return "LUT"
        case (.japanese, .importLUT): return "LUT読み込み"
        case (.english, .importLUT): return "Import LUT"
        case (.japanese, .noLUTsSaved): return "読み込み済みLUTはありません。"
        case (.english, .noLUTsSaved): return "No imported LUTs."
        case (.japanese, .lutManagement): return "LUT管理"
        case (.english, .lutManagement): return "LUT Management"
        }
    }
}

enum TextKey {
    case importPhoto
    case save
    case share
    case choosePhoto
    case resetAdjustments
    case noImage
    case chooseToStart
    case language
    case before
    case after
    case presets
    case presetName
    case savePreset
    case apply
    case delete
    case managePresets
    case presetManagement
    case done
    case noPresetsSaved
    case lut
    case importLUT
    case noLUTsSaved
    case lutManagement
}

enum EditorStatus: Equatable {
    case choose
    case loading
    case ready
    case loadFailed
    case renderingPreview
    case previewFailed
    case renderingFullResolution
    case preparingShare
    case exportFailed
    case saved
    case error(String)

    func text(language: AppLanguage) -> String {
        switch (language, self) {
        case (.japanese, .choose): return "写真を選んでください。"
        case (.english, .choose): return "Choose an image to begin."
        case (.japanese, .loading): return "画像を読み込み中..."
        case (.english, .loading): return "Loading image..."
        case (.japanese, .ready): return "準備完了"
        case (.english, .ready): return "Ready"
        case (.japanese, .loadFailed): return "この画像を読み込めませんでした。"
        case (.english, .loadFailed): return "This image could not be loaded."
        case (.japanese, .renderingPreview): return "プレビューを生成中..."
        case (.english, .renderingPreview): return "Rendering preview..."
        case (.japanese, .previewFailed): return "プレビュー生成に失敗しました。"
        case (.english, .previewFailed): return "Preview render failed."
        case (.japanese, .renderingFullResolution): return "フル解像度で書き出し中..."
        case (.english, .renderingFullResolution): return "Rendering full resolution..."
        case (.japanese, .preparingShare): return "共有用に書き出し中..."
        case (.english, .preparingShare): return "Preparing share image..."
        case (.japanese, .exportFailed): return "書き出しに失敗しました。"
        case (.english, .exportFailed): return "Export render failed."
        case (.japanese, .saved): return "写真アプリに保存しました。"
        case (.english, .saved): return "Saved to Photos."
        case (_, .error(let message)): return message
        }
    }
}
