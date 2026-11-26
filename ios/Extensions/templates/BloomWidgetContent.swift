import Foundation
import AppIntents
import SwiftUI

/// Renders the static, codec-safe node payload shared by the Bloom host app.
/// This file intentionally has no Flutter or plugin dependency.
enum BloomNativeWidgetContentRenderer {
    static func render(_ node: [String: Any]) -> AnyView {
        guard let type = node["type"] as? String else { return AnyView(EmptyView()) }
        let props = node["props"] as? [String: Any] ?? [:]
        let children = node["children"] as? [[String: Any]] ?? []
        let slots = node["slots"] as? [String: [String: Any]] ?? [:]
        func content() -> AnyView { render(slots["content"] ?? [:]) }
        func childViews() -> [AnyView] { children.map(render) }

        switch type {
        case "text":
            let foreground =
                color(props["color"])
                ?? (props["secondary"] as? Bool == true ? Color.secondary : Color.primary)
            let lines = (props["maxLines"] as? Int).map { max(1, $0) }
            return AnyView(
                Text(props["text"] as? String ?? "")
                    .font(textFont(props["style"] as? String ?? "body"))
                    .fontWeight((props["bold"] as? Bool ?? false) ? .bold : nil)
                    .foregroundColor(foreground)
                    .lineLimit(lines)
            )
        case "symbol":
            let name = props["name"] as? String ?? "sparkles"
            let size = CGFloat((props["size"] as? NSNumber)?.doubleValue ?? 24)
            let image = Image(systemName: name).font(.system(size: size))
            if let color = color(props["color"]) {
                let colored = image.foregroundColor(color)
                if let label = props["accessibilityLabel"] as? String {
                    return AnyView(colored.accessibilityLabel(label))
                }
                return AnyView(colored.accessibilityHidden(true))
            }
            if let label = props["accessibilityLabel"] as? String {
                return AnyView(image.accessibilityLabel(label))
            }
            return AnyView(image.accessibilityHidden(true))
        case "row":
            return AnyView(
                HStack(spacing: spacing(props["spacing"], fallback: 12)) {
                    ForEach(Array(childViews().enumerated()), id: \.offset) { _, view in view }
                })
        case "column":
            return AnyView(
                VStack(
                    alignment: horizontalAlignment(props["alignment"] as? String ?? "leading"),
                    spacing: spacing(props["spacing"], fallback: 12)
                ) {
                    ForEach(Array(childViews().enumerated()), id: \.offset) { _, view in view }
                })
        case "stack":
            return AnyView(
                ZStack {
                    ForEach(Array(childViews().enumerated()), id: \.offset) { _, view in view }
                })
        case "spacer":
            let minimum = (props["minLength"] as? NSNumber).map { CGFloat($0.doubleValue) }
            return AnyView(Spacer(minLength: minimum))
        case "divider":
            return AnyView(Divider())
        case "padding":
            return AnyView(content().padding(number(props["all"], fallback: 16)))
        case "frame":
            let width = optionalNumber(props["width"])
            let height = optionalNumber(props["height"])
            let expandWidth = props["expandWidth"] as? Bool == true
            let expandHeight = props["expandHeight"] as? Bool == true
            return AnyView(
                content()
                    .frame(width: width, height: height)
                    .frame(
                        maxWidth: expandWidth ? .infinity : nil,
                        maxHeight: expandHeight ? .infinity : nil,
                        alignment: alignment(props["alignment"] as? String ?? "center")
                    ))
        case "background":
            return AnyView(content().background(color(props["color"]) ?? .clear))
        case "tint":
            return AnyView(content().tint(color(props["color"]) ?? .accentColor))
        case "link":
            guard let rawURL = props["url"] as? String, let url = URL(string: rawURL) else {
                return AnyView(EmptyView())
            }
            return AnyView(Link(props["title"] as? String ?? "Open", destination: url))
        case "progress":
            let label = props["label"] as? String ?? ""
            if let value = optionalNumber(props["value"]) {
                return AnyView(ProgressView(value: value) { Text(label) })
            }
            return AnyView(ProgressView { Text(label) })
        case "gauge":
            guard #available(iOS 16.0, *) else { return AnyView(EmptyView()) }
            let minimum = number(props["min"], fallback: 0)
            let maximum = max(minimum + 0.000001, number(props["max"], fallback: 1))
            let value = min(max(number(props["value"], fallback: minimum), minimum), maximum)
            let gauge = Gauge(value: value, in: minimum...maximum) {
                Text(props["label"] as? String ?? "")
            } currentValueLabel: {
                Text(props["currentValueLabel"] as? String ?? "")
            }
            switch props["style"] as? String ?? "linear" {
            case "accessoryCircular": return AnyView(gauge.gaugeStyle(.accessoryCircular))
            case "accessoryLinear": return AnyView(gauge.gaugeStyle(.accessoryLinear))
            default: return AnyView(gauge.gaugeStyle(.linearCapacity))
            }
        case "asyncImage":
            guard let name = props["assetName"] as? String, !name.isEmpty else {
                return AnyView(EmptyView())
            }
            let image = Image(name, bundle: .main)
            let width = optionalNumber(props["width"])
            let height = optionalNumber(props["height"])
            let resizable = props["resizable"] as? Bool ?? true
            let framed =
                resizable
                ? AnyView(image.resizable().scaledToFit().frame(width: width, height: height))
                : AnyView(image.frame(width: width, height: height))
            if let label = props["accessibilityLabel"] as? String {
                return AnyView(framed.accessibilityLabel(label))
            }
            return framed
        case "widgetButton":
            let label = widgetActionLabel(props)
            guard #available(iOS 17.0, *),
                let actionID = props["actionId"] as? String,
                !actionID.isEmpty
            else { return label }
            let payload = props["payload"] as? [String: Any] ?? [:]
            guard let data = try? JSONSerialization.data(
                withJSONObject: payload, options: [.sortedKeys]),
                let payloadJSON = String(data: data, encoding: .utf8)
            else { return label }
            if props["activityIntent"] as? Bool == true {
                return AnyView(
                    Button(intent: BloomNativeActivityActionIntent(
                        actionID: actionID, payloadJSON: payloadJSON)) {
                        label
                    })
            }
            return AnyView(
                Button(intent: BloomNativeWidgetActionIntent(
                    actionID: actionID, payloadJSON: payloadJSON)) {
                    label
                })
        case "widgetToggle":
            let key = props["sharedKey"] as? String ?? ""
            let fallbackValue = props["value"] as? Bool ?? false
            let value = UserDefaults(suiteName: BloomWidgetTemplateConfiguration.appGroupIdentifier)?
                .object(forKey: key) as? Bool ?? fallbackValue
            guard #available(iOS 17.0, *), !key.isEmpty else {
                return AnyView(
                    HStack(spacing: 8) {
                        widgetActionLabel(props)
                        Spacer(minLength: 4)
                        Image(systemName: value ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(value ? .accentColor : .secondary)
                    })
            }
            if props["activityIntent"] as? Bool == true {
                return AnyView(
                    Toggle(
                        isOn: value,
                        intent: BloomNativeActivitySetBooleanIntent(key: key)
                    ) {
                        widgetActionLabel(props)
                    })
            }
            return AnyView(
                Toggle(
                    isOn: value,
                    intent: BloomNativeWidgetSetBooleanIntent(key: key)
                ) {
                    widgetActionLabel(props)
                })
        default:
            // Old or manually edited snapshots may contain unsupported nodes.
            return AnyView(EmptyView())
        }
    }

    private static func widgetActionLabel(_ props: [String: Any]) -> AnyView {
        let title = props["title"] as? String ?? ""
        if let systemImage = props["systemImage"] as? String, !systemImage.isEmpty {
            return AnyView(Label(title, systemImage: systemImage))
        }
        return AnyView(Text(title))
    }

    private static func textFont(_ style: String) -> Font {
        switch style {
        case "largeTitle": return .largeTitle
        case "title": return .title
        case "title2": return .title2
        case "title3": return .title3
        case "headline": return .headline
        case "subheadline": return .subheadline
        case "callout": return .callout
        case "footnote": return .footnote
        case "caption": return .caption
        case "caption2": return .caption2
        default: return .body
        }
    }

    private static func color(_ raw: Any?) -> Color? {
        guard let value = raw as? NSNumber else { return nil }
        let argb = value.uint32Value
        return Color(
            .sRGB,
            red: Double((argb >> 16) & 0xff) / 255,
            green: Double((argb >> 8) & 0xff) / 255,
            blue: Double(argb & 0xff) / 255,
            opacity: Double((argb >> 24) & 0xff) / 255
        )
    }

    private static func spacing(_ raw: Any?, fallback: Double) -> CGFloat {
        CGFloat((raw as? NSNumber)?.doubleValue ?? fallback)
    }

    private static func number(_ raw: Any?, fallback: Double) -> Double {
        (raw as? NSNumber)?.doubleValue ?? fallback
    }

    private static func optionalNumber(_ raw: Any?) -> CGFloat? {
        (raw as? NSNumber).map { CGFloat($0.doubleValue) }
    }

    private static func horizontalAlignment(_ name: String) -> HorizontalAlignment {
        switch name {
        case "center": return .center
        case "trailing": return .trailing
        default: return .leading
        }
    }

    private static func alignment(_ name: String) -> Alignment {
        switch name {
        case "leading": return .leading
        case "trailing": return .trailing
        default: return .center
        }
    }
}
