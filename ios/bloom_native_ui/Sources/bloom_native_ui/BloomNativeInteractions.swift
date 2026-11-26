import SwiftUI
import UIKit

@MainActor
func bloomInteractionView(
    node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?
) -> AnyView? {
    switch node.type {
    case "nativeTextView": return AnyView(BloomNativeTextView(node: node, model: model))
    case "nativeMenuBar":
        return AnyView(
            BloomNativeMenuBarHost(node: node, model: model)
                .frame(width: 0, height: 0)
                .accessibilityHidden(true))
    case "nativeStatusBar":
        return AnyView(BloomNativeStatusBar(node: node, model: model, namespace: namespace))
    default: return nil
    }
}

private struct BloomNativeStatusBar: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    let namespace: Namespace.ID?

    private var content: AnyView {
        AnyView(
            BloomTreeNodeView(
                node: node.slots["content"] ?? BloomTreeNode([:]),
                model: model,
                namespace: namespace))
    }

    @ViewBuilder var body: some View {
        content.statusBarHidden(!node.bool("visible", true))
            .onAppear { publish(active: true) }
            .bloomOnChange(of: preferenceSignature) { _ in publish(active: true) }
            .onDisappear { publish(active: false) }
    }
    private func publish(active: Bool) {
        // Flutter's parent controller owns the real status bar. SwiftUI's
        // embedded hosting controller cannot override that parent's preference.
        var payload: [String: Any] = ["id": node.id, "active": active]
        if let visible = node.props["visible"] as? Bool { payload["visible"] = visible }
        if let hidden = node.props["homeIndicatorAutoHidden"] as? Bool {
            payload["homeIndicatorAutoHidden"] = hidden
        }
        model.emit("systemUi", payload)
    }

    private var preferenceSignature: String {
        "\(String(describing: node.props["visible"]))|\(String(describing: node.props["homeIndicatorAutoHidden"]))"
    }

}

private struct BloomNativeTextView: UIViewRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(node: node, model: model) }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView(frame: .zero)
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.isScrollEnabled = node.bool("scrollEnabled", true)
        view.isEditable = node.bool("editable")
        view.isSelectable = node.bool("selectable", true)
        view.adjustsFontForContentSizeCategory = true
        view.font = UIFont.preferredFont(forTextStyle: textStyle(node.string("style", "body")))
        view.accessibilityLabel =
            node.string("accessibilityLabel").isEmpty
            ? nil : node.string("accessibilityLabel")
        configureDetectors(view)
        configureMenu(view)
        applyWritingToolsBehavior(view)
        if let attr = BloomNativeRichTextHelper.buildNSAttributedString(
            props: node.props,
            defaultStyle: node.string("style", "body")
        ) {
            view.attributedText = attr
            context.coordinator.lastValue = attr.string
        } else {
            view.text = node.string("value")
            context.coordinator.lastValue = node.string("value")
        }
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.node = node
        coordinator.model = model
        view.isEditable = node.bool("editable")
        view.isSelectable = node.bool("selectable", true)
        view.isScrollEnabled = node.bool("scrollEnabled", true)
        view.adjustsFontForContentSizeCategory = true
        view.font = UIFont.preferredFont(forTextStyle: textStyle(node.string("style", "body")))
        view.accessibilityLabel =
            node.string("accessibilityLabel").isEmpty
            ? nil : node.string("accessibilityLabel")
        applyWritingToolsBehavior(view)
        configureDetectors(view)
        configureMenu(view)

        if let attr = BloomNativeRichTextHelper.buildNSAttributedString(
            props: node.props,
            defaultStyle: node.string("style", "body")
        ) {
            if view.attributedText != attr,
                node.acknowledged(by: model) >= coordinator.lastChangeRevision
            {
                let selection = view.selectedRange
                let length = attr.length
                view.attributedText = attr
                view.selectedRange = NSRange(
                    location: min(selection.location, length),
                    length: min(selection.length, max(0, length - selection.location)))
                coordinator.lastValue = attr.string
            }
        } else {
            let incoming = node.string("value")
            if incoming != coordinator.lastValue,
                node.acknowledged(by: model) >= coordinator.lastChangeRevision
            {
                let selection = view.selectedRange
                view.text = incoming
                view.selectedRange = NSRange(
                    location: min(selection.location, (incoming as NSString).length),
                    length: min(
                        selection.length, max(0, (incoming as NSString).length - selection.location)))
                coordinator.lastValue = incoming
            }
        }
    }

    private func applyWritingToolsBehavior(_ view: UITextView) {
        if #available(iOS 18.0, *) {
            switch node.string("writingToolsBehavior") {
            case "complete": view.writingToolsBehavior = .complete
            case "limited": view.writingToolsBehavior = .limited
            case "disabled": view.writingToolsBehavior = .none
            default: view.writingToolsBehavior = .default
            }
        }
    }

    private func configureDetectors(_ view: UITextView) {
        guard node.bool("dataDetectorsEnabled", true), node.bool("selectable", true),
            !node.bool("editable")
        else {
            view.dataDetectorTypes = []
            return
        }
        let names = Set(node.props["dataDetectors"] as? [String] ?? [])
        var types: UIDataDetectorTypes = []
        if names.contains("link") { types.insert(.link) }
        if names.contains("phoneNumber") { types.insert(.phoneNumber) }
        if names.contains("address") { types.insert(.address) }
        if names.contains("calendarEvent") { types.insert(.calendarEvent) }
        view.dataDetectorTypes = types
    }

    private func configureMenu(_ view: UITextView) {
        let actions = node.props["editMenuActions"] as? [[String: Any]] ?? []
        view.accessibilityIdentifier = node.id
        // The UITextView delegate provides these additions alongside UIKit's
        // standard Copy/Select/Lookup actions on iOS 16 and later.
        view.tag = actions.count
    }

    private func textStyle(_ raw: String) -> UIFont.TextStyle {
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

    final class Coordinator: NSObject, UITextViewDelegate {
        var node: BloomTreeNode
        var model: BloomPropsModel
        var lastValue = ""
        var lastChangeRevision = 0

        init(node: BloomTreeNode, model: BloomPropsModel) {
            self.node = node
            self.model = model
        }

        func textViewDidChange(_ textView: UITextView) {
            lastValue = textView.text ?? ""
            lastChangeRevision = node.emit(model, "change", lastValue)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            let text = textView.text as NSString? ?? "" as NSString
            let ranges: [NSRange]
            if #available(iOS 26.0, *) {
                ranges = textView.selectedRanges
            } else {
                ranges = [textView.selectedRange]
            }
            let selections: [[String: Any]] = ranges.map { range in
                let location = min(range.location, text.length)
                let length = min(range.length, text.length - location)
                return [
                    "location": location,
                    "length": length,
                    "text": text.substring(with: NSRange(location: location, length: length)),
                ]
            }
            node.emit(model, "selection", selections)
        }

        func textView(
            _ textView: UITextView,
            shouldInteractWith URL: URL,
            in characterRange: NSRange,
            interaction: UITextItemInteraction
        ) -> Bool {
            node.emit(model, "link", URL.absoluteString)
            return true
        }

        @available(iOS 16.0, *)
        func textView(
            _ textView: UITextView,
            editMenuForTextIn range: NSRange,
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            customEditMenu(suggestedActions: suggestedActions)
        }

        @available(iOS 26.0, *)
        func textView(
            _ textView: UITextView,
            editMenuForTextInRanges ranges: [NSValue],
            suggestedActions: [UIMenuElement]
        ) -> UIMenu? {
            customEditMenu(suggestedActions: suggestedActions)
        }

        private func customEditMenu(suggestedActions: [UIMenuElement]) -> UIMenu? {
            let customActions = node.props["editMenuActions"] as? [[String: Any]] ?? []
            let additions = customActions.compactMap { item -> UIAction? in
                guard let id = item["id"] as? String,
                    let title = item["title"] as? String
                else { return nil }
                let image = (item["systemImage"] as? String).flatMap(UIImage.init(systemName:))
                return UIAction(title: title, image: image) { [weak self] _ in
                    guard let self else { return }
                    self.node.emit(self.model, "editAction", id)
                }
            }
            guard !additions.isEmpty else { return nil }
            return UIMenu(children: suggestedActions + additions)
        }

        @available(iOS 17.0, *)
        func textView(
            _ textView: UITextView,
            primaryActionFor textItem: UITextItem,
            defaultAction: UIAction
        ) -> UIAction? {
            guard case .link(let url) = textItem.content else { return defaultAction }
            return UIAction(title: defaultAction.title, image: defaultAction.image) {
                [weak self] _ in
                guard let self else { return }
                self.node.emit(self.model, "link", url.absoluteString)
                UIApplication.shared.open(url)
            }
        }
    }
}

@MainActor
protocol BloomMenuContributor: AnyObject {
    var bloomMenuNamespace: String { get }
    func bloomMenuElements(action: Selector) -> [UIMenu]
    func bloomKeyCommands(action: Selector) -> [UIKeyCommand]
    func performBloomCommand(id: String)
}

private struct BloomNativeMenuBarHost: UIViewControllerRepresentable {
    let node: BloomTreeNode
    let model: BloomPropsModel

    func makeUIViewController(context: Context) -> BloomMenuBarController {
        let controller = BloomMenuBarController()
        controller.view.backgroundColor = .clear
        controller.view.isUserInteractionEnabled = false
        controller.update(node: node, model: model)
        return controller
    }

    func updateUIViewController(_ controller: BloomMenuBarController, context: Context) {
        controller.update(node: node, model: model)
    }

    static func dismantleUIViewController(_ controller: BloomMenuBarController, coordinator: ()) {
        controller.cleanup()
    }
}

@MainActor
final class BloomMenuBarController: UIViewController, BloomMenuContributor {
    private var node: BloomTreeNode?
    private weak var model: BloomPropsModel?
    private var namespace = ""
    var bloomMenuNamespace: String { namespace }

    override func loadView() {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        self.view = view
    }

    func update(node: BloomTreeNode, model: BloomPropsModel) {
        self.node = node
        self.model = model
        namespace = node.string("namespace")
        if #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad {
            UIMenuSystem.main.setNeedsRebuild()
        }
    }

    func cleanup() {
        node = nil
        model = nil
        if #available(iOS 26.0, *), UIDevice.current.userInterfaceIdiom == .pad {
            UIMenuSystem.main.setNeedsRebuild()
        }
    }

    func bloomMenuElements(action: Selector) -> [UIMenu] {
        guard UIDevice.current.userInterfaceIdiom == .pad,
            #available(iOS 26.0, *),
            let node, !namespace.isEmpty
        else { return [] }
        let menus = node.children.compactMap { child -> UIMenu? in
            guard child.type == "menuBarMenu" else { return nil }
            var actions: [UIMenuElement] = []
            for command in child.children where command.type == "menuBarCommand" {
                let modifiers = keyModifiers(command.props["modifiers"] as? [String] ?? [])
                let id = command.string("id")
                let image =
                    command.string("systemImage").isEmpty
                    ? nil : UIImage(systemName: command.string("systemImage"))
                if let input = command.props["shortcut"] as? String, !input.isEmpty {
                    let keyCommand = UIKeyCommand(
                            title: command.string("title"), image: image,
                            action: action, input: input, modifierFlags: modifiers,
                            propertyList: ["namespace": namespace, "id": id],
                            attributes: command.bool("enabled", true) ? [] : .disabled)
                    keyCommand.wantsPriorityOverSystemBehavior = command.bool("priority")
                    actions.append(keyCommand)
                } else {
                    actions.append(
                        UIAction(
                            title: command.string("title"), image: image,
                            attributes: command.bool("enabled", true) ? [] : .disabled
                        ) { [weak self] _ in
                            self?.performBloomCommand(id: id)
                        })
                }
            }
            guard !actions.isEmpty else { return nil }
            return UIMenu(
                title: child.string("title"),
                image: child.string("systemImage").isEmpty
                    ? nil : UIImage(systemName: child.string("systemImage")),
                identifier: UIMenu.Identifier(
                    "dev.bloom.native.\(namespace).\(child.string("id"))"),
                children: actions)
        }
        return menus
    }

    func bloomKeyCommands(action: Selector) -> [UIKeyCommand] {
        guard UIDevice.current.userInterfaceIdiom == .pad,
            #available(iOS 26.0, *), let node
        else { return [] }
        return node.children.flatMap(\.children).compactMap { command in
            guard command.type == "menuBarCommand",
                command.bool("enabled", true),
                let input = command.props["shortcut"] as? String,
                !input.isEmpty
            else { return nil }
            let keyCommand = UIKeyCommand(
                title: command.string("title"), action: action,
                input: input,
                modifierFlags: keyModifiers(command.props["modifiers"] as? [String] ?? []),
                propertyList: ["namespace": namespace, "id": command.string("id")])
            keyCommand.wantsPriorityOverSystemBehavior = command.bool("priority")
            return keyCommand
        }
    }

    func performBloomCommand(id: String) {
        guard
            let command = node?.children.flatMap(\.children).first(where: {
                $0.type == "menuBarCommand" && $0.string("id") == id
            }), command.bool("enabled", true), let node, let model
        else { return }
        node.emit(model, "command", id)
    }

    private func keyModifiers(_ values: [String]) -> UIKeyModifierFlags {
        var result: UIKeyModifierFlags = []
        if values.contains("command") { result.insert(.command) }
        if values.contains("shift") { result.insert(.shift) }
        if values.contains("alternate") { result.insert(.alternate) }
        if values.contains("control") { result.insert(.control) }
        return result
    }
}
