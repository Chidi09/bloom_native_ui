import Foundation
import SwiftUI
import UIKit

/// Shared parser and builder for attributed text and markdown spans across
/// SwiftUI Text and UIKit UITextView.
enum BloomNativeRichTextHelper {
    static func textStyle(_ raw: String) -> UIFont.TextStyle {
        switch raw {
        case "largeTitle": return .largeTitle
        case "title": return .title1
        case "title2": return .title2
        case "title3": return .title3
        case "headline": return .headline
        case "subheadline": return .subheadline
        case "callout": return .callout
        case "footnote": return .footnote
        case "caption": return .caption1
        case "caption2": return .caption2
        default: return .body
        }
    }

    static func font(style: String, bold: Bool = false, italic: Bool = false) -> UIFont {
        var desc = UIFontDescriptor.preferredFontDescriptor(withTextStyle: textStyle(style))
        var traits = desc.symbolicTraits
        if bold { traits.insert(.traitBold) }
        if italic { traits.insert(.traitItalic) }
        if let modified = desc.withSymbolicTraits(traits) {
            desc = modified
        }
        return UIFont(descriptor: desc, size: 0)
    }

    static func uiColor(from number: NSNumber?) -> UIColor? {
        guard let n = number else { return nil }
        let v = UInt32(truncating: n)
        return UIColor(
            red: CGFloat((v >> 16) & 255) / 255.0,
            green: CGFloat((v >> 8) & 255) / 255.0,
            blue: CGFloat(v & 255) / 255.0,
            alpha: CGFloat((v >> 24) & 255) / 255.0
        )
    }

    static func buildAttributedString(
        props: [String: Any],
        defaultStyle: String = "body"
    ) -> AttributedString? {
        if let markdown = props["markdown"] as? String, !markdown.isEmpty {
            if let attr = try? AttributedString(
                markdown: markdown,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            ) {
                return attr
            }
        }
        guard let spans = props["spans"] as? [[String: Any]], !spans.isEmpty else {
            return nil
        }
        let mas = buildMutableAttributedString(spans: spans, defaultStyle: defaultStyle)
        return AttributedString(mas)
    }

    static func buildNSAttributedString(
        props: [String: Any],
        defaultStyle: String = "body"
    ) -> NSAttributedString? {
        if let markdown = props["markdown"] as? String, !markdown.isEmpty {
            if let attr = try? AttributedString(
                markdown: markdown,
                options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
            ) {
                return NSAttributedString(attr)
            }
        }
        guard let spans = props["spans"] as? [[String: Any]], !spans.isEmpty else {
            return nil
        }
        return buildMutableAttributedString(spans: spans, defaultStyle: defaultStyle)
    }

    static func buildMutableAttributedString(
        spans: [[String: Any]],
        defaultStyle: String = "body"
    ) -> NSMutableAttributedString {
        let result = NSMutableAttributedString()
        for span in spans {
            appendSpan(
                span,
                to: result,
                defaultStyle: defaultStyle,
                inheritedStyle: nil,
                inheritedBold: false,
                inheritedItalic: false,
                inheritedUnderline: false,
                inheritedStrikethrough: false,
                inheritedColor: nil,
                inheritedBgColor: nil,
                inheritedLink: nil
            )
        }
        return result
    }

    private static func appendSpan(
        _ span: [String: Any],
        to result: NSMutableAttributedString,
        defaultStyle: String,
        inheritedStyle: String?,
        inheritedBold: Bool,
        inheritedItalic: Bool,
        inheritedUnderline: Bool,
        inheritedStrikethrough: Bool,
        inheritedColor: UIColor?,
        inheritedBgColor: UIColor?,
        inheritedLink: Any?
    ) {
        let style = span["style"] as? String ?? inheritedStyle ?? defaultStyle
        let bold = (span["bold"] as? Bool) ?? inheritedBold
        let italic = (span["italic"] as? Bool) ?? inheritedItalic
        let underline = (span["underline"] as? Bool) ?? inheritedUnderline
        let strikethrough = (span["strikethrough"] as? Bool) ?? inheritedStrikethrough
        let color = uiColor(from: span["color"] as? NSNumber) ?? inheritedColor
        let bgColor = uiColor(from: span["backgroundColor"] as? NSNumber) ?? inheritedBgColor
        let link: Any? = {
            if let linkStr = span["link"] as? String, !linkStr.isEmpty {
                return URL(string: linkStr) ?? linkStr
            }
            return inheritedLink
        }()

        if let text = span["text"] as? String, !text.isEmpty {
            let f = font(style: style, bold: bold, italic: italic)
            var attrs: [NSAttributedString.Key: Any] = [.font: f]
            if let color = color { attrs[.foregroundColor] = color }
            if let bgColor = bgColor { attrs[.backgroundColor] = bgColor }
            if underline { attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue }
            if strikethrough { attrs[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
            if let link = link { attrs[.link] = link }
            result.append(NSAttributedString(string: text, attributes: attrs))
        }

        if let children = span["children"] as? [[String: Any]] {
            for child in children {
                appendSpan(
                    child,
                    to: result,
                    defaultStyle: defaultStyle,
                    inheritedStyle: style,
                    inheritedBold: bold,
                    inheritedItalic: italic,
                    inheritedUnderline: underline,
                    inheritedStrikethrough: strikethrough,
                    inheritedColor: color,
                    inheritedBgColor: bgColor,
                    inheritedLink: link
                )
            }
        }
    }
}
