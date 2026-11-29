import AppKit
import Vision

/// Reads screen text with Vision. Runs only in a helper process (Targo's own executable
/// started with `--ocr` or `--ocr-warm-up`), never in the menu bar app: the recogniser's
/// models stay in a process after it finishes, about 80 MB for Chinese and Japanese,
/// and the helper gives them back by exiting. Ported from Kamira's `TextRecognizer`.
enum TextRecognizer {
    /// `--ocr <image> <languages>`: prints the text to standard output.
    static let readArgument = "--ocr"
    /// `--ocr-warm-up <languages>`: reads a drawn picture, prints nothing.
    static let warmUpArgument = "--ocr-warm-up"

    /// Runs the helper when the command line asks for one; returns otherwise.
    static func runIfHelper(_ arguments: [String]) {
        if let index = arguments.firstIndex(of: readArgument), index + 2 < arguments.count {
            runHelper(image: arguments[index + 1], languages: languages(arguments[index + 2]))
        }
        if let index = arguments.firstIndex(of: warmUpArgument), index + 1 < arguments.count {
            exit((try? recognize(with: VNImageRequestHandler(cgImage: warmUpPicture()),
                                 languages: languages(arguments[index + 1]))) == nil ? 1 : 0)
        }
    }

    private static func languages(_ argument: String) -> [String] {
        argument.split(separator: ",").map(String.init)
    }

    private static func runHelper(image: String, languages: [String]) -> Never {
        do {
            let text = try recognize(with: VNImageRequestHandler(url: URL(fileURLWithPath: image)), languages: languages)
            FileHandle.standardOutput.write(Data(text.utf8))
            exit(0)
        } catch {
            FileHandle.standardError.write(Data("ocr: \(error.localizedDescription)\n".utf8))
            exit(1)
        }
    }

    private static func recognize(with handler: VNImageRequestHandler, languages: [String]) throws -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // A fixed list, Chinese first: automatic detection picks one language per line,
        // so the Chinese in a mostly English line came out as garbage. The cost, full-width
        // punctuation in code and dropped accents, barely changes a translation.
        request.recognitionLanguages = languages
        // Changed nothing on a mixed screen, and Kamira measured it taking 15 s to load in
        // a new process and "correcting" `assert` into `assent`.
        request.usesLanguageCorrection = false
        try handler.perform([request])
        return paragraphs(from: request.results ?? []).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Vision emits one observation per visual line. Lines that are just
    /// soft-wrapped inside a paragraph get merged so the translators see
    /// whole sentences (Google / Microsoft translate line by line, and a
    /// wrapped paragraph fed as fragments comes back as fragments). A
    /// paragraph break — kept as a blank line — is inferred from a
    /// vertical gap wider than the line height, a left-edge shift (list
    /// items, headings, indent changes), or a bullet / numbering marker.
    private static func paragraphs(from observations: [VNRecognizedTextObservation]) -> String {
        struct Line { let text: String; let box: CGRect }
        let lines: [Line] = observations
            .compactMap { obs in
                guard let text = obs.topCandidates(1).first?.string else { return nil }
                return Line(text: text, box: obs.boundingBox)
            }
            .sorted { $0.box.maxY > $1.box.maxY }  // Vision boxes are bottom-left origin; top of screen first

        var result = ""
        var previous: Line?
        for line in lines {
            defer { previous = line }
            guard let prev = previous else {
                result = line.text
                continue
            }
            let lineHeight = max(prev.box.height, line.box.height)
            let gap = prev.box.minY - line.box.maxY
            let indentShift = abs(prev.box.minX - line.box.minX)
            let startsBlock = line.text.range(of: #"^\s*([•·\-\*–—]|\d+[.、)])\s"#, options: .regularExpression) != nil
            if gap > lineHeight * 0.8 || indentShift > 0.05 || startsBlock {
                result += "\n\n" + line.text
            } else {
                result += TextReflow.joiner(between: prev.text, and: line.text) + line.text
            }
        }
        return result
    }

    /// Lines of English, Chinese and Japanese, black on white: real text, so every model
    /// a reading needs gets compiled, which a blank picture does not ensure.
    private static func warmUpPicture() -> CGImage {
        let size = NSSize(width: 900, height: 360)
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                                      bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                      colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        NSColor.white.setFill()
        NSRect(origin: .zero, size: size).fill()
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 40),
                                                         .foregroundColor: NSColor.black]
        ("Hello Targo 2026" as NSString).draw(at: NSPoint(x: 40, y: 260), withAttributes: attributes)
        ("截图翻译与文字识别" as NSString).draw(at: NSPoint(x: 40, y: 160), withAttributes: attributes)
        ("スクリーンショット翻訳" as NSString).draw(at: NSPoint(x: 40, y: 60), withAttributes: attributes)
        NSGraphicsContext.restoreGraphicsState()
        return bitmap.cgImage!
    }
}
