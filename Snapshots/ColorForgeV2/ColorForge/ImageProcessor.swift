import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

final class ImageProcessor {
    private let context = CIContext(options: [.cacheIntermediates: false])

    func render(_ source: CIImage, settings: AdjustmentSettings, maxDimension: CGFloat? = nil) -> UIImage? {
        var image = resized(source, maxDimension: maxDimension)
        let extent = image.extent

        image = applyBasic(to: image, settings: settings)
        image = applyTemperature(to: image, settings: settings)

        if settings.hasSelectiveColorAdjustments {
            image = applySelectiveColor(to: image, settings: settings)
        }

        if settings.saturationCompression > 0.001 {
            image = applySaturationCompression(to: image, amount: settings.saturationCompression)
        }

        if settings.ortonAmount > 0.001 {
            image = applyOrton(to: image, amount: settings.ortonAmount, extent: extent, radiusScale: radiusScale(for: extent), style: .normal)
        }

        if settings.ortonStrongAmount > 0.001 {
            image = applyOrton(to: image, amount: settings.ortonStrongAmount, extent: extent, radiusScale: radiusScale(for: extent), style: .strong)
        }

        if settings.halationStrength > 0.001 {
            image = applyHalation(to: image, settings: settings, extent: extent, radiusScale: radiusScale(for: extent))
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
        controls.contrast = Float(settings.contrast)
        controls.saturation = Float(settings.saturation)

        var output = controls.outputImage ?? image

        if abs(settings.vibrance) > 0.001 {
            let vibrance = CIFilter.vibrance()
            vibrance.inputImage = output
            vibrance.amount = Float(settings.vibrance)
            output = vibrance.outputImage ?? output
        }

        return output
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

    private func applySaturationCompression(to image: CIImage, amount: Double) -> CIImage {
        let cubeDimension = 32
        let cubeData = SaturationCompressionCube.shared.data(dimension: cubeDimension, amount: amount)

        let cube = CIFilter.colorCube()
        cube.inputImage = image
        cube.cubeDimension = Float(cubeDimension)
        cube.cubeData = cubeData
        return cube.outputImage ?? image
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
            let distance = min(direct, 1 - direct) / 0.10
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
