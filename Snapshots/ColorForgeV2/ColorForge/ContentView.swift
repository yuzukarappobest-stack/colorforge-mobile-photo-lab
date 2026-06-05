import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var viewModel = EditorViewModel()
    @StateObject private var presetStore = PresetStore()
    @AppStorage("appLanguage") private var languageCode = AppLanguage.japanese.rawValue
    @State private var showOriginal = false
    @State private var presetName = ""
    @State private var expandedSection: AdjustmentSection?
    @State private var isPresetsExpanded = false
    @State private var isPresetManagerPresented = false

    private var language: AppLanguage {
        AppLanguage(rawValue: languageCode) ?? .japanese
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 10) {
                    preview
                    HStack {
                        if viewModel.isRendering {
                            ProgressView()
                        }
                        Text(viewModel.status.text(language: language))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button {
                            showOriginal.toggle()
                        } label: {
                            Label(
                                showOriginal ? language.text(.after) : language.text(.before),
                                systemImage: showOriginal ? "wand.and.stars" : "eye"
                            )
                            .labelStyle(.titleAndIcon)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(viewModel.originalImage == nil)
                    }
                }
                .padding([.horizontal, .top])

                ScrollView {
                    controls
                        .padding()
                }
            }
            .navigationTitle("ColorForge")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    PhotosPicker(selection: $viewModel.selectedItem, matching: .images) {
                        Label(language.text(.importPhoto), systemImage: "photo.badge.plus")
                    }

                    Button {
                        viewModel.saveFullResolution()
                    } label: {
                        Label(language.text(.save), systemImage: "square.and.arrow.down")
                    }
                    .disabled(viewModel.previewImage == nil || viewModel.isRendering)

                    Button {
                        viewModel.prepareShareImage()
                    } label: {
                        Label(language.text(.share), systemImage: "square.and.arrow.up")
                    }
                    .disabled(viewModel.previewImage == nil || viewModel.isRendering)
                }
            }
        }
        .onChange(of: viewModel.selectedItem) {
            viewModel.loadSelectedImage()
        }
        .onChange(of: viewModel.settings) {
            viewModel.schedulePreviewRender()
        }
        .onOpenURL { url in
            viewModel.loadSharedImage(from: url)
        }
        .sheet(isPresented: $isPresetManagerPresented) {
            PresetManagerView(
                presetStore: presetStore,
                language: language
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $viewModel.shareItem) { item in
            ShareSheet(activityItems: [item.url])
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            VStack(spacing: 8) {
                Picker(language.text(.language), selection: $languageCode) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName).tag(option.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                PhotosPicker(selection: $viewModel.selectedItem, matching: .images) {
                    Label(language.text(.choosePhoto), systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    viewModel.reset()
                } label: {
                    Label(language.text(.resetAdjustments), systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(viewModel.previewImage == nil)
            }

            presetsPanel

            ForEach(AdjustmentSection.allCases) { section in
                adjustmentPanel(section)
            }
        }
    }

    private var presetsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isPresetsExpanded.toggle()
                }
            } label: {
                HStack {
                    Text(language.text(.presets))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: isPresetsExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isPresetsExpanded {
                HStack {
                    TextField(language.text(.presetName), text: $presetName)
                        .textFieldStyle(.roundedBorder)

                    Button {
                        presetStore.save(name: presetName, settings: viewModel.settings)
                        presetName = ""
                    } label: {
                        Label(language.text(.savePreset), systemImage: "plus")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.bordered)
                }

                ForEach(presetStore.presets) { preset in
                    HStack {
                        Text(preset.name)
                            .font(.caption)
                            .lineLimit(1)
                        Spacer()
                        Button(language.text(.apply)) {
                            viewModel.applyPreset(preset.settings)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                }

                Button {
                    isPresetManagerPresented = true
                } label: {
                    Label(language.text(.managePresets), systemImage: "slider.horizontal.3")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(presetStore.presets.isEmpty)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private func adjustmentPanel(_ section: AdjustmentSection) -> some View {
        let isExpanded = expandedSection == section

        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    expandedSection = isExpanded ? nil : section
                }
            } label: {
                HStack {
                    Text(section.title(language: language))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                ForEach(section.controls) { control in
                    SliderRow(
                        title: control.id.title(language: language),
                        value: viewModel.binding(for: control.id),
                        range: control.range,
                        neutral: control.neutral,
                        format: control.format
                    )
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var preview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color(.secondarySystemBackground))

            if let previewImage = viewModel.previewImage {
                Image(uiImage: showOriginal ? (viewModel.originalImage ?? previewImage) : previewImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "camera.filters")
                        .font(.system(size: 44))
                        .foregroundStyle(.secondary)
                    Text(language.text(.noImage))
                        .font(.headline)
                    Text(language.text(.chooseToStart))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                .padding()
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(4 / 3, contentMode: .fit)
        .frame(maxHeight: 320)
        .overlay(alignment: .bottomTrailing) {
            if viewModel.isRendering {
                ProgressView()
                    .padding(10)
                    .background(.regularMaterial)
                    .clipShape(Circle())
                    .padding(10)
            }
        }
    }
}

private struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct PresetManagerView: View {
    @ObservedObject var presetStore: PresetStore
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if presetStore.presets.isEmpty {
                    Text(language.text(.noPresetsSaved))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(presetStore.presets) { preset in
                        HStack {
                            Text(preset.name)
                                .lineLimit(1)
                            Spacer()
                            Button(role: .destructive) {
                                presetStore.delete(preset)
                            } label: {
                                Label(language.text(.delete), systemImage: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
            .navigationTitle(language.text(.presetManagement))
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.done)) {
                        dismiss()
                    }
                }
            }
        }
    }
}

private struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let neutral: Double
    let format: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title)
                    .font(.caption)
                Spacer()
                Text(String(format: format, value))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Slider(value: $value, in: range)
                    .controlSize(.small)

                Button {
                    value = neutral
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .font(.caption)
                }
                .buttonStyle(.borderless)
                .disabled(abs(value - neutral) < 0.0001)
                .accessibilityLabel("Reset \(title)")
            }
        }
        .padding(.vertical, 2)
    }
}
