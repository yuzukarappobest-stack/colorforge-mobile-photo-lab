import CoreImage
import ImageIO
import Photos
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

struct ShareImageItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct EditablePhoto: Identifiable {
    let id = UUID()
    var originalImage: UIImage
    var previewImage: UIImage?
    var sourceImage: CIImage
    var metadata: [String: Any]?
    var settings: AdjustmentSettings = .neutral
}

@MainActor
final class EditorViewModel: ObservableObject {
    @Published var selectedItem: PhotosPickerItem?
    @Published var selectedItems: [PhotosPickerItem] = []
    @Published var originalImage: UIImage?
    @Published var previewImage: UIImage?
    @Published var settings = AdjustmentSettings.neutral
    @Published var isRendering = false
    @Published var status = EditorStatus.choose
    @Published var shareItem: ShareImageItem?
    @Published var lutStore = LUTStore()
    @Published var photos: [EditablePhoto] = []
    @Published var selectedPhotoID: EditablePhoto.ID?

    private let processor = ImageProcessor()
    private var sourceImage: CIImage?
    private var sourceMetadata: [String: Any]?
    private var renderTask: Task<Void, Never>?

    var canApplyCurrentSettingsToBatch: Bool {
        photos.count > 1 && selectedPhotoID != nil
    }

    var hasLoadedPhotos: Bool {
        !photos.isEmpty
    }

    func loadSelectedImage() {
        guard let selectedItem else { return }

        renderTask?.cancel()
        isRendering = true
        status = .loading

        Task {
            do {
                guard let data = try await selectedItem.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: data),
                      let ciImage = CIImage(image: uiImage) else {
                    status = .loadFailed
                    isRendering = false
                    return
                }

                originalImage = uiImage
                sourceImage = ciImage
                sourceMetadata = Self.metadata(from: data)
                settings = .neutral
                previewImage = processor.render(ciImage, settings: settings, luts: lutStore.luts)
                status = .ready
                isRendering = false
            } catch {
                status = .error(error.localizedDescription)
                isRendering = false
            }
        }
    }

    func loadSelectedImages() {
        guard !selectedItems.isEmpty else { return }

        renderTask?.cancel()
        isRendering = true
        status = .loading

        let items = selectedItems
        Task {
            var loadedPhotos: [EditablePhoto] = []

            for item in items {
                guard let data = try? await item.loadTransferable(type: Data.self),
                      let uiImage = UIImage(data: data),
                      let ciImage = CIImage(image: uiImage) else {
                    continue
                }

                let preview = processor.render(ciImage, settings: .neutral, luts: lutStore.luts)
                loadedPhotos.append(
                    EditablePhoto(
                        originalImage: uiImage,
                        previewImage: preview,
                        sourceImage: ciImage,
                        metadata: Self.metadata(from: data),
                        settings: .neutral
                    )
                )
            }

            guard !loadedPhotos.isEmpty else {
                status = .loadFailed
                isRendering = false
                return
            }

            photos = loadedPhotos
            selectPhoto(loadedPhotos[0].id)
            status = .ready
            isRendering = false
        }
    }

    func loadSharedImage(from url: URL) {
        if url.scheme == "colorforge" {
            loadPasteboardImage(from: url)
            return
        }

        renderTask?.cancel()
        isRendering = true
        status = .loading

        Task {
            let didAccess = url.startAccessingSecurityScopedResource()
            defer {
                if didAccess {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                guard let uiImage = UIImage(data: data),
                      let ciImage = CIImage(image: uiImage) else {
                    status = .loadFailed
                    isRendering = false
                    return
                }

                selectedItem = nil
                selectedItems = []
                setSinglePhoto(uiImage: uiImage, ciImage: ciImage, metadata: Self.metadata(from: data))
                status = .ready
            } catch {
                status = .error(error.localizedDescription)
            }

            isRendering = false
        }
    }

    private func loadPasteboardImage(from url: URL) {
        renderTask?.cancel()
        isRendering = true
        status = .loading

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let pasteboardName = components?.queryItems?.first(where: { $0.name == "pasteboard" })?.value
        let allowGeneralFallback = components?.queryItems?.contains(where: { $0.name == "fallback" && $0.value == "general" }) == true

        Task {
            let namedPasteboard: UIPasteboard?
            if let pasteboardName {
                namedPasteboard = UIPasteboard(name: UIPasteboard.Name(pasteboardName), create: false)
            } else {
                namedPasteboard = nil
            }

            guard let data = imageData(from: namedPasteboard) ?? (allowGeneralFallback ? imageData(from: .general) : nil) else {
                status = .loadFailed
                isRendering = false
                return
            }

            guard let uiImage = UIImage(data: data),
                  let ciImage = CIImage(image: uiImage) else {
                status = .loadFailed
                isRendering = false
                return
            }

            selectedItem = nil
            selectedItems = []
            setSinglePhoto(uiImage: uiImage, ciImage: ciImage, metadata: Self.metadata(from: data))
            status = .ready
            isRendering = false
        }
    }

    private func imageData(from pasteboard: UIPasteboard?) -> Data? {
        guard let pasteboard else { return nil }
        let typeIdentifiers = ["public.image", "public.jpeg", "public.png", "public.heic", "public.heif", "public.data"]
        if let data = typeIdentifiers.compactMap({ pasteboard.data(forPasteboardType: $0) }).first {
            return data
        }
        return pasteboard.image?.jpegData(compressionQuality: 0.98)
    }

    func selectPhoto(_ id: EditablePhoto.ID) {
        guard let photo = photos.first(where: { $0.id == id }) else { return }
        renderTask?.cancel()
        selectedPhotoID = id
        originalImage = photo.originalImage
        previewImage = photo.previewImage
        sourceImage = photo.sourceImage
        sourceMetadata = photo.metadata
        settings = photo.settings
        status = .ready
    }

    private func setSinglePhoto(uiImage: UIImage, ciImage: CIImage, metadata: [String: Any]?) {
        let preview = processor.render(ciImage, settings: .neutral, luts: lutStore.luts)
        let photo = EditablePhoto(
            originalImage: uiImage,
            previewImage: preview,
            sourceImage: ciImage,
            metadata: metadata,
            settings: .neutral
        )
        photos = [photo]
        selectedPhotoID = photo.id
        originalImage = uiImage
        sourceImage = ciImage
        sourceMetadata = metadata
        settings = .neutral
        previewImage = preview
    }

    func schedulePreviewRender() {
        guard let sourceImage, let selectedPhotoID else { return }
        renderTask?.cancel()

        let settings = settings
        if let index = photos.firstIndex(where: { $0.id == selectedPhotoID }) {
            photos[index].settings = settings
        }
        renderTask = Task {
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }

            await MainActor.run {
                isRendering = true
                status = .renderingPreview
            }

            let image = processor.render(sourceImage, settings: settings, luts: lutStore.luts)

            guard !Task.isCancelled else { return }
            await MainActor.run {
                previewImage = image
                if let index = photos.firstIndex(where: { $0.id == selectedPhotoID }) {
                    photos[index].settings = settings
                    photos[index].previewImage = image
                }
                isRendering = false
                status = image == nil ? .previewFailed : .ready
            }
        }
    }

    func reset() {
        settings = .neutral
        schedulePreviewRender()
    }

    func applyPreset(_ presetSettings: AdjustmentSettings) {
        settings = presetSettings
        schedulePreviewRender()
    }

    func applyCurrentSettingsToOtherPhotos() {
        guard let selectedPhotoID else { return }
        let currentSettings = settings

        for index in photos.indices where photos[index].id != selectedPhotoID {
            photos[index].settings = currentSettings
            photos[index].previewImage = processor.render(
                photos[index].sourceImage,
                settings: currentSettings,
                luts: lutStore.luts,
                maxDimension: 900
            )
        }

        status = .ready
    }

    func resetLoadedPhotos() {
        renderTask?.cancel()
        selectedItem = nil
        selectedItems = []
        photos = []
        selectedPhotoID = nil
        originalImage = nil
        previewImage = nil
        sourceImage = nil
        sourceMetadata = nil
        settings = .neutral
        status = .choose
        isRendering = false
    }

    func saveFullResolution() {
        guard let sourceImage else { return }

        isRendering = true
        status = .renderingFullResolution

        Task {
            guard let image = processor.render(sourceImage, settings: settings, luts: lutStore.luts) else {
                status = .exportFailed
                isRendering = false
                return
            }

            do {
                try await saveToPhotoLibrary(image, metadata: sourceMetadata)
                status = .saved
            } catch {
                status = .error(error.localizedDescription)
            }

            isRendering = false
        }
    }

    func saveAllFullResolution() {
        guard !photos.isEmpty else { return }

        renderTask?.cancel()
        isRendering = true
        status = .renderingFullResolution

        let photosToExport = photos
        Task {
            do {
                for photo in photosToExport {
                    guard let image = processor.render(photo.sourceImage, settings: photo.settings, luts: lutStore.luts) else {
                        status = .exportFailed
                        isRendering = false
                        return
                    }
                    try await saveToPhotoLibrary(image, metadata: photo.metadata)
                }
                status = .saved
            } catch {
                status = .error(error.localizedDescription)
            }

            isRendering = false
        }
    }

    func prepareShareImage() {
        guard let sourceImage else { return }

        isRendering = true
        status = .preparingShare

        Task {
            guard let image = processor.render(sourceImage, settings: settings, luts: lutStore.luts),
                  let data = jpegData(from: image, metadata: sourceMetadata, compressionQuality: 0.95) else {
                status = .exportFailed
                isRendering = false
                return
            }

            do {
                let url = FileManager.default.temporaryDirectory
                    .appendingPathComponent("ColorForge-\(UUID().uuidString)")
                    .appendingPathExtension("jpg")
                try data.write(to: url, options: .atomic)
                shareItem = ShareImageItem(url: url)
                status = .ready
            } catch {
                status = .error(error.localizedDescription)
            }

            isRendering = false
        }
    }

    private func saveToPhotoLibrary(_ image: UIImage, metadata: [String: Any]?) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            _ = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }

        guard let data = jpegData(from: image, metadata: metadata, compressionQuality: 0.95) else {
            throw ExportError.jpegEncodingFailed
        }

        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            let options = PHAssetResourceCreationOptions()
            options.uniformTypeIdentifier = UTType.jpeg.identifier
            request.addResource(with: .photo, data: data, options: options)
        }
    }

    private static func metadata(from data: Data) -> [String: Any]? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return nil
        }
        return properties
    }

    private func jpegData(from image: UIImage, metadata: [String: Any]?, compressionQuality: CGFloat) -> Data? {
        guard let cgImage = image.cgImage else { return image.jpegData(compressionQuality: compressionQuality) }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            return nil
        }

        let outputMetadata = normalizedMetadata(metadata, width: cgImage.width, height: cgImage.height)
        let options: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: compressionQuality
        ].merging(outputMetadata) { _, new in new }

        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    private func normalizedMetadata(_ metadata: [String: Any]?, width: Int, height: Int) -> [CFString: Any] {
        var output = metadata ?? [:]
        output[kCGImagePropertyOrientation as String] = 1
        output[kCGImagePropertyPixelWidth as String] = width
        output[kCGImagePropertyPixelHeight as String] = height

        var exif = output[kCGImagePropertyExifDictionary as String] as? [String: Any] ?? [:]
        exif[kCGImagePropertyExifPixelXDimension as String] = width
        exif[kCGImagePropertyExifPixelYDimension as String] = height
        output[kCGImagePropertyExifDictionary as String] = exif

        return Dictionary(uniqueKeysWithValues: output.map { key, value in (key as CFString, value) })
    }

    private enum ExportError: LocalizedError {
        case jpegEncodingFailed

        var errorDescription: String? {
            "JPEG書き出しに失敗しました。"
        }
    }

    func binding(for adjustment: AdjustmentID) -> Binding<Double> {
        Binding {
            self.value(for: adjustment)
        } set: { newValue in
            self.setValue(newValue, for: adjustment)
        }
    }

    private func value(for adjustment: AdjustmentID) -> Double {
        switch adjustment {
        case .exposure: settings.exposure
        case .brightness: settings.brightness
        case .contrast: settings.contrast
        case .saturation: settings.saturation
        case .vibrance: settings.vibrance
        case .temperature: settings.temperature
        case .tint: settings.tint
        case .density: settings.density
        case .blueYellow: settings.blueYellow
        case .greenPurple: settings.greenPurple
        case .saturationCompression: settings.saturationCompression
        case .toneShadows: settings.toneShadows
        case .toneDarks: settings.toneDarks
        case .toneLights: settings.toneLights
        case .toneHighlights: settings.toneHighlights
        case .redHue: settings.redHue
        case .redSat: settings.redSat
        case .redLum: settings.redLum
        case .orangeHue: settings.orangeHue
        case .orangeSat: settings.orangeSat
        case .orangeLum: settings.orangeLum
        case .yellowHue: settings.yellowHue
        case .yellowSat: settings.yellowSat
        case .yellowLum: settings.yellowLum
        case .greenHue: settings.greenHue
        case .greenSat: settings.greenSat
        case .greenLum: settings.greenLum
        case .aquaHue: settings.aquaHue
        case .aquaSat: settings.aquaSat
        case .aquaLum: settings.aquaLum
        case .blueHue: settings.blueHue
        case .blueSat: settings.blueSat
        case .blueLum: settings.blueLum
        case .purpleHue: settings.purpleHue
        case .purpleSat: settings.purpleSat
        case .purpleLum: settings.purpleLum
        case .magentaHue: settings.magentaHue
        case .magentaSat: settings.magentaSat
        case .magentaLum: settings.magentaLum
        case .sat1: settings.sat1
        case .temp1: settings.temp1
        case .tint1: settings.tint1
        case .sat2: settings.sat2
        case .temp2: settings.temp2
        case .tint2: settings.tint2
        case .sat3: settings.sat3
        case .temp3: settings.temp3
        case .tint3: settings.tint3
        case .sat4: settings.sat4
        case .temp4: settings.temp4
        case .tint4: settings.tint4
        case .sat5: settings.sat5
        case .temp5: settings.temp5
        case .tint5: settings.tint5
        case .shadowSat: settings.shadowSat
        case .shadowTemp: settings.shadowTemp
        case .shadowTint: settings.shadowTint
        case .midtoneSat: settings.midtoneSat
        case .midtoneTemp: settings.midtoneTemp
        case .midtoneTint: settings.midtoneTint
        case .highlightSat: settings.highlightSat
        case .highlightTemp: settings.highlightTemp
        case .highlightTint: settings.highlightTint
        case .ortonAmount: settings.ortonAmount
        case .ortonStrongAmount: settings.ortonStrongAmount
        case .ortonExposure: settings.ortonExposure
        case .halationRange: settings.halationRange
        case .halationSmoothness: settings.halationSmoothness
        case .halationBlur: settings.halationBlur
        case .halationStrength: settings.halationStrength
        case .halationColor: settings.halationColor
        case .halationDarkProtection: settings.halationDarkProtection
        case .heatHazeStrength: settings.heatHazeStrength
        case .heatHazeDetail: settings.heatHazeDetail
        case .filmResolutionBlur: settings.filmResolutionBlur
        case .filmResolutionSharpness: settings.filmResolutionSharpness
        case .noiseSize: settings.noiseSize
        case .extremeShadowNoise: settings.extremeShadowNoise
        case .shadowNoise: settings.shadowNoise
        case .midtoneNoise: settings.midtoneNoise
        case .highlightNoise: settings.highlightNoise
        case .betaStrongExposure: settings.betaStrongExposure
        case .betaNewDensity: settings.betaNewDensity
        case .betaNewDensityDarkProtection: settings.betaNewDensityDarkProtection
        case .betaLog: settings.betaLog
        case .betaWhiteToWhite: settings.betaWhiteToWhite
        case .betaWhiteToWhiteThreshold: settings.betaWhiteToWhiteThreshold
        case .betaRadialMaskExposure: settings.betaRadialMaskExposure
        case .betaRadialMaskSaturation: settings.betaRadialMaskSaturation
        case .betaRadialMaskX: settings.betaRadialMaskX
        case .betaRadialMaskY: settings.betaRadialMaskY
        case .betaRadialMaskRadius: settings.betaRadialMaskRadius
        case .betaRadialMaskFeather: settings.betaRadialMaskFeather
        }
    }

    private func setValue(_ value: Double, for adjustment: AdjustmentID) {
        switch adjustment {
        case .exposure: settings.exposure = value
        case .brightness: settings.brightness = value
        case .contrast: settings.contrast = value
        case .saturation: settings.saturation = value
        case .vibrance: settings.vibrance = value
        case .temperature: settings.temperature = value
        case .tint: settings.tint = value
        case .density: settings.density = value
        case .blueYellow: settings.blueYellow = value
        case .greenPurple: settings.greenPurple = value
        case .saturationCompression: settings.saturationCompression = value
        case .toneShadows: settings.toneShadows = value
        case .toneDarks: settings.toneDarks = value
        case .toneLights: settings.toneLights = value
        case .toneHighlights: settings.toneHighlights = value
        case .redHue: settings.redHue = value
        case .redSat: settings.redSat = value
        case .redLum: settings.redLum = value
        case .orangeHue: settings.orangeHue = value
        case .orangeSat: settings.orangeSat = value
        case .orangeLum: settings.orangeLum = value
        case .yellowHue: settings.yellowHue = value
        case .yellowSat: settings.yellowSat = value
        case .yellowLum: settings.yellowLum = value
        case .greenHue: settings.greenHue = value
        case .greenSat: settings.greenSat = value
        case .greenLum: settings.greenLum = value
        case .aquaHue: settings.aquaHue = value
        case .aquaSat: settings.aquaSat = value
        case .aquaLum: settings.aquaLum = value
        case .blueHue: settings.blueHue = value
        case .blueSat: settings.blueSat = value
        case .blueLum: settings.blueLum = value
        case .purpleHue: settings.purpleHue = value
        case .purpleSat: settings.purpleSat = value
        case .purpleLum: settings.purpleLum = value
        case .magentaHue: settings.magentaHue = value
        case .magentaSat: settings.magentaSat = value
        case .magentaLum: settings.magentaLum = value
        case .sat1: settings.sat1 = value
        case .temp1: settings.temp1 = value
        case .tint1: settings.tint1 = value
        case .sat2: settings.sat2 = value
        case .temp2: settings.temp2 = value
        case .tint2: settings.tint2 = value
        case .sat3: settings.sat3 = value
        case .temp3: settings.temp3 = value
        case .tint3: settings.tint3 = value
        case .sat4: settings.sat4 = value
        case .temp4: settings.temp4 = value
        case .tint4: settings.tint4 = value
        case .sat5: settings.sat5 = value
        case .temp5: settings.temp5 = value
        case .tint5: settings.tint5 = value
        case .shadowSat: settings.shadowSat = value
        case .shadowTemp: settings.shadowTemp = value
        case .shadowTint: settings.shadowTint = value
        case .midtoneSat: settings.midtoneSat = value
        case .midtoneTemp: settings.midtoneTemp = value
        case .midtoneTint: settings.midtoneTint = value
        case .highlightSat: settings.highlightSat = value
        case .highlightTemp: settings.highlightTemp = value
        case .highlightTint: settings.highlightTint = value
        case .ortonAmount: settings.ortonAmount = value
        case .ortonStrongAmount: settings.ortonStrongAmount = value
        case .ortonExposure: settings.ortonExposure = value
        case .halationRange: settings.halationRange = value
        case .halationSmoothness: settings.halationSmoothness = value
        case .halationBlur: settings.halationBlur = value
        case .halationStrength: settings.halationStrength = value
        case .halationColor: settings.halationColor = value
        case .halationDarkProtection: settings.halationDarkProtection = value
        case .heatHazeStrength: settings.heatHazeStrength = value
        case .heatHazeDetail: settings.heatHazeDetail = value
        case .filmResolutionBlur: settings.filmResolutionBlur = value
        case .filmResolutionSharpness: settings.filmResolutionSharpness = value
        case .noiseSize: settings.noiseSize = value
        case .extremeShadowNoise: settings.extremeShadowNoise = value
        case .shadowNoise: settings.shadowNoise = value
        case .midtoneNoise: settings.midtoneNoise = value
        case .highlightNoise: settings.highlightNoise = value
        case .betaStrongExposure: settings.betaStrongExposure = value
        case .betaNewDensity: settings.betaNewDensity = value
        case .betaNewDensityDarkProtection: settings.betaNewDensityDarkProtection = value
        case .betaLog: settings.betaLog = value
        case .betaWhiteToWhite: settings.betaWhiteToWhite = value
        case .betaWhiteToWhiteThreshold: settings.betaWhiteToWhiteThreshold = value
        case .betaRadialMaskExposure: settings.betaRadialMaskExposure = value
        case .betaRadialMaskSaturation: settings.betaRadialMaskSaturation = value
        case .betaRadialMaskX: settings.betaRadialMaskX = value
        case .betaRadialMaskY: settings.betaRadialMaskY = value
        case .betaRadialMaskRadius: settings.betaRadialMaskRadius = value
        case .betaRadialMaskFeather: settings.betaRadialMaskFeather = value
        }
    }

    func bindingForLUTAmount(at index: Int) -> Binding<Double> {
        Binding {
            guard self.settings.lutAmounts.indices.contains(index) else { return 0 }
            return self.settings.lutAmounts[index]
        } set: { newValue in
            self.ensureLUTAmountSlot(index)
            self.settings.lutAmounts[index] = newValue
        }
    }

    func lutAmount(at index: Int) -> Double {
        guard settings.lutAmounts.indices.contains(index) else { return 0 }
        return settings.lutAmounts[index]
    }

    func importLUT(from url: URL) {
        do {
            try lutStore.importLUT(from: url)
            ensureLUTAmountSlot(lutStore.luts.count - 1)
            objectWillChange.send()
            schedulePreviewRender()
        } catch {
            status = .error(error.localizedDescription)
        }
    }

    func deleteLUT(_ lut: StoredLUT) {
        guard let index = lutStore.luts.firstIndex(where: { $0.id == lut.id }) else { return }
        lutStore.delete(lut)
        objectWillChange.send()
        if settings.lutAmounts.indices.contains(index) {
            settings.lutAmounts.remove(at: index)
        }
        schedulePreviewRender()
    }

    private func ensureLUTAmountSlot(_ index: Int) {
        guard index >= 0, settings.lutAmounts.count <= index else { return }
        settings.lutAmounts.append(contentsOf: Array(repeating: 0, count: index - settings.lutAmounts.count + 1))
    }
}
