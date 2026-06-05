import Foundation

struct StoredLUT: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var filename: String

    var resolvedURL: URL {
        let base = (try? FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )) ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("LUTs", isDirectory: true).appendingPathComponent(filename)
    }
}

enum LUTStoreError: LocalizedError {
    case unreadable

    var errorDescription: String? {
        switch self {
        case .unreadable: return "このLUTファイルを読み込めませんでした。"
        }
    }
}

@MainActor
final class LUTStore: ObservableObject {
    @Published private(set) var luts: [StoredLUT] = []

    private let key = "ColorForgeStoredLUTs"

    init() {
        load()
    }

    func importLUT(from url: URL) throws {
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }

        let directory = try lutDirectory()
        let id = UUID()
        let name = url.deletingPathExtension().lastPathComponent
        let filename = "\(id.uuidString).cube"
        let destination = directory.appendingPathComponent(filename)

        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
            _ = try LUTCubeParser.parse(url: destination)
            luts.append(StoredLUT(id: id, name: name, filename: filename))
            persist()
        } catch {
            try? FileManager.default.removeItem(at: destination)
            throw LUTStoreError.unreadable
        }
    }

    func delete(_ lut: StoredLUT) {
        luts.removeAll { $0.id == lut.id }
        try? FileManager.default.removeItem(at: resolvedURL(for: lut))
        persist()
    }

    func resolvedURL(for lut: StoredLUT) -> URL {
        lut.resolvedURL
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([StoredLUT].self, from: data) else {
            luts = []
            return
        }
        luts = decoded
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(luts) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private func lutDirectory() throws -> URL {
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = base.appendingPathComponent("LUTs", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}

struct ParsedLUT {
    let dimension: Int
    let data: Data
}

enum LUTCubeParser {
    static func parse(url: URL) throws -> ParsedLUT {
        let text = try String(contentsOf: url, encoding: .utf8)
        var dimension: Int?
        var domainMin: [Float] = [0, 0, 0]
        var domainMax: [Float] = [1, 1, 1]
        var rows: [(red: Float, green: Float, blue: Float)] = []

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine
                .split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
                .first?
                .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !line.isEmpty, !line.hasPrefix("#") else { continue }

            let parts = line.split { $0 == " " || $0 == "\t" }.map(String.init)
            if parts.first == "LUT_3D_SIZE", parts.count >= 2 {
                dimension = Int(parts[1])
                continue
            }

            if parts.first == "DOMAIN_MIN", parts.count >= 4,
               let red = Float(parts[1]),
               let green = Float(parts[2]),
               let blue = Float(parts[3]) {
                domainMin = [red, green, blue]
                continue
            }

            if parts.first == "DOMAIN_MAX", parts.count >= 4,
               let red = Float(parts[1]),
               let green = Float(parts[2]),
               let blue = Float(parts[3]) {
                domainMax = [red, green, blue]
                continue
            }

            guard parts.count >= 3,
                  let red = Float(parts[0]),
                  let green = Float(parts[1]),
                  let blue = Float(parts[2]) else {
                continue
            }

            rows.append((red, green, blue))
        }

        guard let dimension, dimension > 1, rows.count == dimension * dimension * dimension else {
            throw LUTStoreError.unreadable
        }

        let values = cubeData(from: rows, dimension: dimension, domainMin: domainMin, domainMax: domainMax)
        let data = values.withUnsafeBufferPointer { buffer in
            Data(bytes: buffer.baseAddress!, count: buffer.count * MemoryLayout<Float>.size)
        }
        return ParsedLUT(dimension: dimension, data: data)
    }

    private static func cubeData(
        from rows: [(red: Float, green: Float, blue: Float)],
        dimension: Int,
        domainMin: [Float],
        domainMax: [Float]
    ) -> [Float] {
        var values = Array(repeating: Float(0), count: rows.count * 4)

        for blueIndex in 0..<dimension {
            for greenIndex in 0..<dimension {
                for redIndex in 0..<dimension {
                    let sourceIndex = ((blueIndex * dimension + greenIndex) * dimension + redIndex)
                    let destinationIndex = sourceIndex * 4
                    let row = rows[sourceIndex]

                    values[destinationIndex] = normalized(row.red, channel: 0, domainMin: domainMin, domainMax: domainMax)
                    values[destinationIndex + 1] = normalized(row.green, channel: 1, domainMin: domainMin, domainMax: domainMax)
                    values[destinationIndex + 2] = normalized(row.blue, channel: 2, domainMin: domainMin, domainMax: domainMax)
                    values[destinationIndex + 3] = 1
                }
            }
        }

        return values
    }

    private static func normalized(_ value: Float, channel: Int, domainMin: [Float], domainMax: [Float]) -> Float {
        let minValue = domainMin[channel]
        let maxValue = domainMax[channel]
        let range = max(maxValue - minValue, 0.0001)
        return min(max((value - minValue) / range, 0), 1)
    }
}
