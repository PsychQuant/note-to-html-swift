import Foundation
import CommonConverterSwift
import NoteCore

/// Converts Notability .note files to interactive HTML players.
public struct NoteConverter: DocumentConverter {
    public static let sourceFormat = "note"

    public enum Theme: String {
        case dark, light
    }

    public init() {}

    /// Fragment output (no DOCTYPE/head/body wrapper).
    public func convert<W: StreamingOutput>(
        input: URL,
        output: inout W,
        options: ConversionOptions
    ) throws {
        let note = try NoteParser().parse(input: input)
        let json = buildJSON(note: note)
        let playerHTML = PlayerTemplate.fragment(noteJSON: json, note: note, theme: .light)
        try output.write(playerHTML)
    }

    /// Full HTML document output with embedded CSS and JS.
    public func convertFull(input: URL, theme: Theme = .light) throws -> String {
        let note = try NoteParser().parse(input: input)
        let json = buildJSON(note: note)
        return PlayerTemplate.fullDocument(
            title: note.title,
            noteJSON: json,
            note: note,
            theme: theme
        )
    }

    // MARK: - Directory Output (#65)

    /// 輸出為資料夾結構（index.html + media/），媒體檔案獨立存放。
    public func convertToDirectory(input: URL, outputDir: URL, theme: Theme = .light) throws {
        let note = try NoteParser().parse(input: input)
        let fm = FileManager.default

        // 建立目錄結構
        let mediaDir = outputDir.appendingPathComponent("media")
        try fm.createDirectory(at: mediaDir, withIntermediateDirectories: true)

        // 寫入音訊檔案
        var audioRelPaths: [String] = []
        for rec in note.recordings {
            guard let data = note.recordingData[rec.identifier] else { continue }
            let filename = "recording\(rec.identifier).m4a"
            let mediaPath = mediaDir.appendingPathComponent(filename)
            try data.write(to: mediaPath)
            audioRelPaths.append("media/\(filename)")
        }

        // 寫入圖片檔案
        var imageRelPaths: [(path: String, img: NoteImage)] = []
        for (idx, img) in note.images.enumerated() {
            let filename = "image\(idx + 1).png"
            let mediaPath = mediaDir.appendingPathComponent(filename)
            try img.data.write(to: mediaPath)
            imageRelPaths.append(("media/\(filename)", img))
        }

        // 用外部路徑建 JSON
        let json = buildJSON(note: note, imageRelPaths: imageRelPaths)

        // 產生 HTML（引用相對路徑）
        let html = PlayerTemplate.fullDocument(
            title: note.title,
            noteJSON: json,
            note: note,
            theme: theme,
            audioSources: audioRelPaths
        )

        // 寫入 index.html
        let htmlPath = outputDir.appendingPathComponent("index.html")
        try html.write(to: htmlPath, atomically: true, encoding: String.Encoding.utf8)
    }

    // MARK: - JSON Serialization

    private func buildJSON(note: ParsedNote, imageRelPaths: [(path: String, img: NoteImage)]? = nil) -> String {
        var parts: [String] = []

        // Strokes as JSON arrays
        var curvesJSON: [String] = []
        for curve in note.strokes.curves {
            let pointsJSON = curve.points.map { "[\(String(format: "%.2f", $0.x)),\(String(format: "%.2f", $0.y))]" }
            curvesJSON.append("""
            {"p":[\(pointsJSON.joined(separator: ","))],"c":"\(curve.colorHex)","w":\(String(format: "%.1f", curve.width)),"a":\(String(format: "%.2f", curve.colorAlpha))}
            """)
        }
        parts.append("\"curves\":[\(curvesJSON.joined(separator: ","))]")

        // Total audio duration for playback sync
        let totalDuration = note.recordings.reduce(0.0) { $0 + $1.duration }
        parts.append("\"totalDuration\":\(String(format: "%.3f", totalDuration))")
        parts.append("\"totalCurves\":\(note.strokes.curves.count)")

        // Recordings metadata
        var recsJSON: [String] = []
        for rec in note.recordings {
            recsJSON.append("{\"id\":\(rec.identifier),\"duration\":\(String(format: "%.3f", rec.duration)),\"filename\":\"\(escapeJSString(rec.filename))\"}")
        }
        parts.append("\"recordings\":[\(recsJSON.joined(separator: ","))]")

        // Images — external paths or embedded base64
        var imagesJSON: [String] = []
        if let relPaths = imageRelPaths {
            for (path, img) in relPaths {
                let x = img.originX.map { String(format: "%.1f", $0) } ?? "0"
                let y = img.originY.map { String(format: "%.1f", $0) } ?? "0"
                let w = img.width.map { String(format: "%.1f", $0) } ?? "0"
                let h = img.height.map { String(format: "%.1f", $0) } ?? "0"
                imagesJSON.append("{\"name\":\"\(escapeJSString(img.filename))\",\"data\":\"\(path)\",\"x\":\(x),\"y\":\(y),\"w\":\(w),\"h\":\(h)}")
            }
        } else {
            for img in note.images {
                let b64 = img.data.base64EncodedString()
                let x = img.originX.map { String(format: "%.1f", $0) } ?? "0"
                let y = img.originY.map { String(format: "%.1f", $0) } ?? "0"
                let w = img.width.map { String(format: "%.1f", $0) } ?? "0"
                let h = img.height.map { String(format: "%.1f", $0) } ?? "0"
                imagesJSON.append("{\"name\":\"\(escapeJSString(img.filename))\",\"data\":\"data:image/png;base64,\(b64)\",\"x\":\(x),\"y\":\(y),\"w\":\(w),\"h\":\(h)}")
            }
        }
        parts.append("\"images\":[\(imagesJSON.joined(separator: ","))]")

        // Page count and dimensions
        parts.append("\"pageCount\":\(note.pageCount)")
        parts.append("\"pageWidth\":\(String(format: "%.1f", note.pageWidth))")
        parts.append("\"pageHeight\":\(String(format: "%.1f", note.pageHeight))")

        // Per-page Y bounds (note-core-swift 0.1.4+). When populated, the JS
        // player uses these for accurate per-page clipping in print/export
        // mode (see PsychQuant/macdoc#77). Falls back to pageHeight × pageCount
        // even-split when absent.
        if !note.pageBounds.isEmpty {
            var pbJSON: [String] = []
            for pb in note.pageBounds {
                pbJSON.append(
                    "{\"yStart\":\(String(format: "%.1f", pb.yStart))," +
                    "\"yEnd\":\(String(format: "%.1f", pb.yEnd))," +
                    "\"pageNumber\":\(pb.documentPageNumber)}"
                )
            }
            parts.append("\"pageBounds\":[\(pbJSON.joined(separator: ","))]")
        }

        // Handwriting index
        if let index = note.handwritingIndex {
            var indexJSON: [String] = []
            for entry in index {
                indexJSON.append("{\"text\":\"\(escapeJSString(entry.text))\",\"start\":\(entry.strokeRange.lowerBound),\"end\":\(entry.strokeRange.upperBound)}")
            }
            parts.append("\"handwritingIndex\":[\(indexJSON.joined(separator: ","))]")
        }

        return "{\(parts.joined(separator: ","))}"
    }

    // MARK: - Audio Data URIs (embedded mode)

    static func audioDataURIs(from note: ParsedNote) -> [String] {
        return note.recordings.compactMap { rec in
            guard let data = note.recordingData[rec.identifier] else { return nil }
            let b64 = data.base64EncodedString()
            return "data:audio/mp4;base64,\(b64)"
        }
    }

    private func escapeJSString(_ s: String) -> String {
        s.replacingOccurrences(of: "\\", with: "\\\\")
         .replacingOccurrences(of: "\"", with: "\\\"")
         .replacingOccurrences(of: "\n", with: "\\n")
         .replacingOccurrences(of: "\r", with: "\\r")
    }
}
