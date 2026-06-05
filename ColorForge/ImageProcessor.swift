import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

final class ImageProcessor {
    private let lutColorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var lutCache: [UUID: ParsedLUT] = [:]

    func render(_ source: CIImage, settings: AdjustmentSettings, luts: [StoredLUT] = [], maxDimension: CGFloat? = nil) -> UIImage? {
        var image = resized(source, maxDimension: maxDimension)
        let extent = image.extent

        image = applyBasic(to: image, settings: settings)
        if abs(settings.betaStrongExposure) > 0.001 {
            image = applyExposure(to: image, ev: settings.betaStrongExposure * 2)
        }
        image = applyTemperature(to: image, settings: settings)

        if abs(settings.density) > 0.001 || abs(settings.blueYellow) > 0.001 || abs(settings.greenPurple) > 0.001 {
            image = applyColorDensityAndBalance(to: image, settings: settings)
        }

        if settings.hasSelectiveColorAdjustments {
            image = applySelectiveColor(to: image, settings: settings)
        }

        if settings.saturationCompression > 0.001 {
            image = applySaturationCompression(to: image, amount: settings.saturationCompression)
        }

        if settings.betaNewDensity > 0.001 {
            image = applyBetaNewDensity(
                to: image,
                amount: settings.betaNewDensity,
                darkProtection: settings.betaNewDensityDarkProtection
            )
        }

        if settings.betaLog > 0.001 {
            image = applyBetaLogSimulation(to: image, amount: settings.betaLog)
        }

        if hasActiveLUTs(settings: settings, luts: luts) {
            image = applyLUTStage(to: image, settings: settings, luts: luts)
        }

        if settings.betaWhiteToWhite > 0.001 {
            image = applyWhiteToWhite(
                to: image,
                amount: settings.betaWhiteToWhite,
                threshold: settings.betaWhiteToWhiteThreshold
            )
        }

        if abs(settings.betaRadialMaskExposure) > 0.001 || abs(settings.betaRadialMaskSaturation) > 0.001 {
            image = applyRadialMaskCorrection(to: image, settings: settings, extent: extent)
        }

        if settings.ortonAmount > 0.001 {
            image = applyOrton(to: image, amount: settings.ortonAmount, extent: extent, radiusScale: radiusScale(for: extent), style: .normal)
        }

        if settings.ortonStrongAmount > 0.001 {
            image = applyOrton(to: image, amount: settings.ortonStrongAmount, extent: extent, radiusScale: radiusScale(for: extent), style: .strong)
        }

        if (settings.ortonAmount > 0.001 || settings.ortonStrongAmount > 0.001), abs(settings.ortonExposure) > 0.001 {
            image = applyExposure(to: image, ev: settings.ortonExposure)
        }

        if settings.halationStrength > 0.001 {
            image = applyHalation(to: image, settings: settings, extent: extent, radiusScale: radiusScale(for: extent))
        }

        if settings.heatHazeStrength > 0.001 {
            image = applyHeatHaze(to: image, settings: settings, extent: extent, radiusScale: radiusScale(for: extent))
        }

        if settings.filmResolutionBlur > 0.001 || settings.filmResolutionSharpness > 0.001 {
            image = applyFilmResolution(to: image, settings: settings, extent: extent, radiusScale: radiusScale(for: extent))
        }

        if settings.extremeShadowNoise > 0.001 || settings.shadowNoise > 0.001 || settings.midtoneNoise > 0.001 || settings.highlightNoise > 0.001 {
            image = applyTonalNoise(to: image, settings: settings, extent: extent, radiusScale: radiusScale(for: extent))
        }

        image = image.cropped(to: extent)

        guard let cgImage = context.createCGImage(image, from: extent) else {
            return nil
        }
        return UIImage(cgImage: cgImage)
    }

    private func resized(_ image: CIImage, maxDimension: CGFloat?) -> CIImage {
        guard let maxDimension else { return image }
        let longest = max(image.extent.width, image.extent.height)
        guard longest > maxDimension else { return image }
        let scale = maxDimension / longest
        return image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
    }

    private func radiusScale(for extent: CGRect) -> CGFloat {
        max(max(extent.width, extent.height) / 1800, 1)
    }

    private func applyBasic(to image: CIImage, settings: AdjustmentSettings) -> CIImage {
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = image
        exposure.ev = Float(settings.exposure)

        let controls = CIFilter.colorControls()
        controls.inputImage = exposure.outputImage ?? image
        controls.brightness = Float(settings.brightness)
        controls.contrast = 1
        controls.saturation = Float(settings.saturation)

        var output = controls.outputImage ?? image

        if abs(settings.contrast - 1) > 0.001 {
            output = applyCurveContrast(to: output, contrast: settings.contrast)
        }

        if abs(settings.vibrance) > 0.001 {
            let vibrance = CIFilter.vibrance()
            vibrance.inputImage = output
            vibrance.amount = Float(settings.vibrance)
            output = vibrance.outputImage ?? output
        }

        return output
    }

    private func applyCurveContrast(to image: CIImage, contrast: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = BasicContrastCurveCube.shared.data(dimension: cubeDimension, contrast: contrast)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyTemperature(to image: CIImage, settings: AdjustmentSettings) -> CIImage {
        guard abs(settings.temperature - 6500) > 1 || abs(settings.tint) > 0.001 else {
            return image
        }

        let filter = CIFilter.temperatureAndTint()
        filter.inputImage = image
        filter.neutral = CIVector(x: 6500, y: 0)
        filter.targetNeutral = CIVector(x: settings.temperature, y: settings.tint)
        return filter.outputImage ?? image
    }

    private func applyExposure(to image: CIImage, ev: Double) -> CIImage {
        let exposure = CIFilter.exposureAdjust()
        exposure.inputImage = image
        exposure.ev = Float(ev)
        return exposure.outputImage ?? image
    }

    private func applySaturationCompression(to image: CIImage, amount: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = SaturationCompressionCube.shared.data(dimension: cubeDimension, amount: amount)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyColorDensityAndBalance(to image: CIImage, settings: AdjustmentSettings) -> CIImage {
        let cubeDimension = 32
        let cubeData = DensityBalanceCube.shared.data(
            dimension: cubeDimension,
            density: settings.density,
            blueYellow: settings.blueYellow,
            greenPurple: settings.greenPurple
        )

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyBetaNewDensity(to image: CIImage, amount: Double, darkProtection: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = BetaNewDensityCube.shared.data(dimension: cubeDimension, amount: amount, darkProtection: darkProtection)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyBetaLogSimulation(to image: CIImage, amount: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = BetaLogSimulationCube.shared.data(dimension: cubeDimension, amount: amount)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyWhiteToWhite(to image: CIImage, amount: Double, threshold: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = WhiteToWhiteCube.shared.data(dimension: cubeDimension, amount: amount, threshold: threshold)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyRadialMaskCorrection(to image: CIImage, settings: AdjustmentSettings, extent: CGRect) -> CIImage {
        let controls = CIFilter.colorControls()
        controls.inputImage = image
        controls.saturation = Float(max(0, 1 + settings.betaRadialMaskSaturation))

        var adjusted = controls.outputImage ?? image
        if abs(settings.betaRadialMaskExposure) > 0.001 {
            adjusted = applyExposure(to: adjusted, ev: settings.betaRadialMaskExposure)
        }

        let shortestSide = min(extent.width, extent.height)
        let centerX = extent.minX + extent.width * min(max(settings.betaRadialMaskX, 0), 1)
        let centerY = extent.minY + extent.height * (1 - min(max(settings.betaRadialMaskY, 0), 1))
        let radius = shortestSide * min(max(settings.betaRadialMaskRadius, 0.05), 1)
        let feather = shortestSide * min(max(settings.betaRadialMaskFeather, 0.02), 1)
        let gradient = CIFilter.radialGradient()
        gradient.center = CGPoint(x: centerX, y: centerY)
        gradient.radius0 = Float(radius)
        gradient.radius1 = Float(radius + feather)
        gradient.color0 = CIColor(red: 1, green: 1, blue: 1, alpha: 1)
        gradient.color1 = CIColor(red: 0, green: 0, blue: 0, alpha: 1)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = adjusted.cropped(to: extent)
        blend.backgroundImage = image
        blend.maskImage = gradient.outputImage?.cropped(to: extent)
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private func hasActiveLUTs(settings: AdjustmentSettings, luts: [StoredLUT]) -> Bool {
        for index in luts.indices {
            if settings.lutAmounts.indices.contains(index), settings.lutAmounts[index] > 0.001 {
                return true
            }
        }
        return false
    }

    private func applyLUTStage(to image: CIImage, settings: AdjustmentSettings, luts: [StoredLUT]) -> CIImage {
        var output = image

        for index in luts.indices {
            guard settings.lutAmounts.indices.contains(index) else { continue }
            let amount = min(max(settings.lutAmounts[index], 0), 1)
            guard amount > 0.001, let parsed = parsedLUT(for: luts[index]) else { continue }

            guard let lutImage = applyExternalLUT(parsed, to: output) else { continue }

            let opacity = CIFilter.colorMatrix()
            opacity.inputImage = lutImage
            opacity.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
            opacity.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
            opacity.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
            opacity.aVector = CIVector(x: 0, y: 0, z: 0, w: amount)

            let blend = CIFilter.sourceOverCompositing()
            blend.inputImage = opacity.outputImage
            blend.backgroundImage = output
            output = blend.outputImage ?? output
        }

        return output
    }

    private func applyExternalLUT(_ lut: ParsedLUT, to image: CIImage) -> CIImage? {
        if let colorSpace = lutColorSpace,
           let cube = CIFilter(name: "CIColorCubeWithColorSpace") {
            cube.setValue(image, forKey: kCIInputImageKey)
            cube.setValue(lut.dimension, forKey: "inputCubeDimension")
            cube.setValue(lut.data, forKey: "inputCubeData")
            cube.setValue(colorSpace, forKey: "inputColorSpace")
            return cube.outputImage
        }

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(lut.dimension)
        cube.cubeData = lut.data
        return cube.outputImage
    }

    private func parsedLUT(for lut: StoredLUT) -> ParsedLUT? {
        if let cached = lutCache[lut.id] {
            return cached
        }
        guard let parsed = try? LUTCubeParser.parse(url: lut.resolvedURL) else {
            return nil
        }
        lutCache[lut.id] = parsed
        return parsed
    }

    private func applySelectiveColor(to image: CIImage, settings: AdjustmentSettings) -> CIImage {
        let cubeDimension = 32
        let cubeData = SelectiveColorCube.shared.data(
            dimension: cubeDimension,
            settings: settings
        )

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
    }

    private func applyOrton(to image: CIImage, amount: Double, extent: CGRect, radiusScale: CGFloat, style: OrtonStyle) -> CIImage {
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = image.clampedToExtent()
        blur.radius = Float((style.baseRadius + amount * style.radiusRange) * radiusScale)

        let glowControls = CIFilter.colorControls()
        glowControls.inputImage = blur.outputImage?.cropped(to: extent)
        glowControls.brightness = Float(style.brightnessBoost * amount)
        glowControls.contrast = Float(1 + style.contrastBoost * amount)
        glowControls.saturation = Float(1 + style.saturationBoost * amount)

        let opacity = CIFilter.colorMatrix()
        opacity.inputImage = glowControls.outputImage?.cropped(to: extent)
        opacity.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        opacity.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        opacity.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
        opacity.aVector = CIVector(x: 0, y: 0, z: 0, w: min(amount * style.opacity, 1))

        let multiply = CIFilter.multiplyBlendMode()
        multiply.inputImage = opacity.outputImage?.cropped(to: extent)
        multiply.backgroundImage = image
        return multiply.outputImage?.cropped(to: extent) ?? image
    }

    private func applyHalation(to image: CIImage, settings: AdjustmentSettings, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        let strength = min(max(settings.halationStrength, 0), 1)
        guard strength > 0.001 else {
            return image
        }

        let blackGenerator = CIFilter(name: "CIConstantColorGenerator")
        blackGenerator?.setValue(CIColor(red: 0, green: 0, blue: 0, alpha: 1), forKey: kCIInputColorKey)
        let black = blackGenerator?.outputImage?.cropped(to: extent)

        let highlightMask = halationMask(
            from: image,
            range: settings.halationRange,
            smoothness: settings.halationSmoothness,
            darkProtection: 0
        )

        let highlightLayer = CIFilter.blendWithMask()
        highlightLayer.inputImage = image
        highlightLayer.backgroundImage = black
        highlightLayer.maskImage = highlightMask

        let sourceBlur = CIFilter.gaussianBlur()
        sourceBlur.inputImage = (highlightLayer.outputImage ?? image).clampedToExtent()
        sourceBlur.radius = Float((6 + settings.halationBlur * 58 + settings.halationRange * 18) * radiusScale)

        let color = halationColor(settings.halationColor)
        let colorize = CIFilter.colorMatrix()
        colorize.inputImage = sourceBlur.outputImage?.cropped(to: extent)
        let layerOpacity = strength * 1.35
        colorize.rVector = CIVector(x: color.red * layerOpacity, y: 0, z: 0, w: 0)
        colorize.gVector = CIVector(x: 0, y: color.green * layerOpacity, z: 0, w: 0)
        colorize.bVector = CIVector(x: 0, y: 0, z: color.blue * layerOpacity, w: 0)
        colorize.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

        let darkProtectionMask = darkProtectionMask(
            from: image,
            smoothness: max(settings.halationSmoothness, 0.25),
            amount: settings.halationDarkProtection
        )

        let protectedLayer: CIImage?
        if let darkProtectionMask {
            let layer = CIFilter.blendWithMask()
            layer.inputImage = colorize.outputImage?.cropped(to: extent)
            layer.backgroundImage = black
            layer.maskImage = darkProtectionMask
            protectedLayer = layer.outputImage?.cropped(to: extent)
        } else {
            protectedLayer = colorize.outputImage?.cropped(to: extent)
        }

        let blend = CIFilter.screenBlendMode()
        blend.inputImage = protectedLayer
        blend.backgroundImage = image
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private func halationMask(from image: CIImage, range: Double, smoothness: Double, darkProtection: Double) -> CIImage? {
        let threshold = 0.94 - min(max(range, 0), 1) * 0.74
        let feather = 0.04 + min(max(smoothness, 0), 1) * 0.36
        let darkFloor = min(max(darkProtection, 0), 1) * 0.36
        let cubeData = HalationMaskCube.shared.data(
            dimension: 32,
            threshold: threshold,
            feather: feather,
            darkFloor: darkFloor
        )

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = 32
        cube.cubeData = cubeData
        return cube.outputImage
    }

    private func darkProtectionMask(from image: CIImage, smoothness: Double, amount: Double) -> CIImage? {
        let protectedAmount = min(max(amount, 0), 1)
        guard protectedAmount > 0.001 else {
            return nil
        }

        let feather = 0.08 + min(max(smoothness, 0), 1) * 0.30
        let cubeData = DarkProtectionMaskCube.shared.data(
            dimension: 32,
            amount: protectedAmount,
            feather: feather
        )

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = 32
        cube.cubeData = cubeData
        return cube.outputImage
    }

    private func applyFilmResolution(to image: CIImage, settings: AdjustmentSettings, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        var output = image

        if settings.filmResolutionBlur > 0.001 {
            let blur = CIFilter.gaussianBlur()
            blur.inputImage = output.clampedToExtent()
            blur.radius = Float((0.10 + settings.filmResolutionBlur * 1.40) * radiusScale)
            output = blur.outputImage?.cropped(to: extent) ?? output
        }

        if settings.filmResolutionSharpness > 0.001 {
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = output
            sharpen.sharpness = Float(settings.filmResolutionSharpness * 1.8)
            output = sharpen.outputImage ?? output
        }

        return output.cropped(to: extent)
    }

    private func applyHeatHaze(to image: CIImage, settings: AdjustmentSettings, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        let strength = min(max(settings.heatHazeStrength, 0), 1)
        guard strength > 0.001 else { return image }

        let detail = min(max(settings.heatHazeDetail, 0), 1)
        let mapScale = CGFloat(30 - detail * 24) * radiusScale
        let blurRadius = CGFloat(9 - detail * 6) * radiusScale

        let random = CIFilter.randomGenerator()
        let scaledNoise = random.outputImage?
            .transformed(by: CGAffineTransform(scaleX: mapScale, y: mapScale))
            .cropped(to: extent)

        let smoothNoise = CIFilter.gaussianBlur()
        smoothNoise.inputImage = scaledNoise?.clampedToExtent()
        smoothNoise.radius = Float(max(blurRadius, 0.4))

        let displacement = CIFilter.displacementDistortion()
        displacement.inputImage = image
        displacement.displacementImage = smoothNoise.outputImage?.cropped(to: extent)
        displacement.scale = Float((12 + strength * 150) * radiusScale)

        let opacity = CIFilter.colorMatrix()
        opacity.inputImage = displacement.outputImage?.cropped(to: extent)
        let layerOpacity = min(0.45 + strength * 0.75, 1)
        opacity.rVector = CIVector(x: 1, y: 0, z: 0, w: 0)
        opacity.gVector = CIVector(x: 0, y: 1, z: 0, w: 0)
        opacity.bVector = CIVector(x: 0, y: 0, z: 1, w: 0)
        opacity.aVector = CIVector(x: 0, y: 0, z: 0, w: layerOpacity)

        let blend = CIFilter.sourceOverCompositing()
        blend.inputImage = opacity.outputImage?.cropped(to: extent)
        blend.backgroundImage = image
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private func applyTonalNoise(to image: CIImage, settings: AdjustmentSettings, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        var output = image
        let bands: [(TonalNoiseBand, Double)] = [
            (.shadows, settings.shadowNoise),
            (.midtones, settings.midtoneNoise),
            (.highlights, settings.highlightNoise)
        ]

        if settings.extremeShadowNoise > 0.001, let mask = tonalMask(from: image, band: .deepShadows) {
            output = applyDeepShadowNoise(to: output, settings: settings, amount: settings.extremeShadowNoise, mask: mask, extent: extent, radiusScale: radiusScale)
        }

        for (band, amount) in bands where amount > 0.001 {
            guard let mask = tonalMask(from: image, band: band) else { continue }
            output = applyNoise(to: output, settings: settings, amount: amount, mask: mask, extent: extent, radiusScale: radiusScale)
        }

        return output
    }

    private func tonalMask(from image: CIImage, band: TonalNoiseBand) -> CIImage? {
        let cubeData = TonalMaskCube.shared.data(dimension: 32, band: band)
        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = 32
        cube.cubeData = cubeData
        return cube.outputImage
    }

    private func applyNoise(to image: CIImage, settings: AdjustmentSettings, amount: Double, mask: CIImage, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        let neutralGenerator = CIFilter(name: "CIConstantColorGenerator")
        neutralGenerator?.setValue(CIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1), forKey: kCIInputColorKey)
        let neutral = neutralGenerator?.outputImage?.cropped(to: extent)

        let random = CIFilter.randomGenerator()
        let mono = CIFilter.colorControls()
        mono.inputImage = random.outputImage?
            .transformed(by: CGAffineTransform(scaleX: noiseScale(settings.noiseSize, radiusScale: radiusScale), y: noiseScale(settings.noiseSize, radiusScale: radiusScale)))
            .cropped(to: extent)
        mono.saturation = 0
        mono.contrast = Float(1 + amount * 0.45)
        mono.brightness = 0

        let masked = CIFilter.blendWithMask()
        masked.inputImage = mono.outputImage?.cropped(to: extent)
        masked.backgroundImage = neutral
        masked.maskImage = mask.cropped(to: extent)

        let overlay = CIFilter.overlayBlendMode()
        overlay.inputImage = masked.outputImage?.cropped(to: extent)
        overlay.backgroundImage = image

        let opacity = CIFilter.colorMatrix()
        opacity.inputImage = mask.cropped(to: extent)
        let grainOpacity = min(max(amount, 0), 1) * 0.45
        opacity.rVector = CIVector(x: grainOpacity, y: 0, z: 0, w: 0)
        opacity.gVector = CIVector(x: 0, y: grainOpacity, z: 0, w: 0)
        opacity.bVector = CIVector(x: 0, y: 0, z: grainOpacity, w: 0)
        opacity.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = overlay.outputImage?.cropped(to: extent)
        blend.backgroundImage = image
        blend.maskImage = opacity.outputImage?.cropped(to: extent)
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private func applyDeepShadowNoise(to image: CIImage, settings: AdjustmentSettings, amount: Double, mask: CIImage, extent: CGRect, radiusScale: CGFloat) -> CIImage {
        let neutralGenerator = CIFilter(name: "CIConstantColorGenerator")
        neutralGenerator?.setValue(CIColor(red: 0.5, green: 0.5, blue: 0.5, alpha: 1), forKey: kCIInputColorKey)
        let neutral = neutralGenerator?.outputImage?.cropped(to: extent)

        let random = CIFilter.randomGenerator()
        let mono = CIFilter.colorControls()
        mono.inputImage = random.outputImage?
            .transformed(by: CGAffineTransform(scaleX: noiseScale(settings.noiseSize, radiusScale: radiusScale), y: noiseScale(settings.noiseSize, radiusScale: radiusScale)))
            .cropped(to: extent)
        mono.saturation = 0
        mono.contrast = Float(1 + amount * 0.18)
        mono.brightness = -0.015

        let masked = CIFilter.blendWithMask()
        masked.inputImage = mono.outputImage?.cropped(to: extent)
        masked.backgroundImage = neutral
        masked.maskImage = mask.cropped(to: extent)

        let luminosity = CIFilter.luminosityBlendMode()
        luminosity.inputImage = masked.outputImage?.cropped(to: extent)
        luminosity.backgroundImage = image

        let opacity = CIFilter.colorMatrix()
        opacity.inputImage = mask.cropped(to: extent)
        let grainOpacity = min(max(amount, 0), 1) * 0.11
        opacity.rVector = CIVector(x: grainOpacity, y: 0, z: 0, w: 0)
        opacity.gVector = CIVector(x: 0, y: grainOpacity, z: 0, w: 0)
        opacity.bVector = CIVector(x: 0, y: 0, z: grainOpacity, w: 0)
        opacity.aVector = CIVector(x: 0, y: 0, z: 0, w: 1)

        let blend = CIFilter.blendWithMask()
        blend.inputImage = luminosity.outputImage?.cropped(to: extent)
        blend.backgroundImage = image
        blend.maskImage = opacity.outputImage?.cropped(to: extent)
        return blend.outputImage?.cropped(to: extent) ?? image
    }

    private func noiseScale(_ value: Double, radiusScale: CGFloat) -> CGFloat {
        let normalized = min(max(value, 0), 1)
        return radiusScale * CGFloat(0.18 + normalized * 1.40)
    }

    private func compositeMasks(highlight: CIImage?, protection: CIImage?, extent: CGRect) -> CIImage? {
        guard let highlight else { return protection }
        guard let protection else { return highlight }

        let multiply = CIFilter.multiplyBlendMode()
        multiply.inputImage = protection.cropped(to: extent)
        multiply.backgroundImage = highlight.cropped(to: extent)
        return multiply.outputImage?.cropped(to: extent)
    }

    private func halationColor(_ value: Double) -> (red: Double, green: Double, blue: Double) {
        let t = min(max(value, 0), 1)
        let warm = min(t * 2, 1)
        let redPush = max(0, (t - 0.5) * 2)
        return (
            red: 1.0,
            green: 1.0 - warm * 0.32 - redPush * 0.18,
            blue: 1.0 - warm * 0.62 - redPush * 0.18
        )
    }
}

private enum OrtonStyle {
    case normal
    case strong

    var baseRadius: Double {
        switch self {
        case .normal: return 6
        case .strong: return 10
        }
    }

    var radiusRange: Double {
        switch self {
        case .normal: return 18
        case .strong: return 34
        }
    }

    var opacity: Double {
        switch self {
        case .normal: return 0.55
        case .strong: return 0.82
        }
    }

    var brightnessBoost: Double {
        switch self {
        case .normal: return 0
        case .strong: return 0.08
        }
    }

    var contrastBoost: Double {
        switch self {
        case .normal: return 0
        case .strong: return 0.18
        }
    }

    var saturationBoost: Double {
        switch self {
        case .normal: return 0
        case .strong: return 0.08
        }
    }
}

private enum TonalNoiseBand: String {
    case deepShadows
    case shadows
    case midtones
    case highlights
}

private final class BasicContrastCurveCube {
    static let shared = BasicContrastCurveCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, contrast: Double) -> Data {
        let clampedContrast = min(max(contrast, 0.5), 1.5)
        let key = "\(dimension)-\(Int(clampedContrast * 1000))"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(red: red, green: green, blue: blue, contrast: clampedContrast)

                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(red: Double, green: Double, blue: Double, contrast: Double) -> (red: Double, green: Double, blue: Double) {
        let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
        let curvedLuma = curve(luma, contrast: contrast)
        let delta = curvedLuma - luma

        return (
            clamp(red + delta),
            clamp(green + delta),
            clamp(blue + delta)
        )
    }

    private func curve(_ value: Double, contrast: Double) -> Double {
        let sCurve = smoothstep(0, 1, value)

        if contrast >= 1 {
            let strength = min((contrast - 1) / 0.32, 1) * 1.10
            return value + (sCurve - value) * strength
        }

        let inverseSCurve = clamp(value + (value - sCurve) * 0.68)
        let strength = min((1 - contrast) / 0.18, 1) * 1.00
        return value + (inverseSCurve - value) * strength
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

private final class TonalMaskCube {
    static let shared = TonalMaskCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, band: TonalNoiseBand) -> Data {
        let key = "\(dimension)-\(band.rawValue)"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
                    let mask: Double
                    switch band {
                    case .deepShadows:
                        mask = 1 - smoothstep(0.04, 0.24, luma)
                    case .shadows:
                        mask = 1 - smoothstep(0.18, 0.48, luma)
                    case .midtones:
                        let lower = smoothstep(0.18, 0.48, luma)
                        let upper = 1 - smoothstep(0.52, 0.82, luma)
                        mask = lower * upper
                    case .highlights:
                        mask = smoothstep(0.52, 0.82, luma)
                    }

                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }
}

private final class HalationMaskCube {
    static let shared = HalationMaskCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, threshold: Double, feather: Double, darkFloor: Double) -> Data {
        let key = [dimension, Int(threshold * 1000), Int(feather * 1000), Int(darkFloor * 1000)]
            .map(String.init)
            .joined(separator: "-")
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
                    let highlight = smoothstep(threshold - feather, threshold + feather, luma)
                    let protection = darkFloor <= 0 ? 1 : smoothstep(darkFloor, min(darkFloor + feather * 2.2, 1), luma)
                    let mask = min(max(highlight * protection, 0), 1)
                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        guard edge0 != edge1 else {
            return value >= edge1 ? 1 : 0
        }
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }
}

private final class DarkProtectionMaskCube {
    static let shared = DarkProtectionMaskCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, amount: Double, feather: Double) -> Data {
        let key = [dimension, Int(amount * 1000), Int(feather * 1000)]
            .map(String.init)
            .joined(separator: "-")
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        let floor = pow(amount, 1.7) * 0.34
        let protectionMix = amount * 0.92

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
                    let rawMask = smoothstep(floor, min(floor + feather, 1), luma)
                    let mask = 1 - protectionMix * (1 - rawMask)
                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(Float(mask))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        guard edge0 != edge1 else {
            return value >= edge1 ? 1 : 0
        }
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }
}

private final class DensityBalanceCube {
    static let shared = DensityBalanceCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, density: Double, blueYellow: Double, greenPurple: Double) -> Data {
        let key = [Double(dimension), density, blueYellow, greenPurple]
            .map { String(Int($0 * 1000)) }
            .joined(separator: "-")
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(
                        red: red,
                        green: green,
                        blue: blue,
                        density: density,
                        blueYellow: blueYellow,
                        greenPurple: greenPurple
                    )

                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(
        red: Double,
        green: Double,
        blue: Double,
        density: Double,
        blueYellow: Double,
        greenPurple: Double
    ) -> (red: Double, green: Double, blue: Double) {
        let clampedDensity = min(max(density, -1), 1)
        let by = min(max(blueYellow, -1), 1)
        let gp = min(max(greenPurple, -1), 1)
        var outR = red
        var outG = green
        var outB = blue

        var luma = outR * 0.2126 + outG * 0.7152 + outB * 0.0722
        let maxChannel = max(outR, outG, outB)
        let minChannel = min(outR, outG, outB)
        let chroma = maxChannel - minChannel

        if abs(clampedDensity) > 0.001 {
            let shadowWeight = 1 - smoothstep(0.42, 0.92, luma)
            let factor: Double
            if clampedDensity > 0 {
                factor = 1 + clampedDensity * (0.20 + shadowWeight * 0.34)
                luma -= clampedDensity * chroma * (0.035 + shadowWeight * 0.045)
            } else {
                factor = 1 + clampedDensity * 0.42
                luma -= clampedDensity * chroma * 0.018
            }

            outR = luma + (outR - luma) * factor
            outG = luma + (outG - luma) * factor
            outB = luma + (outB - luma) * factor
        }

        if abs(by) > 0.001 || abs(gp) > 0.001 {
            let midWeight = 0.35 + smoothstep(0.05, 0.55, luma) * (1 - smoothstep(0.78, 1.0, luma)) * 0.65
            outR += by * 0.045 * midWeight + gp * 0.050 * midWeight
            outG += by * 0.020 * midWeight - gp * 0.072 * midWeight
            outB -= by * 0.085 * midWeight + gp * 0.022 * midWeight
        }

        return (clamp(outR), clamp(outG), clamp(outB))
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        guard edge0 != edge1 else {
            return value >= edge1 ? 1 : 0
        }
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

private final class BetaNewDensityCube {
    static let shared = BetaNewDensityCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, amount: Double, darkProtection: Double) -> Data {
        let clampedAmount = min(max(amount, 0), 1)
        let clampedProtection = min(max(darkProtection, 0), 1)
        let key = "\(dimension)-\(Int(clampedAmount * 1000))-\(Int(clampedProtection * 1000))"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(red: red, green: green, blue: blue, amount: clampedAmount, darkProtection: clampedProtection)

                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(red: Double, green: Double, blue: Double, amount: Double, darkProtection: Double) -> (red: Double, green: Double, blue: Double) {
        var hsv = rgbToHSV(red: red, green: green, blue: blue)
        var luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
        let originalLuma = luma
        let protectStart = 0.02 + darkProtection * 0.30
        let protectEnd = 0.16 + darkProtection * 0.42
        let effectiveAmount = amount * smoothstep(protectStart, protectEnd, originalLuma)

        guard effectiveAmount > 0.0001 else {
            return (red, green, blue)
        }

        let compressionStart = 0.36
        let over = max(0, hsv.saturation - compressionStart) / (1 - compressionStart)
        hsv.saturation *= 1 - effectiveAmount * over * 0.32

        let shadowWeight = 1 - smoothstep(0.44, 0.92, luma)
        hsv.saturation *= 1 + effectiveAmount * (0.12 + shadowWeight * 0.12)
        luma -= effectiveAmount * hsv.saturation * (0.014 + shadowWeight * 0.018)

        let hueWeights = coolHueWeights(hue: hsv.hue)
        let targetWeight = min(max(hueWeights.green + hueWeights.yellow + hueWeights.aqua + hueWeights.blue, 0), 1)
        hsv.saturation *= 1 - effectiveAmount * targetWeight * 0.30
        luma -= effectiveAmount * targetWeight * (0.024 + originalLuma * 0.028)

        let rgb = hsvToRGB(hue: hsv.hue, saturation: min(max(hsv.saturation, 0), 1), value: hsv.value)
        let adjustedLuma = rgb.red * 0.2126 + rgb.green * 0.7152 + rgb.blue * 0.0722
        let delta = luma - adjustedLuma

        return (clamp(rgb.red + delta), clamp(rgb.green + delta), clamp(rgb.blue + delta))
    }

    private func coolHueWeights(hue: Double) -> (green: Double, yellow: Double, aqua: Double, blue: Double) {
        (
            green: hueWeight(hue: hue, center: 0.333, width: 0.12),
            yellow: hueWeight(hue: hue, center: 0.167, width: 0.10),
            aqua: hueWeight(hue: hue, center: 0.50, width: 0.11),
            blue: hueWeight(hue: hue, center: 0.61, width: 0.12)
        )
    }

    private func hueWeight(hue: Double, center: Double, width: Double) -> Double {
        let direct = abs(hue - center)
        let distance = min(direct, 1 - direct) / width
        return exp(-(distance * distance))
    }

    private func rgbToHSV(red: Double, green: Double, blue: Double) -> (hue: Double, saturation: Double, value: Double) {
        let maxValue = max(red, green, blue)
        let minValue = min(red, green, blue)
        let delta = maxValue - minValue
        let saturation = maxValue == 0 ? 0 : delta / maxValue
        let hue: Double

        if delta == 0 {
            hue = 0
        } else if maxValue == red {
            hue = wrapHue((green - blue) / delta / 6)
        } else if maxValue == green {
            hue = ((blue - red) / delta + 2) / 6
        } else {
            hue = ((red - green) / delta + 4) / 6
        }

        return (hue, saturation, maxValue)
    }

    private func hsvToRGB(hue: Double, saturation: Double, value: Double) -> (red: Double, green: Double, blue: Double) {
        guard saturation > 0 else { return (value, value, value) }

        let h = wrapHue(hue) * 6
        let i = floor(h)
        let f = h - i
        let p = value * (1 - saturation)
        let q = value * (1 - saturation * f)
        let t = value * (1 - saturation * (1 - f))

        switch Int(i) % 6 {
        case 0: return (value, t, p)
        case 1: return (q, value, p)
        case 2: return (p, value, t)
        case 3: return (p, q, value)
        case 4: return (t, p, value)
        default: return (value, p, q)
        }
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func wrapHue(_ hue: Double) -> Double {
        let wrapped = hue.truncatingRemainder(dividingBy: 1)
        return wrapped < 0 ? wrapped + 1 : wrapped
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

private final class BetaLogSimulationCube {
    static let shared = BetaLogSimulationCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, amount: Double) -> Data {
        let clampedAmount = min(max(amount, 0), 1)
        let key = "\(dimension)-\(Int(clampedAmount * 1000))"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(red: red, green: green, blue: blue, amount: clampedAmount)

                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(red: Double, green: Double, blue: Double, amount: Double) -> (red: Double, green: Double, blue: Double) {
        let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
        let curvedLuma = inverseSCurve(luma)
        let strength = min(max(amount * 4, 0), 1)
        let mixedLuma = luma + (curvedLuma - luma) * strength
        let delta = mixedLuma - luma

        return (
            clamp(red + delta),
            clamp(green + delta),
            clamp(blue + delta)
        )
    }

    private func inverseSCurve(_ value: Double) -> Double {
        let sCurve = smoothstep(0, 1, value)
        return clamp(value + (value - sCurve) * 0.68)
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

private final class WhiteToWhiteCube {
    static let shared = WhiteToWhiteCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, amount: Double, threshold: Double) -> Data {
        let clampedAmount = min(max(amount, 0), 1)
        let clampedThreshold = min(max(threshold, 0.35), 0.95)
        let key = "\(dimension)-\(Int(clampedAmount * 1000))-\(Int(clampedThreshold * 1000))"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(red: red, green: green, blue: blue, amount: clampedAmount, threshold: clampedThreshold)

                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(red: Double, green: Double, blue: Double, amount: Double, threshold: Double) -> (red: Double, green: Double, blue: Double) {
        let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
        let maxChannel = max(red, green, blue)
        let minChannel = min(red, green, blue)
        let saturation = maxChannel == 0 ? 0 : (maxChannel - minChannel) / maxChannel
        let highlightMask = smoothstep(threshold - 0.10, threshold + 0.12, maxChannel) * smoothstep(threshold - 0.16, threshold + 0.08, luma)
        let whiteMask = 1 - smoothstep(0.24, 0.72, saturation)
        let strength = min(amount * highlightMask * whiteMask * 1.35, 1)

        guard strength > 0.0001 else {
            return (red, green, blue)
        }

        let neutral = min(max(max(luma, maxChannel * 0.92), 0), 1)
        return (
            clamp(red + (neutral - red) * strength),
            clamp(green + (neutral - green) * strength),
            clamp(blue + (neutral - blue) * strength)
        )
    }

    private func smoothstep(_ edge0: Double, _ edge1: Double, _ value: Double) -> Double {
        let x = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return x * x * (3 - 2 * x)
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

private final class SaturationCompressionCube {
    static let shared = SaturationCompressionCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, amount: Double) -> Data {
        let key = "\(dimension)-\(Int(amount * 1000))"
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = compress(red: red, green: green, blue: blue, amount: amount)
                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func compress(red: Double, green: Double, blue: Double, amount: Double) -> (red: Double, green: Double, blue: Double) {
        let maxChannel = max(red, green, blue)
        let minChannel = min(red, green, blue)
        let saturation = maxChannel == 0 ? 0 : (maxChannel - minChannel) / maxChannel
        let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722
        let threshold = 0.42
        let over = max(0, saturation - threshold) / (1 - threshold)
        let compression = 1 - amount * over * 0.72

        let outR = luma + (red - luma) * compression
        let outG = luma + (green - luma) * compression
        let outB = luma + (blue - luma) * compression

        return (min(max(outR, 0), 1), min(max(outG, 0), 1), min(max(outB, 0), 1))
    }
}

private final class SelectiveColorCube {
    static let shared = SelectiveColorCube()

    private var cache: [String: Data] = [:]

    func data(dimension: Int, settings: AdjustmentSettings) -> Data {
        let valuesForKey = [
            settings.toneShadows, settings.toneDarks, settings.toneLights, settings.toneHighlights,
            settings.redHue, settings.redSat, settings.redLum,
            settings.orangeHue, settings.orangeSat, settings.orangeLum,
            settings.yellowHue, settings.yellowSat, settings.yellowLum,
            settings.greenHue, settings.greenSat, settings.greenLum,
            settings.aquaHue, settings.aquaSat, settings.aquaLum,
            settings.blueHue, settings.blueSat, settings.blueLum,
            settings.purpleHue, settings.purpleSat, settings.purpleLum,
            settings.magentaHue, settings.magentaSat, settings.magentaLum,
            settings.sat1, settings.temp1, settings.tint1,
            settings.sat2, settings.temp2, settings.tint2,
            settings.sat3, settings.temp3, settings.tint3,
            settings.sat4, settings.temp4, settings.tint4,
            settings.sat5, settings.temp5, settings.tint5,
            settings.shadowSat, settings.shadowTemp, settings.shadowTint,
            settings.midtoneSat, settings.midtoneTemp, settings.midtoneTint,
            settings.highlightSat, settings.highlightTemp, settings.highlightTint
        ]
        let key = ([Double(dimension)] + valuesForKey).map { String(Int($0 * 1000)) }.joined(separator: "-")
        if let cached = cache[key] { return cached }

        var values = [Float]()
        values.reserveCapacity(dimension * dimension * dimension * 4)

        for b in 0..<dimension {
            for g in 0..<dimension {
                for r in 0..<dimension {
                    let red = Double(r) / Double(dimension - 1)
                    let green = Double(g) / Double(dimension - 1)
                    let blue = Double(b) / Double(dimension - 1)
                    let mapped = adjust(red: red, green: green, blue: blue, settings: settings)
                    values.append(Float(mapped.red))
                    values.append(Float(mapped.green))
                    values.append(Float(mapped.blue))
                    values.append(1)
                }
            }
        }

        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        cache[key] = data
        return data
    }

    private func adjust(red: Double, green: Double, blue: Double, settings: AdjustmentSettings) -> (red: Double, green: Double, blue: Double) {
        let maxChannel = max(red, green, blue)
        let minChannel = min(red, green, blue)
        let saturation = maxChannel == 0 ? 0 : (maxChannel - minChannel) / maxChannel
        let luma = red * 0.2126 + green * 0.7152 + blue * 0.0722

        let saturationWeights = normalizedWeights(
            x: saturation,
            centers: [0.06, 0.24, 0.43, 0.64, 0.84],
            width: 0.22
        )
        let toneWeights = normalizedWeights(
            x: luma,
            centers: [0.18, 0.50, 0.82],
            width: 0.30
        )

        let saturationChange =
            saturationWeights[0] * settings.sat1 +
            saturationWeights[1] * settings.sat2 +
            saturationWeights[2] * settings.sat3 +
            saturationWeights[3] * settings.sat4 +
            saturationWeights[4] * settings.sat5 +
            toneWeights[0] * settings.shadowSat +
            toneWeights[1] * settings.midtoneSat +
            toneWeights[2] * settings.highlightSat

        let temperatureChange =
            saturationWeights[0] * settings.temp1 +
            saturationWeights[1] * settings.temp2 +
            saturationWeights[2] * settings.temp3 +
            saturationWeights[3] * settings.temp4 +
            saturationWeights[4] * settings.temp5 +
            toneWeights[0] * settings.shadowTemp +
            toneWeights[1] * settings.midtoneTemp +
            toneWeights[2] * settings.highlightTemp

        let tintChange =
            saturationWeights[0] * settings.tint1 +
            saturationWeights[1] * settings.tint2 +
            saturationWeights[2] * settings.tint3 +
            saturationWeights[3] * settings.tint4 +
            saturationWeights[4] * settings.tint5 +
            toneWeights[0] * settings.shadowTint +
            toneWeights[1] * settings.midtoneTint +
            toneWeights[2] * settings.highlightTint

        let factor = max(0, 1 + saturationChange)

        var outR = luma + (red - luma) * factor
        var outG = luma + (green - luma) * factor
        var outB = luma + (blue - luma) * factor

        outR += temperatureChange * 0.075 + tintChange * 0.040
        outG -= tintChange * 0.075
        outB -= temperatureChange * 0.075
        outB += tintChange * 0.040

        let hslAdjusted = applyHSL(red: outR, green: outG, blue: outB, settings: settings)
        outR = hslAdjusted.red
        outG = hslAdjusted.green
        outB = hslAdjusted.blue

        let adjustedLuma = outR * 0.2126 + outG * 0.7152 + outB * 0.0722
        let toneDelta = toneCurveDelta(luma: adjustedLuma, settings: settings)
        outR += toneDelta
        outG += toneDelta
        outB += toneDelta

        return (min(max(outR, 0), 1), min(max(outG, 0), 1), min(max(outB, 0), 1))
    }

    private func applyHSL(red: Double, green: Double, blue: Double, settings: AdjustmentSettings) -> (red: Double, green: Double, blue: Double) {
        var hsv = rgbToHSV(red: red, green: green, blue: blue)
        let hueWeights = normalizedHueWeights(hue: hsv.hue)
        let hueShift =
            hueWeights[0] * settings.redHue + hueWeights[1] * settings.orangeHue + hueWeights[2] * settings.yellowHue + hueWeights[3] * settings.greenHue +
            hueWeights[4] * settings.aquaHue + hueWeights[5] * settings.blueHue + hueWeights[6] * settings.purpleHue + hueWeights[7] * settings.magentaHue
        let satChange =
            hueWeights[0] * settings.redSat + hueWeights[1] * settings.orangeSat + hueWeights[2] * settings.yellowSat + hueWeights[3] * settings.greenSat +
            hueWeights[4] * settings.aquaSat + hueWeights[5] * settings.blueSat + hueWeights[6] * settings.purpleSat + hueWeights[7] * settings.magentaSat
        let lumChange =
            hueWeights[0] * settings.redLum + hueWeights[1] * settings.orangeLum + hueWeights[2] * settings.yellowLum + hueWeights[3] * settings.greenLum +
            hueWeights[4] * settings.aquaLum + hueWeights[5] * settings.blueLum + hueWeights[6] * settings.purpleLum + hueWeights[7] * settings.magentaLum

        hsv.hue = wrapHue(hsv.hue + hueShift * 0.08)
        hsv.saturation = min(max(hsv.saturation * (1 + satChange), 0), 1)
        hsv.value = min(max(hsv.value + lumChange * 0.18, 0), 1)
        return hsvToRGB(hue: hsv.hue, saturation: hsv.saturation, value: hsv.value)
    }

    private func toneCurveDelta(luma: Double, settings: AdjustmentSettings) -> Double {
        let weights = normalizedWeights(x: luma, centers: [0.12, 0.35, 0.65, 0.88], width: 0.22)
        return (
            weights[0] * settings.toneShadows +
            weights[1] * settings.toneDarks +
            weights[2] * settings.toneLights +
            weights[3] * settings.toneHighlights
        ) * 0.20
    }

    private func normalizedWeights(x: Double, centers: [Double], width: Double) -> [Double] {
        let weights = centers.map { center in
            let distance = (x - center) / width
            return exp(-(distance * distance))
        }
        let total = max(weights.reduce(0, +), 0.0001)
        return weights.map { $0 / total }
    }

    private func normalizedHueWeights(hue: Double) -> [Double] {
        let centers = [0.0, 0.083, 0.167, 0.333, 0.50, 0.61, 0.75, 0.875]
        let weights = centers.map { center in
            let direct = abs(hue - center)
            let distance = min(direct, 1 - direct) / 0.15
            return exp(-(distance * distance))
        }
        let total = max(weights.reduce(0, +), 0.0001)
        return weights.map { $0 / total }
    }

    private func rgbToHSV(red: Double, green: Double, blue: Double) -> (hue: Double, saturation: Double, value: Double) {
        let maxValue = max(red, green, blue)
        let minValue = min(red, green, blue)
        let delta = maxValue - minValue
        let saturation = maxValue == 0 ? 0 : delta / maxValue
        let hue: Double

        if delta == 0 {
            hue = 0
        } else if maxValue == red {
            hue = wrapHue((green - blue) / delta / 6)
        } else if maxValue == green {
            hue = ((blue - red) / delta + 2) / 6
        } else {
            hue = ((red - green) / delta + 4) / 6
        }

        return (hue, saturation, maxValue)
    }

    private func hsvToRGB(hue: Double, saturation: Double, value: Double) -> (red: Double, green: Double, blue: Double) {
        guard saturation > 0 else { return (value, value, value) }

        let h = wrapHue(hue) * 6
        let i = floor(h)
        let f = h - i
        let p = value * (1 - saturation)
        let q = value * (1 - saturation * f)
        let t = value * (1 - saturation * (1 - f))

        switch Int(i) % 6 {
        case 0: return (value, t, p)
        case 1: return (q, value, p)
        case 2: return (p, value, t)
        case 3: return (p, q, value)
        case 4: return (t, p, value)
        default: return (value, p, q)
        }
    }

    private func wrapHue(_ hue: Double) -> Double {
        let wrapped = hue.truncatingRemainder(dividingBy: 1)
        return wrapped < 0 ? wrapped + 1 : wrapped
    }
}

private extension AdjustmentSettings {
    var hasSelectiveColorAdjustments: Bool {
        [
            toneShadows, toneDarks, toneLights, toneHighlights,
            redHue, redSat, redLum, orangeHue, orangeSat, orangeLum, yellowHue, yellowSat, yellowLum, greenHue, greenSat, greenLum,
            aquaHue, aquaSat, aquaLum, blueHue, blueSat, blueLum, purpleHue, purpleSat, purpleLum, magentaHue, magentaSat, magentaLum,
            sat1, temp1, tint1, sat2, temp2, tint2, sat3, temp3, tint3, sat4, temp4, tint4, sat5, temp5, tint5,
            shadowSat, shadowTemp, shadowTint, midtoneSat, midtoneTemp, midtoneTint, highlightSat, highlightTemp, highlightTint
        ].contains { abs($0) > 0.001 }
    }
}
