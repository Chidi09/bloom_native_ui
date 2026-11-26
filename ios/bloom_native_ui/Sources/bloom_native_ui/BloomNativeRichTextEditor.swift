import SwiftUI
import CoreText
import Foundation

private enum BloomNativeRichTextFontFamilyAttribute: AttributedStringKey {
    typealias Value = String
    static let name = "dev.bloom.native_ui.rich_text_editor.font_family"
}

private enum BloomNativeRichTextResolvedFontFamilyAttribute: AttributedStringKey {
    typealias Value = String
    static let name = "dev.bloom.native_ui.rich_text_editor.resolved_font_family"
}

/// Renderer hook used by the shared native tree dispatcher.
func bloomNativeRichTextEditorView(
    node: BloomTreeNode,
    model: BloomPropsModel
) -> AnyView? {
    guard node.type == "richTextEditor" else { return nil }
    if #available(iOS 26.0, *) {
        return AnyView(BloomNativeAttributedTextEditor(node: node, model: model))
    }
    return bloomUnsupportedComponent(
        node: node,
        model: model,
        feature: "Attributed rich text editing",
        minimumIOSVersion: 26,
        content: AnyView(BloomNativePlainRichTextEditor(node: node, model: model)))
}

@available(iOS 26.0, *)
private struct BloomNativeAttributedTextEditor: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    @State private var localText: AttributedString?
    @State private var localSelection: AttributedTextSelection?
    @State private var contentRevision = 0
    @State private var lastNativeRunsSignature: String?
    @State private var pendingExternalRunsSignature: String?
    @State private var pendingSelectionSignature: String?
    @FocusState private var focused: Bool
    @Environment(\.fontResolutionContext) private var fontResolutionContext
    @Environment(\.self) private var environment

    private var runs: [[String: Any]] {
        node.props["runs"] as? [[String: Any]] ?? []
    }

    // Keep this independent of the acknowledgement counter. An ack-only Dart
    // rebuild must not recreate the attributed value and drop native-only attrs.
    private var runsSignature: String { Self.signature(runs) }

    // Selection remains native-owned when the optional controlled prop is nil.
    private var selectionSignature: String { Self.signature(node.props["selection"] ?? NSNull()) }

    private var attributedText: Binding<AttributedString> {
        Binding(
            get: {
                localText ?? Self.attributedString(
                    from: runs,
                    fontResolutionContext: fontResolutionContext)
            },
            set: { value in
                localText = value
                let changedRuns = Self.runs(
                    from: value,
                    fontResolutionContext: fontResolutionContext,
                    environment: environment)
                lastNativeRunsSignature = Self.signature(changedRuns)
                pendingExternalRunsSignature = nil
                contentRevision = node.emit(model, "change", changedRuns)
            })
    }

    private var selection: Binding<AttributedTextSelection> {
        Binding(
            get: {
                if let localSelection { return localSelection }
                return Self.selection(from: node.props["selection"], in: attributedText.wrappedValue)
            },
            set: { value in
                localSelection = value
                let map = Self.selectionMap(value, in: attributedText.wrappedValue)
                pendingSelectionSignature = Self.signature(map)
                _ = node.emit(model, "selection", map)
            })
    }

    var body: some View {
        Group {
            if node.bool("readOnly") {
                readOnlyDocument
            } else {
                TextEditor(text: attributedText, selection: selection)
                    .focused($focused)
                    .textInputFormattingControlVisibility(.visible, for: .all)
                    .writingToolsBehavior(writingToolsBehavior)
            }
        }
        .disabled(!node.bool("enabled", true))
        .onAppear { focused = node.bool("focused") }
        .bloomOnChange(of: node.bool("focused")) { focused = $0 }
        .bloomOnChange(of: runsSignature) { newSignature in
            if newSignature == lastNativeRunsSignature {
                pendingExternalRunsSignature = nil
            } else if node.acknowledged(by: model) >= contentRevision {
                localText = nil
                lastNativeRunsSignature = nil
                pendingExternalRunsSignature = nil
            } else {
                pendingExternalRunsSignature = newSignature
            }
        }
        .bloomOnChange(of: node.acknowledged(by: model)) { acknowledged in
            guard acknowledged >= contentRevision,
                  let pendingExternalRunsSignature else { return }
            if pendingExternalRunsSignature != lastNativeRunsSignature {
                localText = nil
                lastNativeRunsSignature = nil
            }
            self.pendingExternalRunsSignature = nil
        }
        .bloomOnChange(of: selectionSignature) { _ in
            if pendingSelectionSignature == selectionSignature {
                pendingSelectionSignature = nil
            } else {
                localSelection = nil
                pendingSelectionSignature = nil
            }
        }
    }

    @available(iOS 26.0, *)
    private var writingToolsBehavior: WritingToolsBehavior {
        switch node.string("writingToolsBehavior") {
        case "complete": return .complete
        case "limited": return .limited
        case "disabled": return .disabled
        default: return .automatic
        }
    }

    @ViewBuilder private var readOnlyDocument: some View {
        if node.bool("selectable", true) {
            Text(attributedText.wrappedValue)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            Text(attributedText.wrappedValue)
                .textSelection(.disabled)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    private static func attributedString(
        from runs: [[String: Any]],
        fontResolutionContext: Font.Context
    ) -> AttributedString {
        var result = AttributedString()
        for run in runs {
            let text = run["text"] as? String ?? ""
            guard !text.isEmpty else { continue }
            let requestedSize = (run["fontSize"] as? NSNumber)?.doubleValue ?? 17
            let size = requestedSize.isFinite && requestedSize > 0
                ? min(requestedSize, 512)
                : 17
            let numericWeight = (run["fontWeight"] as? NSNumber)?.intValue ?? ((run["bold"] as? Bool == true) ? 700 : 400)
            let weight = swiftUIFontWeight(numericWeight)
            let family = run["fontFamily"] as? String
            var font = family.map { Font.custom($0, size: CGFloat(size)) }
                ?? Font.system(size: CGFloat(size), weight: weight)
            if family != nil { font = font.weight(weight) }
            if run["bold"] as? Bool == true { font = font.bold() }
            if run["italic"] as? Bool == true { font = font.italic() }
            let resolvedFont = font.resolve(in: fontResolutionContext)
            let resolvedFamily = CTFontCopyFamilyName(resolvedFont.ctFont) as String
            var segment = AttributedString(text)
            segment.swiftUI.font = font
            if let color = swiftUIColor(run["color"]) { segment.swiftUI.foregroundColor = color }
            if let color = swiftUIColor(run["backgroundColor"]) { segment.swiftUI.backgroundColor = color }
            if run["underline"] as? Bool == true { segment.swiftUI.underlineStyle = .single }
            if run["strikethrough"] as? Bool == true { segment.swiftUI.strikethroughStyle = .single }
            if let rawLink = run["link"] as? String, let url = URL(string: rawLink) { segment.link = url }
            var intent: InlinePresentationIntent = []
            if run["bold"] as? Bool == true { intent.insert(.stronglyEmphasized) }
            if run["italic"] as? Bool == true { intent.insert(.emphasized) }
            if !intent.isEmpty { segment.inlinePresentationIntent = intent }
            if let family { segment[BloomNativeRichTextFontFamilyAttribute.self] = family }
            segment[BloomNativeRichTextResolvedFontFamilyAttribute.self] = resolvedFamily
            result.append(segment)
        }
        return result
    }

    private static func runs(
        from value: AttributedString,
        fontResolutionContext: Font.Context,
        environment: EnvironmentValues
    ) -> [[String: Any]] {
        var encoded: [[String: Any]] = []
        for attributedRun in value.runs {
            let text = String(value[attributedRun.range].characters)
            var run: [String: Any] = ["text": text]
            let presentationIntent = attributedRun.foundation.inlinePresentationIntent
            if let font = attributedRun.swiftUI.font {
                let resolved = font.resolve(in: fontResolutionContext)
                if resolved.isBold || presentationIntent?.contains(.stronglyEmphasized) == true {
                    run["bold"] = true
                }
                if resolved.isItalic || presentationIntent?.contains(.emphasized) == true {
                    run["italic"] = true
                }
                run["fontSize"] = Double(resolved.pointSize)
                run["fontWeight"] = numericFontWeight(resolved.weight)
                let actualFamily = CTFontCopyFamilyName(resolved.ctFont) as String
                let declaredFamily = attributedRun[BloomNativeRichTextFontFamilyAttribute.self]
                let originalResolvedFamily = attributedRun[BloomNativeRichTextResolvedFontFamilyAttribute.self]
                if let originalResolvedFamily, originalResolvedFamily != actualFamily {
                    run["fontFamily"] = actualFamily
                } else if let declaredFamily {
                    run["fontFamily"] = declaredFamily
                } else if originalResolvedFamily == nil && !isSystemFontFamily(actualFamily) {
                    run["fontFamily"] = actualFamily
                }
            } else {
                if presentationIntent?.contains(.stronglyEmphasized) == true { run["bold"] = true }
                if presentationIntent?.contains(.emphasized) == true { run["italic"] = true }
            }
            if let color = attributedRun.swiftUI.foregroundColor {
                run["color"] = argb(color.resolve(in: environment))
            }
            if let color = attributedRun.swiftUI.backgroundColor {
                run["backgroundColor"] = argb(color.resolve(in: environment))
            }
            if attributedRun.swiftUI.underlineStyle != nil { run["underline"] = true }
            if attributedRun.swiftUI.strikethroughStyle != nil { run["strikethrough"] = true }
            if let url = attributedRun.foundation.link { run["link"] = url.absoluteString }
            if let previous = encoded.last,
               previous.filter({ $0.key != "text" }) as NSDictionary == run.filter({ $0.key != "text" }) as NSDictionary {
                var merged = previous
                merged["text"] = (previous["text"] as? String ?? "") + (run["text"] as? String ?? "")
                encoded[encoded.count - 1] = merged
            } else {
                encoded.append(run)
            }
        }
        return encoded
    }

    private static func swiftUIColor(_ value: Any?) -> Color? {
        guard let number = value as? NSNumber else { return nil }
        let argb = UInt32(truncating: number)
        return Color(
            .sRGB,
            red: Double((argb >> 16) & 255) / 255,
            green: Double((argb >> 8) & 255) / 255,
            blue: Double(argb & 255) / 255,
            opacity: Double((argb >> 24) & 255) / 255)
    }

    private static func swiftUIFontWeight(_ numeric: Int) -> Font.Weight {
        switch min(900, max(100, numeric)) {
        case ..<150: return .ultraLight
        case ..<250: return .thin
        case ..<350: return .light
        case ..<450: return .regular
        case ..<550: return .medium
        case ..<650: return .semibold
        case ..<750: return .bold
        case ..<850: return .heavy
        default: return .black
        }
    }

    private static func numericFontWeight(_ weight: Font.Weight) -> Int {
        if weight == .black { return 900 }
        if weight == .heavy { return 800 }
        if weight == .bold { return 700 }
        if weight == .semibold { return 600 }
        if weight == .medium { return 500 }
        if weight == .light { return 300 }
        if weight == .thin { return 200 }
        if weight == .ultraLight { return 100 }
        return 400
    }

    private static func argb(_ color: Color.Resolved) -> Int {
        let alpha = color.opacity
        let red = encodedSRGB(fromLinear: color.linearRed)
        let green = encodedSRGB(fromLinear: color.linearGreen)
        let blue = encodedSRGB(fromLinear: color.linearBlue)
        let alphaBits = UInt32((alpha * 255).rounded()) << 24
        let redBits = UInt32((red * 255).rounded()) << 16
        let greenBits = UInt32((green * 255).rounded()) << 8
        let blueBits = UInt32((blue * 255).rounded())
        return Int(alphaBits | redBits | greenBits | blueBits)
    }

    private static func encodedSRGB(fromLinear channel: Float) -> Float {
        let clamped = min(1, max(0, channel))
        return clamped <= 0.0031308
            ? clamped * 12.92
            : Float(1.055 * pow(Double(clamped), 1.0 / 2.4) - 0.055)
    }

    private static func isSystemFontFamily(_ family: String) -> Bool {
        ["SF Pro", "SF Pro Text", "SF UI Text", ".AppleSystemUIFont"].contains(family)
    }

    private static func selection(
        from rawValue: Any?,
        in text: AttributedString
    ) -> AttributedTextSelection {
        guard let map = rawValue as? [String: Any] else {
            return AttributedTextSelection()
        }
        if let offset = (map["insertionPoint"] as? NSNumber)?.intValue {
            guard !map.keys.contains("ranges") else { return AttributedTextSelection() }
            guard offset >= 0 else { return AttributedTextSelection() }
            return AttributedTextSelection(insertionPoint: text.index(atUTF16Offset: offset))
        }
        let rawRanges = map["ranges"] as? [[String: Any]]
        let pairs: [(Int, Int)]
        if let rawRanges {
            var decoded: [(Int, Int)] = []
            for range in rawRanges {
                guard let start = (range["start"] as? NSNumber)?.intValue,
                      let end = (range["end"] as? NSNumber)?.intValue,
                      start >= 0, end >= 0 else { return AttributedTextSelection() }
                decoded.append((start, end))
            }
            pairs = decoded
        } else {
            guard let start = (map["baseOffset"] as? NSNumber)?.intValue,
                  let end = (map["extentOffset"] as? NSNumber)?.intValue,
                  start >= 0, end >= 0 else { return AttributedTextSelection() }
            pairs = [(start, end)]
        }
        let ranges = pairs.map { start, end in
            let lower = text.index(atUTF16Offset: min(start, end))
            let upper = text.index(atUTF16Offset: max(start, end))
            return lower..<upper
        }
        guard !ranges.isEmpty else { return AttributedTextSelection() }
        return AttributedTextSelection(ranges: RangeSet(ranges))
    }

    private static func selectionMap(
        _ selection: AttributedTextSelection,
        in text: AttributedString
    ) -> [String: Any] {
        let indices = selection.indices(in: text)
        switch indices {
        case .insertionPoint(let index):
            let offset = text.utf16Offset(of: index)
            return ["insertionPoint": offset]
        case .ranges(let ranges):
            var encoded: [[String: Int]] = []
            for range in ranges.ranges {
                encoded.append([
                    "start": text.utf16Offset(of: range.lowerBound),
                    "end": text.utf16Offset(of: range.upperBound),
                ])
            }
            return ["ranges": encoded]
        }
    }

    private static func signature(_ value: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: [value], options: [.sortedKeys])) ?? Data()
        return data.base64EncodedString()
    }
}

private extension AttributedString {
    func index(atUTF16Offset requestedOffset: Int) -> AttributedString.Index {
        let value = String(characters)
        let limit = value.utf16.count
        var offset = min(limit, max(0, requestedOffset))
        while offset > 0 {
            let utf16Index = value.utf16.index(value.utf16.startIndex, offsetBy: offset)
            if let stringIndex = String.Index(utf16Index, within: value),
               let attributedIndex = AttributedString.Index(stringIndex, within: self) {
                return attributedIndex
            }
            offset -= 1
        }
        return startIndex
    }

    func utf16Offset(of index: AttributedString.Index) -> Int {
        let value = String(characters)
        guard let stringIndex = String.Index(index, within: value),
              let utf16Index = stringIndex.samePosition(in: value.utf16) else { return 0 }
        return value.utf16.distance(from: value.utf16.startIndex, to: utf16Index)
    }
}

private struct BloomNativePlainRichTextEditor: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    @State private var localText: String?
    @State private var revision = 0

    private var runs: [[String: Any]] { node.props["runs"] as? [[String: Any]] ?? [] }
    private var initialText: String { runs.compactMap { $0["text"] as? String }.joined() }
    private var text: Binding<String> {
        Binding(
            get: { localText ?? initialText },
            set: { value in
                localText = value
                revision = node.emit(model, "change", [["text": value]])
            })
    }

    var body: some View {
        if node.bool("readOnly") {
            readOnlyDocument
        } else {
            TextEditor(text: text)
                .disabled(!node.bool("enabled", true))
                .bloomOnChange(of: node.acknowledged(by: model)) { acknowledged in
                    if acknowledged >= revision { localText = nil }
                }
        }
    }

    @ViewBuilder private var readOnlyDocument: some View {
        if node.bool("selectable", true) {
            Text(initialText)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            Text(initialText)
                .textSelection(.disabled)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }
}
