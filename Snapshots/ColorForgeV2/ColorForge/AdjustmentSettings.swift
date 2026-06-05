import Foundation

struct AdjustmentSettings: Codable, Equatable {
    var exposure: Double = 0
    var brightness: Double = 0
    var contrast: Double = 1
    var saturation: Double = 1
    var vibrance: Double = 0
    var temperature: Double = 6500
    var tint: Double = 0

    var saturationCompression: Double = 0

    var toneShadows: Double = 0
    var toneDarks: Double = 0
    var toneLights: Double = 0
    var toneHighlights: Double = 0

    var redHue: Double = 0
    var redSat: Double = 0
    var redLum: Double = 0
    var orangeHue: Double = 0
    var orangeSat: Double = 0
    var orangeLum: Double = 0
    var yellowHue: Double = 0
    var yellowSat: Double = 0
    var yellowLum: Double = 0
    var greenHue: Double = 0
    var greenSat: Double = 0
    var greenLum: Double = 0
    var aquaHue: Double = 0
    var aquaSat: Double = 0
    var aquaLum: Double = 0
    var blueHue: Double = 0
    var blueSat: Double = 0
    var blueLum: Double = 0
    var purpleHue: Double = 0
    var purpleSat: Double = 0
    var purpleLum: Double = 0
    var magentaHue: Double = 0
    var magentaSat: Double = 0
    var magentaLum: Double = 0

    var sat1: Double = 0
    var temp1: Double = 0
    var tint1: Double = 0
    var sat2: Double = 0
    var temp2: Double = 0
    var tint2: Double = 0
    var sat3: Double = 0
    var temp3: Double = 0
    var tint3: Double = 0
    var sat4: Double = 0
    var temp4: Double = 0
    var tint4: Double = 0
    var sat5: Double = 0
    var temp5: Double = 0
    var tint5: Double = 0

    var shadowSat: Double = 0
    var shadowTemp: Double = 0
    var shadowTint: Double = 0
    var midtoneSat: Double = 0
    var midtoneTemp: Double = 0
    var midtoneTint: Double = 0
    var highlightSat: Double = 0
    var highlightTemp: Double = 0
    var highlightTint: Double = 0

    var ortonAmount: Double = 0
    var ortonStrongAmount: Double = 0
    var halationRange: Double = 0
    var halationSmoothness: Double = 0.35
    var halationBlur: Double = 0
    var halationStrength: Double = 0
    var halationColor: Double = 0
    var halationDarkProtection: Double = 0.35

    static let neutral = AdjustmentSettings()

    init() {}

    private enum CodingKeys: String, CodingKey {
        case exposure, brightness, contrast, saturation, vibrance, temperature, tint
        case saturationCompression
        case toneShadows, toneDarks, toneLights, toneHighlights
        case redHue, redSat, redLum, orangeHue, orangeSat, orangeLum, yellowHue, yellowSat, yellowLum, greenHue, greenSat, greenLum
        case aquaHue, aquaSat, aquaLum, blueHue, blueSat, blueLum, purpleHue, purpleSat, purpleLum, magentaHue, magentaSat, magentaLum
        case sat1, temp1, tint1, sat2, temp2, tint2, sat3, temp3, tint3, sat4, temp4, tint4, sat5, temp5, tint5
        case shadowSat, shadowTemp, shadowTint, midtoneSat, midtoneTemp, midtoneTint, highlightSat, highlightTemp, highlightTint
        case ortonAmount, ortonStrongAmount, halationRange, halationSmoothness, halationBlur, halationStrength, halationColor, halationDarkProtection
    }

    init(from decoder: Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        exposure = try container.decodeIfPresent(Double.self, forKey: .exposure) ?? exposure
        brightness = try container.decodeIfPresent(Double.self, forKey: .brightness) ?? brightness
        contrast = try container.decodeIfPresent(Double.self, forKey: .contrast) ?? contrast
        saturation = try container.decodeIfPresent(Double.self, forKey: .saturation) ?? saturation
        vibrance = try container.decodeIfPresent(Double.self, forKey: .vibrance) ?? vibrance
        temperature = try container.decodeIfPresent(Double.self, forKey: .temperature) ?? temperature
        tint = try container.decodeIfPresent(Double.self, forKey: .tint) ?? tint
        saturationCompression = try container.decodeIfPresent(Double.self, forKey: .saturationCompression) ?? saturationCompression
        toneShadows = try container.decodeIfPresent(Double.self, forKey: .toneShadows) ?? toneShadows
        toneDarks = try container.decodeIfPresent(Double.self, forKey: .toneDarks) ?? toneDarks
        toneLights = try container.decodeIfPresent(Double.self, forKey: .toneLights) ?? toneLights
        toneHighlights = try container.decodeIfPresent(Double.self, forKey: .toneHighlights) ?? toneHighlights
        redHue = try container.decodeIfPresent(Double.self, forKey: .redHue) ?? redHue
        redSat = try container.decodeIfPresent(Double.self, forKey: .redSat) ?? redSat
        redLum = try container.decodeIfPresent(Double.self, forKey: .redLum) ?? redLum
        orangeHue = try container.decodeIfPresent(Double.self, forKey: .orangeHue) ?? orangeHue
        orangeSat = try container.decodeIfPresent(Double.self, forKey: .orangeSat) ?? orangeSat
        orangeLum = try container.decodeIfPresent(Double.self, forKey: .orangeLum) ?? orangeLum
        yellowHue = try container.decodeIfPresent(Double.self, forKey: .yellowHue) ?? yellowHue
        yellowSat = try container.decodeIfPresent(Double.self, forKey: .yellowSat) ?? yellowSat
        yellowLum = try container.decodeIfPresent(Double.self, forKey: .yellowLum) ?? yellowLum
        greenHue = try container.decodeIfPresent(Double.self, forKey: .greenHue) ?? greenHue
        greenSat = try container.decodeIfPresent(Double.self, forKey: .greenSat) ?? greenSat
        greenLum = try container.decodeIfPresent(Double.self, forKey: .greenLum) ?? greenLum
        aquaHue = try container.decodeIfPresent(Double.self, forKey: .aquaHue) ?? aquaHue
        aquaSat = try container.decodeIfPresent(Double.self, forKey: .aquaSat) ?? aquaSat
        aquaLum = try container.decodeIfPresent(Double.self, forKey: .aquaLum) ?? aquaLum
        blueHue = try container.decodeIfPresent(Double.self, forKey: .blueHue) ?? blueHue
        blueSat = try container.decodeIfPresent(Double.self, forKey: .blueSat) ?? blueSat
        blueLum = try container.decodeIfPresent(Double.self, forKey: .blueLum) ?? blueLum
        purpleHue = try container.decodeIfPresent(Double.self, forKey: .purpleHue) ?? purpleHue
        purpleSat = try container.decodeIfPresent(Double.self, forKey: .purpleSat) ?? purpleSat
        purpleLum = try container.decodeIfPresent(Double.self, forKey: .purpleLum) ?? purpleLum
        magentaHue = try container.decodeIfPresent(Double.self, forKey: .magentaHue) ?? magentaHue
        magentaSat = try container.decodeIfPresent(Double.self, forKey: .magentaSat) ?? magentaSat
        magentaLum = try container.decodeIfPresent(Double.self, forKey: .magentaLum) ?? magentaLum
        sat1 = try container.decodeIfPresent(Double.self, forKey: .sat1) ?? sat1
        temp1 = try container.decodeIfPresent(Double.self, forKey: .temp1) ?? temp1
        tint1 = try container.decodeIfPresent(Double.self, forKey: .tint1) ?? tint1
        sat2 = try container.decodeIfPresent(Double.self, forKey: .sat2) ?? sat2
        temp2 = try container.decodeIfPresent(Double.self, forKey: .temp2) ?? temp2
        tint2 = try container.decodeIfPresent(Double.self, forKey: .tint2) ?? tint2
        sat3 = try container.decodeIfPresent(Double.self, forKey: .sat3) ?? sat3
        temp3 = try container.decodeIfPresent(Double.self, forKey: .temp3) ?? temp3
        tint3 = try container.decodeIfPresent(Double.self, forKey: .tint3) ?? tint3
        sat4 = try container.decodeIfPresent(Double.self, forKey: .sat4) ?? sat4
        temp4 = try container.decodeIfPresent(Double.self, forKey: .temp4) ?? temp4
        tint4 = try container.decodeIfPresent(Double.self, forKey: .tint4) ?? tint4
        sat5 = try container.decodeIfPresent(Double.self, forKey: .sat5) ?? sat5
        temp5 = try container.decodeIfPresent(Double.self, forKey: .temp5) ?? temp5
        tint5 = try container.decodeIfPresent(Double.self, forKey: .tint5) ?? tint5
        shadowSat = try container.decodeIfPresent(Double.self, forKey: .shadowSat) ?? shadowSat
        shadowTemp = try container.decodeIfPresent(Double.self, forKey: .shadowTemp) ?? shadowTemp
        shadowTint = try container.decodeIfPresent(Double.self, forKey: .shadowTint) ?? shadowTint
        midtoneSat = try container.decodeIfPresent(Double.self, forKey: .midtoneSat) ?? midtoneSat
        midtoneTemp = try container.decodeIfPresent(Double.self, forKey: .midtoneTemp) ?? midtoneTemp
        midtoneTint = try container.decodeIfPresent(Double.self, forKey: .midtoneTint) ?? midtoneTint
        highlightSat = try container.decodeIfPresent(Double.self, forKey: .highlightSat) ?? highlightSat
        highlightTemp = try container.decodeIfPresent(Double.self, forKey: .highlightTemp) ?? highlightTemp
        highlightTint = try container.decodeIfPresent(Double.self, forKey: .highlightTint) ?? highlightTint
        ortonAmount = try container.decodeIfPresent(Double.self, forKey: .ortonAmount) ?? ortonAmount
        ortonStrongAmount = try container.decodeIfPresent(Double.self, forKey: .ortonStrongAmount) ?? ortonStrongAmount
        halationRange = try container.decodeIfPresent(Double.self, forKey: .halationRange) ?? halationRange
        halationSmoothness = try container.decodeIfPresent(Double.self, forKey: .halationSmoothness) ?? halationSmoothness
        halationBlur = try container.decodeIfPresent(Double.self, forKey: .halationBlur) ?? halationBlur
        halationStrength = try container.decodeIfPresent(Double.self, forKey: .halationStrength) ?? halationStrength
        halationColor = try container.decodeIfPresent(Double.self, forKey: .halationColor) ?? halationColor
        halationDarkProtection = try container.decodeIfPresent(Double.self, forKey: .halationDarkProtection) ?? halationDarkProtection
    }
}

struct AdjustmentControl: Identifiable {
    let id: AdjustmentID
    let range: ClosedRange<Double>
    let neutral: Double
    let format: String
}

enum AdjustmentID: String, Identifiable {
    case exposure, brightness, contrast
    case saturation, vibrance, temperature, tint, saturationCompression
    case toneShadows, toneDarks, toneLights, toneHighlights
    case redHue, redSat, redLum, orangeHue, orangeSat, orangeLum, yellowHue, yellowSat, yellowLum, greenHue, greenSat, greenLum
    case aquaHue, aquaSat, aquaLum, blueHue, blueSat, blueLum, purpleHue, purpleSat, purpleLum, magentaHue, magentaSat, magentaLum
    case sat1, temp1, tint1, sat2, temp2, tint2, sat3, temp3, tint3, sat4, temp4, tint4, sat5, temp5, tint5
    case shadowSat, shadowTemp, shadowTint
    case midtoneSat, midtoneTemp, midtoneTint
    case highlightSat, highlightTemp, highlightTint
    case ortonAmount, ortonStrongAmount
    case halationRange, halationSmoothness, halationBlur, halationStrength, halationColor, halationDarkProtection

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch (language, self) {
        case (.japanese, .exposure): return "露出"
        case (.english, .exposure): return "Exposure"
        case (.japanese, .brightness): return "明るさ"
        case (.english, .brightness): return "Brightness"
        case (.japanese, .contrast): return "コントラスト"
        case (.english, .contrast): return "Contrast"
        case (.japanese, .saturation): return "彩度"
        case (.english, .saturation): return "Saturation"
        case (.japanese, .vibrance): return "自然な彩度"
        case (.english, .vibrance): return "Vibrance"
        case (.japanese, .temperature): return "色温度"
        case (.english, .temperature): return "Temperature"
        case (.japanese, .tint): return "色被り補正"
        case (.english, .tint): return "Tint"
        case (.japanese, .saturationCompression): return "彩度圧縮"
        case (.english, .saturationCompression): return "Saturation Compression"
        case (.japanese, .toneShadows): return "カーブ シャドウ"
        case (.english, .toneShadows): return "Curve Shadows"
        case (.japanese, .toneDarks): return "カーブ ダーク"
        case (.english, .toneDarks): return "Curve Darks"
        case (.japanese, .toneLights): return "カーブ ライト"
        case (.english, .toneLights): return "Curve Lights"
        case (.japanese, .toneHighlights): return "カーブ ハイライト"
        case (.english, .toneHighlights): return "Curve Highlights"
        case (.japanese, .sat1): return "彩度1 彩度"
        case (.english, .sat1): return "Sat 1 Saturation"
        case (.japanese, .temp1): return "彩度1 色温度"
        case (.english, .temp1): return "Sat 1 Temperature"
        case (.japanese, .tint1): return "彩度1 色被り"
        case (.english, .tint1): return "Sat 1 Tint"
        case (.japanese, .sat2): return "彩度2 彩度"
        case (.english, .sat2): return "Sat 2 Saturation"
        case (.japanese, .temp2): return "彩度2 色温度"
        case (.english, .temp2): return "Sat 2 Temperature"
        case (.japanese, .tint2): return "彩度2 色被り"
        case (.english, .tint2): return "Sat 2 Tint"
        case (.japanese, .sat3): return "彩度3 彩度"
        case (.english, .sat3): return "Sat 3 Saturation"
        case (.japanese, .temp3): return "彩度3 色温度"
        case (.english, .temp3): return "Sat 3 Temperature"
        case (.japanese, .tint3): return "彩度3 色被り"
        case (.english, .tint3): return "Sat 3 Tint"
        case (.japanese, .sat4): return "彩度4 彩度"
        case (.english, .sat4): return "Sat 4 Saturation"
        case (.japanese, .temp4): return "彩度4 色温度"
        case (.english, .temp4): return "Sat 4 Temperature"
        case (.japanese, .tint4): return "彩度4 色被り"
        case (.english, .tint4): return "Sat 4 Tint"
        case (.japanese, .sat5): return "彩度5 彩度"
        case (.english, .sat5): return "Sat 5 Saturation"
        case (.japanese, .temp5): return "彩度5 色温度"
        case (.english, .temp5): return "Sat 5 Temperature"
        case (.japanese, .tint5): return "彩度5 色被り"
        case (.english, .tint5): return "Sat 5 Tint"
        case (.japanese, .shadowSat): return "暗部 彩度"
        case (.english, .shadowSat): return "Shadows Saturation"
        case (.japanese, .shadowTemp): return "暗部 色温度"
        case (.english, .shadowTemp): return "Shadows Temperature"
        case (.japanese, .shadowTint): return "暗部 色被り"
        case (.english, .shadowTint): return "Shadows Tint"
        case (.japanese, .midtoneSat): return "中間部 彩度"
        case (.english, .midtoneSat): return "Midtones Saturation"
        case (.japanese, .midtoneTemp): return "中間部 色温度"
        case (.english, .midtoneTemp): return "Midtones Temperature"
        case (.japanese, .midtoneTint): return "中間部 色被り"
        case (.english, .midtoneTint): return "Midtones Tint"
        case (.japanese, .highlightSat): return "明部 彩度"
        case (.english, .highlightSat): return "Highlights Saturation"
        case (.japanese, .highlightTemp): return "明部 色温度"
        case (.english, .highlightTemp): return "Highlights Temperature"
        case (.japanese, .highlightTint): return "明部 色被り"
        case (.english, .highlightTint): return "Highlights Tint"
        case (.japanese, .ortonAmount): return "オートン効果"
        case (.english, .ortonAmount): return "Orton Effect"
        case (.japanese, .ortonStrongAmount): return "オートン効果（強）"
        case (.english, .ortonStrongAmount): return "Orton Effect Strong"
        case (.japanese, .halationRange): return "ハレーション 範囲"
        case (.english, .halationRange): return "Halation Range"
        case (.japanese, .halationSmoothness): return "ハレーション なめらかさ"
        case (.english, .halationSmoothness): return "Halation Smoothness"
        case (.japanese, .halationBlur): return "ハレーション ぼかし"
        case (.english, .halationBlur): return "Halation Blur"
        case (.japanese, .halationStrength): return "ハレーション 強さ"
        case (.english, .halationStrength): return "Halation Strength"
        case (.japanese, .halationColor): return "ハレーション 色"
        case (.english, .halationColor): return "Halation Color"
        case (.japanese, .halationDarkProtection): return "ハレーション 暗部保護"
        case (.english, .halationDarkProtection): return "Halation Dark Protection"
        default:
            return hslTitle(language: language)
        }
    }

    private func hslTitle(language: AppLanguage) -> String {
        let text = rawValue
        let color: String
        if text.hasPrefix("red") { color = language == .japanese ? "赤" : "Red" }
        else if text.hasPrefix("orange") { color = language == .japanese ? "オレンジ" : "Orange" }
        else if text.hasPrefix("yellow") { color = language == .japanese ? "黄" : "Yellow" }
        else if text.hasPrefix("green") { color = language == .japanese ? "緑" : "Green" }
        else if text.hasPrefix("aqua") { color = language == .japanese ? "アクア" : "Aqua" }
        else if text.hasPrefix("blue") { color = language == .japanese ? "青" : "Blue" }
        else if text.hasPrefix("purple") { color = language == .japanese ? "紫" : "Purple" }
        else { color = language == .japanese ? "マゼンタ" : "Magenta" }

        if text.hasSuffix("Hue") {
            return language == .japanese ? "\(color) 色相" : "\(color) Hue"
        }
        if text.hasSuffix("Sat") {
            return language == .japanese ? "\(color) 彩度" : "\(color) Saturation"
        }
        return language == .japanese ? "\(color) 輝度" : "\(color) Luminance"
    }
}

enum AdjustmentSection: String, CaseIterable, Identifiable {
    case essentials
    case toneCurve
    case globalColor
    case saturationRanges
    case tonalRanges
    case hsl
    case effects

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch (language, self) {
        case (.japanese, .essentials): return "基本補正"
        case (.english, .essentials): return "Basic"
        case (.japanese, .globalColor): return "全体の色"
        case (.english, .globalColor): return "Global Color"
        case (.japanese, .toneCurve): return "トーンカーブ"
        case (.english, .toneCurve): return "Tone Curve"
        case (.japanese, .hsl): return "HSL"
        case (.english, .hsl): return "HSL"
        case (.japanese, .effects): return "効果"
        case (.english, .effects): return "Effects"
        case (.japanese, .saturationRanges): return "彩度別補正"
        case (.english, .saturationRanges): return "Saturation Ranges"
        case (.japanese, .tonalRanges): return "明るさ別補正"
        case (.english, .tonalRanges): return "Tonal Ranges"
        }
    }

    var controls: [AdjustmentControl] {
        switch self {
        case .essentials:
            return [
                .init(id: .exposure, range: -1...1, neutral: 0, format: "%.2f"),
                .init(id: .brightness, range: -0.15...0.15, neutral: 0, format: "%.2f"),
                .init(id: .contrast, range: 0.82...1.32, neutral: 1, format: "%.2f")
            ]
        case .globalColor:
            return [
                .init(id: .saturationCompression, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .saturation, range: 0...2, neutral: 1, format: "%.2f"),
                .init(id: .vibrance, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .temperature, range: 2500...10000, neutral: 6500, format: "%.0fK"),
                .init(id: .tint, range: -80...80, neutral: 0, format: "%+.0f")
            ]
        case .toneCurve:
            return [
                .init(id: .toneShadows, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .toneDarks, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .toneLights, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .toneHighlights, range: -1...1, neutral: 0, format: "%+.2f")
            ]
        case .hsl:
            return [
                .init(id: .redHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .redSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .redLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .orangeHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .orangeSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .orangeLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .yellowHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .yellowSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .yellowLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .greenHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .greenSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .greenLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .aquaHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .aquaSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .aquaLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .blueHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .blueSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .blueLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .purpleHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .purpleSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .purpleLum, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .magentaHue, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .magentaSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .magentaLum, range: -1...1, neutral: 0, format: "%+.2f")
            ]
        case .saturationRanges:
            return [
                .init(id: .sat1, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .temp1, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .tint1, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .sat2, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .temp2, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .tint2, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .sat3, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .temp3, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .tint3, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .sat4, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .temp4, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .tint4, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .sat5, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .temp5, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .tint5, range: -1...1, neutral: 0, format: "%+.2f")
            ]
        case .tonalRanges:
            return [
                .init(id: .shadowSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .shadowTemp, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .shadowTint, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .midtoneSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .midtoneTemp, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .midtoneTint, range: -1...1, neutral: 0, format: "%+.2f"),
                .init(id: .highlightSat, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .highlightTemp, range: -1...1, neutral: 0, format: "%+.2f"), .init(id: .highlightTint, range: -1...1, neutral: 0, format: "%+.2f")
            ]
        case .effects:
            return [
                .init(id: .ortonAmount, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .ortonStrongAmount, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .halationRange, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .halationSmoothness, range: 0...1, neutral: 0.35, format: "%.2f"),
                .init(id: .halationBlur, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .halationStrength, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .halationColor, range: 0...1, neutral: 0, format: "%.2f"),
                .init(id: .halationDarkProtection, range: 0...1, neutral: 0.35, format: "%.2f")
            ]
        }
    }
}
