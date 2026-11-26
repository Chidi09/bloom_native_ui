import Flutter
import SwiftUI
import TipKit
import Translation

/// Returns native TipKit and translation presentation components, if matched.
/// The tree renderer calls this before falling through to its generic nodes.
func bloomNativeTipsTranslationView(
  node: BloomTreeNode,
  model: BloomPropsModel,
  namespace: Namespace.ID?
) -> AnyView? {
  switch node.type {
  case "tipView":
    if #available(iOS 17.0, *) {
      return AnyView(BloomNativeTipView(node: node, model: model))
    }
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "TipKit TipView",
      minimumIOSVersion: 17
    )
  case "popoverTip":
    let content = AnyView(
      BloomTreeNodeView(node: node.slots["content"] ?? BloomTreeNode([:]),
                        model: model,
                        namespace: namespace))
    if #available(iOS 17.0, *) {
      return AnyView(
        BloomNativePopoverTipView(node: node, model: model, namespace: namespace))
    }
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "TipKit popoverTip",
      minimumIOSVersion: 17,
      content: content
    )
  case "translationPresentation":
    let content = AnyView(
      BloomTreeNodeView(node: node.slots["content"] ?? BloomTreeNode([:]),
                        model: model,
                        namespace: namespace))
    if #available(iOS 17.4, *) {
      return AnyView(BloomTreeTranslationPresentation(node: node, model: model, namespace: namespace))
    }
    return bloomUnsupportedComponent(
        node: node,
        model: model,
        feature: "SwiftUI translation presentation",
        minimumIOSVersion: 17,
        minimumIOSMinorVersion: 4,
        content: content
    )
  default:
    return nil
  }
}

/// Handles the explicit Dart request to configure TipKit. The host may instead
/// call `Tips.configure(...)` natively when it needs custom datastore options.
func bloomConfigureTips(_ arguments: Any?, result: @escaping FlutterResult) {
  guard let values = arguments as? [String: Any],
        let frequency = values["frequency"] as? String else {
    result(FlutterError(
      code: "invalid_arguments",
      message: "Expected a TipKit display frequency.",
      details: nil
    ))
    return
  }

  guard ["immediate", "hourly", "daily", "weekly"].contains(frequency) else {
    result(FlutterError(
      code: "invalid_arguments",
      message: "Unknown TipKit display frequency '\(frequency)'.",
      details: nil
    ))
    return
  }

  guard #available(iOS 17.0, *) else {
    result(FlutterError(
      code: "unavailable",
      message: "TipKit configuration requires iOS 17.0 or later.",
      details: ["feature": "TipKit", "minimumOSVersion": "17.0"]
    ))
    return
  }

  Task { @MainActor in
    let displayFrequency: Tips.ConfigurationOption.DisplayFrequency
    switch frequency {
    case "immediate": displayFrequency = .immediate
    case "hourly": displayFrequency = .hourly
    case "weekly": displayFrequency = .weekly
    default: displayFrequency = .daily
    }
    do {
      try Tips.configure([.displayFrequency(displayFrequency)])
      result(nil)
    } catch {
      result(FlutterError(
        code: "tips_configuration_failed",
        message: error.localizedDescription,
        details: nil
      ))
    }
  }
}

@available(iOS 17.4, *)
private struct BloomTreeTranslationPresentation: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  let namespace: Namespace.ID?
  @State private var localPresented: Bool?
  @State private var localRevision = 0

  private var content: BloomTreeNodeView {
    BloomTreeNodeView(
      node: node.slots["content"] ?? BloomTreeNode([:]),
      model: model,
      namespace: namespace
    )
  }

  private var presented: Binding<Bool> {
    Binding(
      get: { localPresented ?? node.bool("isPresented") },
      set: { value in
        localPresented = value
        localRevision = node.emit(model, "presentationChanged", value)
      }
    )
  }

  private var replacementAction: ((String) -> Void)? {
    guard node.bool("hasReplacementHandler") else { return nil }
    return { replacement in node.emit(model, "replacement", replacement) }
  }

  private var presentationSignature: String {
    "\(node.bool("isPresented")):\(node.acknowledged(by: model))"
  }

  var body: some View {
    content.translationPresentation(
      isPresented: presented,
      text: node.string("text"),
      replacementAction: replacementAction
    )
    .bloomOnChange(of: presentationSignature) { _ in
      if node.acknowledged(by: model) >= localRevision {
        localPresented = nil
      }
    }
  }
}

@available(iOS 17.0, *)
private struct BloomNativeTipView: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel

  private var tip: BloomTreeTip {
    BloomTreeTip(node: node)
  }

  var body: some View {
    if #available(iOS 18.0, *) {
      TipView(AnyTip(tip), action: dispatchAction)
    } else {
      TipView(tip, action: dispatchAction)
    }
  }

  private func dispatchAction(_ action: Tips.Action) {
    node.emit(model, "action", action.id)
  }
}

@available(iOS 17.0, *)
private struct BloomNativePopoverTipView: View {
  let node: BloomTreeNode
  @ObservedObject var model: BloomPropsModel
  let namespace: Namespace.ID?

  private var content: BloomTreeNodeView {
    BloomTreeNodeView(
      node: node.slots["content"] ?? BloomTreeNode([:]),
      model: model,
      namespace: namespace
    )
  }

  private var tip: BloomTreeTip {
    BloomTreeTip(node: node)
  }

  var body: some View {
    if #available(iOS 18.0, *) {
      content.popoverTip(AnyTip(tip), arrowEdge: arrowEdge, action: dispatchAction)
    } else {
      content.popoverTip(tip, arrowEdge: arrowEdge, action: dispatchAction)
    }
  }

  private var arrowEdge: Edge {
    switch node.string("arrowEdge") {
    case "bottom": .bottom
    case "leading": .leading
    case "trailing": .trailing
    default: .top
    }
  }

  private func dispatchAction(_ action: Tips.Action) {
    node.emit(model, "action", action.id)
  }
}

@available(iOS 17.0, *)
private struct BloomTreeTip: Tip {
  let id: String
  let titleText: String
  let messageText: String?
  let imageSymbol: String?
  let actionItems: [(id: String, title: String)]

  init(node: BloomTreeNode) {
    id = node.string("tipId")
    titleText = node.string("title")
    let message = node.string("message")
    messageText = message.isEmpty ? nil : message
    let symbol = node.string("systemImage")
    imageSymbol = symbol.isEmpty ? nil : symbol
    actionItems = (node.props["actions"] as? [[String: Any]] ?? []).compactMap { item in
      guard let id = item["id"] as? String, let title = item["title"] as? String else {
        return nil
      }
      return (id: id, title: title)
    }
  }

  var title: Text { Text(titleText) }
  var message: Text? {
    messageText.map(Text.init)
  }
  var image: Image? {
    imageSymbol.map { Image(systemName: $0) }
  }
  var actions: [Tips.Action] {
    actionItems.map { Tips.Action(id: $0.id, title: $0.title) }
  }
  var rules: [Tips.Rule] { [] }
  var options: [any TipOption] { [] }
}
