import CoreImage
import Photos
import PhotosUI
import SwiftUI
import UIKit

struct ShareImageItem: Identifiable {
    let id = UUID()
    let url: URL
}

@MainActor
final class EditorViewModel: ObservableObject {
    @Published var selectedItem: PhotosPickerItem?
    @Published var originalImage: UIImage?
    @Published var previewImage: UIImage?
    @Published var settings = AdjustmentSettings.neutral
    @Published var isRendering = false
    @Published var status = EditorStatus.choose
    @Published var shareItem: ShareImageItem?

    private let processor = ImageProcessor()
    private var sourceImage: CIImage?
    private var renderTask: Task<Void, Never>?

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
                settings = .neutral
                previewImage = processor.render(ciImage, settings: settings, maxDimension: 1800)
                status = .ready
                isRendering = false
            } catch {
                status = .error(error.localizedDescription)
                isRendering = false
            }
        }
    }

    func loadSharedImage(from url: URL) {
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
                originalImage = uiImage
                sourceImage = ciImage
                settings = .neutral
                previewImage = processor.render(ciImage, settings: settings, maxDimension: 1800)
                status = .ready
            } catch {
                status = .error(error.localizedDescription)
            }

            isRendering = false
        }
    }

    func schedulePreviewRender() {
        guard let sourceImage else { return }
        renderTask?.cancel()

        let settings = settings
        renderTask = Task {
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }

            await MainActor.run {
                isRendering = true
                status = .renderingPreview
            }

            let image = processor.render(sourceImage, settings: settings, maxDimension: 1800)

            guard !Task.isCancelled else { return }
            await MainActor.run {
                previewImage = image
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

    func saveFullResolution() {
        guard let sourceImage else { return }

        isRendering = true
        status = .renderingFullResolution

        Task {
            guard let image = processor.render(sourceImage, settings: settings) else {
                status = .exportFailed
                isRendering = false
                return
            }

            do {
                try await saveToPhotoLibrary(image)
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
            guard let image = processor.render(sourceImage, settings: settings),
                  let data = image.jpegData(compressionQuality: 0.95) else {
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

    private func saveToPhotoLibrary(_ image: UIImage) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if status == .notDetermined {
            _ = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }

        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAsset(from: image)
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
        case .halationRange: settings.halationRange
        case .halationSmoothness: settings.halationSmoothness
        case .halationBlur: settings.halationBlur
        case .halationStrength: settings.halationStrength
        case .halationColor: settings.halationColor
        case .halationDarkProtection: settings.halationDarkProtection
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
        case .halationRange: settings.halationRange = value
        case .halationSmoothness: settings.halationSmoothness = value
        case .halationBlur: settings.halationBlur = value
        case .halationStrength: settings.halationStrength = value
        case .halationColor: settings.halationColor = value
        case .halationDarkProtection: settings.halationDarkProtection = value
        }
    }
}
