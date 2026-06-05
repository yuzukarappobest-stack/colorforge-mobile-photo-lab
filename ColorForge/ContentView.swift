import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ContentView: View {
    @StateObject private var viewModel: EditorViewModel
    @StateObject private var presetStore = PresetStore()
    @AppStorage("appLanguage") private var languageCode = AppLanguage.japanese.rawValue
    @State private var showOriginal = false
    @State private var presetName = ""
    @State private var expandedSection: AdjustmentSection?
    @State private var isPresetsExpanded = false
    @State private var isPresetManagerPresented = false
    @State private var isLUTExpanded = false
    @State private var isLUTImporterPresented = false
    @State private var isLUTManagerPresented = false
    @State private var isPreviewZoomPresented = false

    private var language: AppLanguage {
        AppLanguage(rawValue: languageCode) ?? .japanese
    }

    init(viewModel: EditorViewModel) {
        _viewModel = StateObject(wrappedValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                VStack(spacing: 10) {
                    preview
                    photoStrip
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
                    PhotosPicker(selection: $viewModel.selectedItems, matching: .images) {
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
        .onChange(of: viewModel.selectedItems) {
            viewModel.loadSelectedImages()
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
        .sheet(isPresented: $isLUTManagerPresented) {
            LUTManagerView(
                viewModel: viewModel,
                language: language
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $viewModel.shareItem) { item in
            ShareSheet(activityItems: [item.url])
        }
        .fullScreenCover(isPresented: $isPreviewZoomPresented) {
            if let image = displayedPreviewImage {
                ZoomPreviewView(image: image)
            }
        }
        .fileImporter(isPresented: $isLUTImporterPresented, allowedContentTypes: [UTType(filenameExtension: "cube") ?? .data, .data]) { result in
            if case .success(let url) = result {
                viewModel.importLUT(from: url)
            }
        }
    }

    private var displayedPreviewImage: UIImage? {
        guard let previewImage = viewModel.previewImage else { return nil }
        return showOriginal ? (viewModel.originalImage ?? previewImage) : previewImage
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

                PhotosPicker(selection: $viewModel.selectedItems, matching: .images) {
                    Label(language.text(.choosePhoto), systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    viewModel.applyCurrentSettingsToOtherPhotos()
                } label: {
                    Label(batchApplyTitle, systemImage: "square.on.square")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(!viewModel.canApplyCurrentSettingsToBatch || viewModel.isRendering)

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

            lutPanel

            batchPhotoActions
        }
    }

    private var batchPhotoActions: some View {
        VStack(spacing: 8) {
            Button {
                viewModel.saveAllFullResolution()
            } label: {
                Label(batchExportTitle, systemImage: "square.and.arrow.down.on.square")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.hasLoadedPhotos || viewModel.isRendering)

            Button(role: .destructive) {
                viewModel.resetLoadedPhotos()
            } label: {
                Label(resetLoadedPhotosTitle, systemImage: "trash")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(!viewModel.hasLoadedPhotos || viewModel.isRendering)
        }
    }

    private var lutPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isLUTExpanded.toggle()
                }
            } label: {
                HStack {
                    Text(language.text(.lut))
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: isLUTExpanded ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isLUTExpanded {
                Button {
                    isLUTImporterPresented = true
                } label: {
                    Label(language.text(.importLUT), systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)

                if viewModel.lutStore.luts.isEmpty {
                    Text(language.text(.noLUTsSaved))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(viewModel.lutStore.luts.enumerated()), id: \.element.id) { index, lut in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(lut.name)
                                .font(.caption)
                                .lineLimit(1)

                            HStack(spacing: 8) {
                                Slider(value: viewModel.bindingForLUTAmount(at: index), in: 0...1)
                                    .controlSize(.small)
                                Text(String(format: "%.2f", viewModel.lutAmount(at: index)))
                                    .font(.caption.monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44, alignment: .trailing)
                            }
                        }
                    }

                    Button {
                        isLUTManagerPresented = true
                    } label: {
                        Label(language.text(.managePresets), systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 8))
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

            if let previewImage = displayedPreviewImage {
                Image(uiImage: previewImage)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .contentShape(Rectangle())
                    .onTapGesture {
                        isPreviewZoomPresented = true
                    }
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

    private var photoStrip: some View {
        Group {
            if !viewModel.photos.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(viewModel.photos.enumerated()), id: \.element.id) { index, photo in
                            Button {
                                viewModel.selectPhoto(photo.id)
                            } label: {
                                ZStack(alignment: .bottomTrailing) {
                                    Image(uiImage: photo.previewImage ?? photo.originalImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 7))
                                        .overlay {
                                            RoundedRectangle(cornerRadius: 7)
                                                .stroke(
                                                    photo.id == viewModel.selectedPhotoID ? Color.accentColor : Color.clear,
                                                    lineWidth: 3
                                                )
                                        }

                                    Text("\(index + 1)")
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 5)
                                        .padding(.vertical, 2)
                                        .background(.black.opacity(0.55))
                                        .clipShape(Capsule())
                                        .padding(4)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .frame(height: 70)
            }
        }
    }

    private var batchApplyTitle: String {
        language == .japanese ? "現在の編集を他の写真へ適用" : "Apply Current Edit to Other Photos"
    }

    private var batchExportTitle: String {
        language == .japanese ? "読み込んだ写真を一括書き出し" : "Export All Loaded Photos"
    }

    private var resetLoadedPhotosTitle: String {
        language == .japanese ? "読み込んだ写真をリセット" : "Reset Loaded Photos"
    }
}

private struct ZoomPreviewView: View {
    let image: UIImage
    @Environment(\.dismiss) private var dismiss
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.ignoresSafeArea()

            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .scaleEffect(scale)
                .offset(offset)
                .gesture(
                    MagnificationGesture()
                        .onChanged { value in
                            scale = min(max(lastScale * value, 1), 10)
                            if scale <= 1 {
                                offset = .zero
                                lastOffset = .zero
                            }
                        }
                        .onEnded { _ in
                            lastScale = scale
                        }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            guard scale > 1 else { return }
                            offset = CGSize(
                                width: lastOffset.width + value.translation.width,
                                height: lastOffset.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            lastOffset = offset
                        }
                )
                .onTapGesture(count: 2) {
                    if scale > 1 {
                        scale = 1
                        lastScale = 1
                        offset = .zero
                        lastOffset = .zero
                    } else {
                        scale = 2.5
                        lastScale = 2.5
                    }
                }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .padding(12)
                    .background(.regularMaterial)
                    .clipShape(Circle())
            }
            .padding()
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

private struct LUTManagerView: View {
    @ObservedObject var viewModel: EditorViewModel
    let language: AppLanguage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if viewModel.lutStore.luts.isEmpty {
                    Text(language.text(.noLUTsSaved))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.lutStore.luts) { lut in
                        HStack {
                            Text(lut.name)
                                .lineLimit(1)
                            Spacer()
                            Button(role: .destructive) {
                                viewModel.deleteLUT(lut)
                            } label: {
                                Label(language.text(.delete), systemImage: "trash")
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
                    }
                }
            }
            .navigationTitle(language.text(.lutManagement))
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
