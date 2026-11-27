import SwiftUI
import UIKit

struct BloomTreeControl: View {
    let node: BloomTreeNode
    let model: BloomPropsModel
    var namespace: Namespace.ID?
    @State private var localString: String?
    @State private var localNumber: Double?
    @State private var localBool: Bool?
    @State private var localRevision = 0
    @State private var focusEventRevision = 0
    @State private var suppressedFocusValue: Bool?
    @State private var lastFocusProp: Bool?
    @State private var queuedFocusProp: Bool?
    @FocusState private var hasFocus: Bool

    private var renderer: BloomTreeNodeView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace)
    }
    private var valueSignature: String {
        "\(node.acknowledged(by: model)):\(String(describing: node.props["value"] ?? NSNull()))"
    }
    private var focusSignature: String {
        "\(node.bool("focused")):\(node.acknowledged(by: model))"
    }
    private var text: Binding<String> {
        Binding(
            get: { localString ?? node.string("value") },
            set: {
                localString = $0
                localRevision = node.emit(model, "change", $0)
            })
    }
    private var boolean: Binding<Bool> {
        Binding(
            get: { localBool ?? node.bool("value") },
            set: {
                localBool = $0
                localRevision = node.emit(model, "change", $0)
            })
    }
    private var lower: Double { node.number("min", 0) }
    private var upper: Double { max(lower + 0.000001, node.number("max", 1)) }
    private var number: Binding<Double> {
        Binding(
            get: { min(max(localNumber ?? node.number("value"), lower), upper) },
            set: {
                localNumber = $0
                localRevision = node.emit(model, "change", $0)
            })
    }
    private var picker: Binding<Int> {
        Binding(
            get: {
                min(max(Int(localNumber ?? node.number("value")), 0), max(0, options.count - 1))
            },
            set: {
                if node.string("style") == "segmented" {
                    BloomHaptics.selection()
                }
                localNumber = Double($0)
                localRevision = node.emit(model, "select", $0)
            })
    }
    private var options: [String] { node.props["options"] as? [String] ?? [] }
    private var date: Binding<Date> {
        Binding(
            get: {
                let raw = Date(timeIntervalSince1970: (localNumber ?? node.number("value")) / 1000)
                return min(max(raw, minDate), maxDate)
            },
            set: {
                let value = $0.timeIntervalSince1970 * 1000
                localNumber = value
                localRevision = node.emit(model, "change", value)
            })
    }
    private var minDate: Date {
        (node.props["min"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue / 1000) }
            ?? .distantPast
    }
    private var maxDate: Date {
        max(
            minDate,
            (node.props["max"] as? NSNumber).map {
                Date(timeIntervalSince1970: $0.doubleValue / 1000)
            } ?? .distantFuture)
    }

    var body: some View {
        control.disabled(!node.bool("enabled", true))
            .onAppear {
                synchronizeFocusFromProps()
            }
            .bloomOnChange(of: focusSignature) { _ in
                synchronizeFocusFromProps()
            }
            .bloomOnChange(of: hasFocus) { value in
                guard suppressedFocusValue != value else {
                    suppressedFocusValue = nil
                    return
                }
                // If another focus transition overtook a programmatic one,
                // discard its suppression token and report the real state.
                suppressedFocusValue = nil
                focusEventRevision = node.emit(model, "focus", value)
            }
            .bloomOnChange(of: valueSignature) { _ in
                // An earlier Dart echo must not roll back a newer local edit.
                if node.acknowledged(by: model) >= localRevision {
                    localString = nil
                    localNumber = nil
                    localBool = nil
                }
            }
    }

    private func synchronizeFocusFromProps() {
        // Keep native focus (and an active IME composition) until Dart has
        // acknowledged the latest native focus event. This prevents an older
        // `focused` echo from immediately dismissing the keyboard.
        let requested = node.bool("focused")
        let propChanged = lastFocusProp.map { $0 != requested } ?? true
        lastFocusProp = requested
        let acknowledged = node.acknowledged(by: model)
        guard acknowledged >= focusEventRevision else {
            if propChanged { queuedFocusProp = requested }
            return
        }

        let pendingRequest = queuedFocusProp
        queuedFocusProp = nil
        let hadPendingNativeEvent = focusEventRevision > 0
        focusEventRevision = 0
        // An acknowledgement alone must not reset user focus when Dart leaves
        // the focus prop unchanged. Apply only a genuine prop change, or a
        // change that arrived while the preceding native event was pending.
        guard
            let valueToApply = pendingRequest
                ?? (propChanged || !hadPendingNativeEvent ? requested : nil),
            hasFocus != valueToApply
        else { return }
        suppressedFocusValue = valueToApply
        hasFocus = valueToApply
    }

    @ViewBuilder private var control: some View {
        switch node.type {
        case "button":
            buttonControl
        case "toggle": toggleControl
        case "slider": sliderControl
        case "stepper":
            Stepper(
                node.string("label"),
                value: Binding(
                    get: { number.wrappedValue },
                    set: {
                        BloomHaptics.selection()
                        number.wrappedValue = $0
                    }),
                in: lower...upper,
                step: max(0.000001, node.number("step", 1)))
        case "textField":
            field.textFieldStyle(.roundedBorder).keyboardType(keyboard)
                .disableAutocorrection(!node.bool("autocorrect", true))
                .onSubmit { node.emit(model, "submit", text.wrappedValue) }
        case "textEditor":
            if node.bool("readOnly") {
                if node.bool("selectable", true) {
                    Text(node.string("value")).textSelection(.enabled)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Text(node.string("value")).textSelection(.disabled)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
            } else {
                TextEditor(text: text)
                    .focused($hasFocus)
                    .modifier(BloomTreeTextInputOptions(node: node))
            }
        case "picker": styledPicker
        case "datePicker": styledDatePicker
        case "progress":
            if node.props["value"] != nil {
                ProgressView(node.string("label"), value: node.number("value"))
            } else if node.props["label"] != nil {
                ProgressView(node.string("label"))
            } else {
                ProgressView()
            }
        case "menu":
            Menu {
                renderer.children
            } label: {
                label
            }
        default: EmptyView()
        }
    }

    @ViewBuilder private var buttonControl: some View {
        buttonSizedControl.modifier(BloomButtonShapeSizing(shape: node.string("shape"), sizing: node.string("sizing")))
    }

    @ViewBuilder private var buttonSizedControl: some View {
        let styleName = node.string("style")
        let button = Button(role: role) {
            if role == .destructive {
                BloomHaptics.warning()
            } else if styleName == "borderedProminent" || styleName == "glassProminent" || styleName == "prominent" {
                BloomHaptics.impactLight()
            }
            node.emit(model, "press")
        } label: {
            label
        }
        if styleName == "borderedProminent" {
            button.buttonStyle(.borderedProminent)
                .controlSize(controlSize)
                .accessibilityLabel(node.string("label"))
        } else if node.string("style") == "glassProminent" {
            if #available(iOS 26.0, *) {
                button.buttonStyle(.glassProminent)
                    .controlSize(controlSize)
                    .accessibilityLabel(node.string("label"))
            } else {
                button.buttonStyle(.borderedProminent)
                    .controlSize(controlSize)
                    .accessibilityLabel(node.string("label"))
            }
        } else {
            button.bloomButtonStyle(buttonStyle).controlSize(controlSize)
                .accessibilityLabel(node.string("label"))
        }
    }

    @ViewBuilder private var toggleControl: some View {
        switch node.string("style", "automatic") {
        case "switch": Toggle(node.string("label"), isOn: boolean).toggleStyle(.switch)
        case "button": Toggle(node.string("label"), isOn: boolean).toggleStyle(.button)
        default: Toggle(node.string("label"), isOn: boolean).toggleStyle(.automatic)
        }
    }

    @ViewBuilder private var sliderControl: some View {
        if #available(iOS 26.0, *) {
            modernSlider
        } else if node.props["step"] != nil {
            Slider(
                value: number, in: lower...upper,
                step: max(0.000001, node.number("step", 1)),
                onEditingChanged: { node.emit(model, "editing", $0) }
            ) { Text(node.string("label")) }
        } else {
            Slider(
                value: number, in: lower...upper,
                onEditingChanged: { node.emit(model, "editing", $0) }
            ) { Text(node.string("label")) }
        }
    }

    @available(iOS 26.0, *)
    @ViewBuilder private var modernSlider: some View {
        let neutralValue = (node.props["neutralValue"] as? NSNumber)?.doubleValue
        let enabledBounds = sliderEnabledBounds
        if let step = node.props["step"] as? NSNumber {
            Slider(
                value: number, in: lower...upper,
                step: max(0.000001, step.doubleValue),
                neutralValue: neutralValue,
                enabledBounds: enabledBounds,
                label: { Text(node.string("label")) },
                tick: { value in tick(for: value) },
                onEditingChanged: { node.emit(model, "editing", $0) }
            )
            .sliderThumbVisibility(node.bool("showsThumb", true) ? .visible : .hidden)
        } else {
            Slider(
                value: number, in: lower...upper,
                neutralValue: neutralValue,
                enabledBounds: enabledBounds,
                label: { Text(node.string("label")) },
                ticks: {
                    SliderTickContentForEach(sliderTicks.map(\.value), id: \.self) { value in
                        tick(for: value) ?? SliderTick(value)
                    }
                },
                onEditingChanged: { node.emit(model, "editing", $0) }
            )
            .sliderThumbVisibility(node.bool("showsThumb", true) ? .visible : .hidden)
        }
    }

    private var sliderEnabledBounds: ClosedRange<Double>? {
        guard let min = node.props["enabledMin"] as? NSNumber,
            let max = node.props["enabledMax"] as? NSNumber
        else { return nil }
        return min.doubleValue...max.doubleValue
    }

    private var sliderTicks: [(value: Double, label: String)] {
        (node.props["ticks"] as? [[String: Any]] ?? []).compactMap { item in
            guard let value = (item["value"] as? NSNumber)?.doubleValue,
                let label = item["label"] as? String
            else { return nil }
            return (value, label)
        }
    }

    @available(iOS 26.0, *)
    private func tick(for value: Double) -> SliderTick<Double>? {
        sliderTicks.first(where: { abs($0.value - value) < 0.000001 })
            .map { SliderTick($0.label, $0.value) }
    }

    @ViewBuilder private var label: some View {
        if node.slots["label"] != nil {
            renderer.child("label")
        } else if let icon = node.props["icon"] as? String {
            Label(node.string("label"), systemImage: icon)
        } else {
            Text(node.string("label"))
        }
    }
    @ViewBuilder private var field: some View {
        if node.bool("secure") {
            SecureField(node.string("placeholder"), text: text)
                .focused($hasFocus)
                .modifier(BloomTreeTextInputOptions(node: node))
        } else if #available(iOS 16.0, *), node.string("axis") == "vertical" {
            TextField(
                node.string("placeholder"), text: text,
                axis: node.string("axis") == "vertical" ? .vertical : .horizontal
            )
            .focused($hasFocus)
            .modifier(BloomTreeTextInputOptions(node: node))
        } else {
            TextField(node.string("placeholder"), text: text)
                .focused($hasFocus)
                .modifier(BloomTreeTextInputOptions(node: node))
        }
    }
    private var pickerView: some View {
        Picker(node.string("label"), selection: picker) {
            ForEach(options.indices, id: \.self) { Text(options[$0]).tag($0) }
        }
    }
    @ViewBuilder private var styledPicker: some View {
        switch node.string("style") {
        case "segmented": pickerView.pickerStyle(.segmented)
        case "wheel": pickerView.pickerStyle(.wheel)
        default: pickerView.pickerStyle(.menu)
        }
    }
    private var datePickerView: some View {
        DatePicker(
            node.string("label"), selection: date, in: minDate...maxDate,
            displayedComponents: node.bool("includeTime") ? [.date, .hourAndMinute] : [.date])
    }
    @ViewBuilder private var styledDatePicker: some View {
        switch node.string("style") {
        case "graphical": datePickerView.datePickerStyle(.graphical)
        case "wheel": datePickerView.datePickerStyle(.wheel)
        default: datePickerView.datePickerStyle(.compact)
        }
    }
    private var role: ButtonRole? {
        switch node.string("role") {
        case "destructive": return .destructive
        case "cancel": return .cancel
        default: return nil
        }
    }
    private var buttonStyle: String {
        switch node.string("style") {
        case "prominent": return "prominent"
        case "glassProminent": return "glass"
        case "plain": return "plain"
        case "automatic": return "automatic"
        case "bordered": return "bordered"
        default: return "glass"
        }
    }
    private var controlSize: ControlSize {
        switch node.string("size") {
        case "mini": return .mini
        case "small": return .small
        case "large": return .large
        case "extraLarge":
            if #available(iOS 26.0, *) { return .extraLarge }
            return .large
        default: return .regular
        }
    }
    private var keyboard: UIKeyboardType {
        switch node.string("keyboard") {
        case "email": return .emailAddress
        case "url": return .URL
        case "number": return .numberPad
        case "decimal": return .decimalPad
        case "phone": return .phonePad
        default: return .default
        }
    }
}

private struct BloomTreeTextInputOptions: ViewModifier {
    let node: BloomTreeNode
    func body(content: Content) -> some View {
        let configured = content
            .keyboardType(keyboard)
            .disableAutocorrection(!node.bool("autocorrect", true))
            .textInputAutocapitalization(capitalization)
            .textContentType(contentType)
            .submitLabel(submitLabel)
        if #available(iOS 18.0, *) {
            configured.writingToolsBehavior(writingToolsBehavior)
        } else {
            configured
        }
    }

    @available(iOS 18.0, *)
    private var writingToolsBehavior: WritingToolsBehavior {
        switch node.string("writingToolsBehavior") {
        case "complete": return .complete
        case "limited": return .limited
        case "disabled": return .disabled
        default: return .automatic
        }
    }

    private var keyboard: UIKeyboardType {
        switch node.string("keyboard") {
        case "email": .emailAddress
        case "url": .URL
        case "number": .numberPad
        case "decimal": .decimalPad
        case "phone": .phonePad
        default: .default
        }
    }

    private var capitalization: TextInputAutocapitalization? {
        switch node.string("capitalization", "sentences") {
        case "none": .never
        case "words": .words
        case "characters": .characters
        case "sentences": .sentences
        default: nil
        }
    }

    private var contentType: UITextContentType? {
        switch node.string("contentType") {
        case "username": .username
        case "password": .password
        case "newPassword": .newPassword
        case "oneTimeCode": .oneTimeCode
        case "emailAddress": .emailAddress
        case "url": .URL
        case "name": .name
        case "givenName": .givenName
        case "familyName": .familyName
        case "telephoneNumber": .telephoneNumber
        default: nil
        }
    }

    private var submitLabel: SubmitLabel {
        switch node.string("submitLabel", "done") {
        case "go": .go
        case "send": .send
        case "join": .join
        case "route": .route
        case "search": .search
        case "return": .return
        case "next": .next
        case "continue": .continue
        default: .done
        }
    }
}


private struct BloomButtonShapeSizing: ViewModifier {
    let shape: String
    let sizing: String

    @ViewBuilder private func shaped(_ content: Content) -> some View {
        if #available(iOS 17.0, *) {
            switch shape {
            case "capsule": content.buttonBorderShape(.capsule)
            case "roundedRectangle": content.buttonBorderShape(.roundedRectangle)
            case "circle": content.buttonBorderShape(.circle)
            default: content
            }
        } else {
            content
        }
    }

    func body(content: Content) -> some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *), sizing == "fitted" || sizing == "flexible" {
                shaped(content).buttonSizing(sizing == "flexible" ? .flexible : .fitted)
            } else {
                shaped(content)
            }
        #else
            shaped(content)
        #endif
    }
}
