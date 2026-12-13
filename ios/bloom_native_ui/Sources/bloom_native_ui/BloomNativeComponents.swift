import SwiftUI
import UIKit

func bloomUnsupportedComponent(
  node: BloomTreeNode,
  model: BloomPropsModel,
  feature: String,
  minimumIOSVersion: Int,
  minimumIOSMinorVersion: Int = 0,
  content: AnyView? = nil
) -> AnyView {
  AnyView(
    BloomNativeUnsupportedComponent(
      node: node,
      model: model,
      feature: feature,
      minimumIOSVersion: minimumIOSVersion,
      minimumIOSMinorVersion: minimumIOSMinorVersion,
      content: content))
}

private struct BloomNativeUnsupportedComponent: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  let feature: String
  let minimumIOSVersion: Int
  let minimumIOSMinorVersion: Int
  let content: AnyView?
  @State private var didReport = false

  private var currentOSVersion: OperatingSystemVersion {
    ProcessInfo.processInfo.operatingSystemVersion
  }

  private var currentOSVersionText: String {
    "\(currentOSVersion.majorVersion).\(currentOSVersion.minorVersion).\(currentOSVersion.patchVersion)"
  }

  private var message: String {
    "\(feature) requires iOS \(minimumIOSVersion).\(minimumIOSMinorVersion) or later."
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      if let content { content }
      Text(message)
        .font(.footnote)
        .foregroundStyle(.secondary)
        .accessibilityLabel(message)
    }
    .padding(.vertical, 6)
    .onAppear(perform: reportUnavailable)
    .bloomOnChange(of: node.bool("hasUnavailableHandler")) { _ in
      reportUnavailable()
    }
  }

  private func reportUnavailable() {
    guard !didReport, node.bool("hasUnavailableHandler") else { return }
    didReport = true
    node.emit(
      model, "unavailable",
      [
        "feature": feature,
        "minimumOSVersion": "\(minimumIOSVersion).\(minimumIOSMinorVersion)",
        "currentOSVersion": currentOSVersionText,
        "message": "\(message) Current iOS version: \(currentOSVersionText).",
      ])
  }
}

/// iOS 26 label icon-to-title spacing and reserved icon width.
struct BloomTreeLabelSpacing: ViewModifier {
  let node: BloomTreeNode

  @ViewBuilder func body(content: Content) -> some View {
    #if compiler(>=6.2)
      if #available(iOS 26.0, *) {
        applySpacing(to: AnyView(content))
      } else {
        content
      }
    #else
      content
    #endif
  }

  #if compiler(>=6.2)
    @available(iOS 26.0, *)
    private func applySpacing(to base: AnyView) -> AnyView {
      var result = base
      if let spacing = (node.props["iconToTitleSpacing"] as? NSNumber)?.doubleValue,
        spacing.isFinite, spacing >= 0
      {
        result = AnyView(result.labelIconToTitleSpacing(CGFloat(spacing)))
      }
      if let width = (node.props["reservedIconWidth"] as? NSNumber)?.doubleValue,
        width.isFinite, width >= 0
      {
        result = AnyView(result.labelReservedIconWidth(CGFloat(width)))
      }
      return result
    }
  #endif
}

/// Renders the additional standard SwiftUI components. The tree renderer calls
/// this only after its core content, control, structure, and glass cases.
func bloomComponentView(
  node: BloomTreeNode,
  model: BloomPropsModel,
  namespace: Namespace.ID?
) -> AnyView? {
  let renderer = BloomTreeNodeView(node: node, model: model, namespace: namespace)
  switch node.type {
  case "chart":
    return bloomChartView(node: node, model: model)
  case "disclosureGroup":
    return AnyView(BloomNativeDisclosure(node: node, model: model, namespace: namespace))
  case "grid":
    if #available(iOS 16.0, *) {
      return AnyView(
        Grid(
          alignment: bloomAlignment(node.string("alignment")),
          horizontalSpacing: node.number("horizontalSpacing", 8),
          verticalSpacing: node.number("verticalSpacing", 8)
        ) {
          renderer.children
        })
    }
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "SwiftUI Grid",
      minimumIOSVersion: 16,
      content: AnyView(
        VStack(spacing: node.number("verticalSpacing", 8)) {
          renderer.children
        }))
  case "gridRow":
    if #available(iOS 16.0, *) { return AnyView(GridRow { renderer.children }) }
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "SwiftUI Grid row",
      minimumIOSVersion: 16,
      content: AnyView(HStack(spacing: 8) { renderer.children }))
  case "gauge":
    if #available(iOS 16.0, *) { return AnyView(BloomNativeGaugeView(node: node)) }
    let low = node.number("min", 0)
    let high = max(low + 0.000001, node.number("max", 1))
    let value = min(max(node.number("value"), low), high)
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "SwiftUI Gauge",
      minimumIOSVersion: 16,
      content: AnyView(
        VStack(alignment: .leading, spacing: 4) {
          if !node.string("label").isEmpty { Text(node.string("label")) }
          ProgressView(value: value, total: high - low)
          if !node.string("currentValueLabel").isEmpty {
            Text(node.string("currentValueLabel")).font(.caption)
          }
        }))
  case "colorPicker":
    return AnyView(BloomNativeColorPickerView(node: node, model: model))
  case "multiDatePicker":
    if #available(iOS 16.0, *) {
      return AnyView(BloomNativeMultiDatePickerView(node: node, model: model))
    }
    let selectedDates = node.props["selected"] as? [String] ?? []
    let selectedSummary =
      selectedDates.isEmpty
      ? "No dates selected."
      : "Selected dates: \(selectedDates.joined(separator: ", "))"
    return bloomUnsupportedComponent(
      node: node,
      model: model,
      feature: "SwiftUI MultiDatePicker",
      minimumIOSVersion: 16,
      content: AnyView(Text(selectedSummary).font(.caption)))
  case "link":
    guard let url = URL(string: node.string("url")) else { return nil }
    return AnyView(Link(node.string("title"), destination: url))
  case "pageView":
    return AnyView(BloomNativePageView(node: node, model: model, namespace: namespace))
  case "contentUnavailable":
    return AnyView(
      BloomNativeContentUnavailableView(node: node, model: model, namespace: namespace))
  case "table":
    if #available(iOS 17.4, *) {
      return AnyView(BloomNativeTableView(node: node, model: model))
    }
    return AnyView(BloomNativeTableFallback(node: node, model: model))
  case "editableList":
    return AnyView(BloomNativeEditableListView(node: node, model: model, namespace: namespace))
  case "collectionRow":
    return AnyView(renderer.child("content"))
  case "contextMenu":
    return AnyView(BloomNativeContextMenuView(node: node, model: model, namespace: namespace))
  case "refreshable":
    return AnyView(BloomNativeRefreshableView(node: node, model: model, namespace: namespace))
  case "swipeActions":
    return AnyView(BloomNativeSwipeActionsView(node: node, model: model, namespace: namespace))
  case "labeledContent":
    return AnyView(BloomNativeLabeledContentView(node: node, model: model, namespace: namespace))
  case "controlGroup":
    return AnyView(BloomNativeControlGroupView(node: node, model: model, namespace: namespace))
  case "viewThatFits":
    if #available(iOS 16.0, *) {
      let axes: Axis.Set = node.string("axes") == "horizontal" ? .horizontal
        : node.string("axes") == "vertical" ? .vertical : [.horizontal, .vertical]
      return AnyView(ViewThatFits(in: axes) { renderer.children })
    }
    let first = node.children.first.map {
      AnyView(
        BloomTreeNodeBoxView(
          box: model.box(for: $0.id, fallback: $0), model: model, namespace: namespace))
    }
    return bloomUnsupportedComponent(node: node, model: model,
      feature: "SwiftUI ViewThatFits", minimumIOSVersion: 16, content: first)
  case "groupBox":
    return AnyView(BloomNativeGroupBoxView(node: node, model: model, namespace: namespace))
  case "outlineGroup":
    return AnyView(BloomNativeOutlineGroupView(node: node, model: model))
  default:
    return nil
  }
}

private func bloomVerticalAlignment(_ name: String) -> VerticalAlignment {
  switch name {
  case "top": return .top
  case "bottom": return .bottom
  default: return .center
  }
}

private func bloomAlignment(_ name: String) -> Alignment {
  switch name {
  case "leading": return .leading
  case "trailing": return .trailing
  default: return .center
  }
}

struct BloomNativeAsyncImage: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  @Environment(\.displayScale) private var displayScale
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }

  var body: some View {
    Group {
      if let assetName = node.props["assetName"] as? String {
        if let image = UIImage(named: assetName) {
          imageContent(Image(uiImage: image))
        } else if node.hasSlot("error") {
          renderer.child("error")
        } else {
          Image(systemName: "photo").foregroundStyle(.secondary)
            .accessibilityLabel("Image unavailable")
        }
      } else {
        BloomCachedAsyncImage(
          url: URL(string: node.string("url")),
          maxPixelSize: BloomNativeAsyncImageSizing.maxPixelSize(for: node, scale: displayScale)
        ) { image in
          imageContent(image)
        } placeholder: {
          if node.hasSlot("loading") {
            renderer.child("loading")
          } else {
            ProgressView()
          }
        } failure: {
          if node.hasSlot("error") {
            renderer.child("error")
          } else {
            Image(systemName: "photo").foregroundStyle(.secondary)
              .accessibilityLabel("Image unavailable")
          }
        }
      }
    }
  }

  @ViewBuilder private func imageContent(_ image: Image) -> some View {
    if node.bool("resizable", true) {
      accessible(sized(image.resizable().scaledToFit()))
    } else {
      accessible(sized(image))
    }
  }

  @ViewBuilder private func accessible<Content: View>(_ content: Content) -> some View {
    if let label = node.props["accessibilityLabel"] as? String {
      content.accessibilityLabel(label)
    } else {
      content
    }
  }

  @ViewBuilder private func sized<ImageContent: View>(_ image: ImageContent) -> some View {
    if node.props["width"] != nil || node.props["height"] != nil {
      image.frame(
        width: node.props["width"] == nil ? nil : node.number("width"),
        height: node.props["height"] == nil ? nil : node.number("height"))
    } else {
      image
    }
  }
}

private struct BloomNativeDisclosure: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  @State private var localValue: Bool?
  @State private var localRevision = 0
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  private var signature: String { "\(node.acknowledged(by: model)):\(node.bool("expanded"))" }
  private var expanded: Binding<Bool> {
    Binding(
      get: { localValue ?? node.bool("expanded") },
      set: {
        localValue = $0
        localRevision = node.emit(model, "change", $0)
      })
  }
  var body: some View {
    DisclosureGroup(isExpanded: expanded) {
      renderer.child("content")
    } label: {
      Text(node.string("title"))
    }
    .disabled(!node.bool("enabled", true))
    .bloomOnChange(of: signature) { _ in
      if node.acknowledged(by: model) >= localRevision { localValue = nil }
    }
  }
}

struct BloomNativeLazyGridView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  private var cells: [GridItem] {
    Array(
      repeating: GridItem(.flexible(), spacing: node.number("spacing", 8)),
      count: max(1, Int(node.number("count", 2))))
  }
  var body: some View {
    if node.string("axis") == "horizontal" {
      LazyHGrid(rows: cells, spacing: node.number("spacing", 8)) { content }
    } else {
      LazyVGrid(columns: cells, spacing: node.number("spacing", 8)) { content }
    }
  }
  @ViewBuilder private var content: some View {
    BloomPrefetchingChildren(node: node, model: model, namespace: namespace) { child in
      child.id + ":" + child.type
    }
  }
}

@available(iOS 16.0, *)
private struct BloomNativeGaugeView: View {
  let node: BloomTreeNode
  var body: some View {
    let low = node.number("min", 0)
    let high = max(low + 0.000001, node.number("max", 1))
    let gauge = Gauge(value: min(max(node.number("value"), low), high), in: low...high) {
      Text(node.string("label"))
    } currentValueLabel: {
      Text(node.string("currentValueLabel"))
    }
    switch node.string("style") {
    case "accessoryCircular": gauge.gaugeStyle(.accessoryCircular)
    case "accessoryLinear": gauge.gaugeStyle(.accessoryLinear)
    default: gauge.gaugeStyle(.linearCapacity)
    }
  }
}

private struct BloomNativeColorPickerView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  @State private var localColor: Color?
  @State private var localRevision = 0
  private var sourceValue: Int {
    node.props["value"] as? Int ?? (node.props["value"] as? NSNumber)?.intValue ?? 0xff00_0000
  }
  private var signature: String { "\(node.acknowledged(by: model)):\(sourceValue)" }
  private var selected: Binding<Color> {
    Binding(
      get: { localColor ?? Color(uiColor: UIColor(argb: sourceValue)) },
      set: { value in
        localColor = value
        localRevision = node.emit(model, "change", value.bloomARGB)
      })
  }
  var body: some View {
    ColorPicker(
      node.string("label"), selection: selected,
      supportsOpacity: node.bool("supportsOpacity", true)
    )
    .disabled(!node.bool("enabled", true))
    .bloomOnChange(of: signature) { _ in
      if node.acknowledged(by: model) >= localRevision { localColor = nil }
    }
  }
}

extension UIColor {
  fileprivate convenience init(argb: Int) {
    let value = UInt32(truncatingIfNeeded: argb)
    self.init(
      red: CGFloat((value >> 16) & 0xff) / 255,
      green: CGFloat((value >> 8) & 0xff) / 255,
      blue: CGFloat(value & 0xff) / 255,
      alpha: CGFloat((value >> 24) & 0xff) / 255)
  }
}

extension Color {
  fileprivate var bloomARGB: Int {
    let color = UIColor(self)
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    let value =
      (UInt32((alpha * 255).rounded()) << 24)
      | (UInt32((red * 255).rounded()) << 16)
      | (UInt32((green * 255).rounded()) << 8)
      | UInt32((blue * 255).rounded())
    return Int(value)
  }
}

@available(iOS 16.0, *)
private struct BloomNativeMultiDatePickerView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  @State private var localDates: Set<DateComponents>?
  @State private var localRevision = 0
  private var signature: String {
    "\(node.acknowledged(by: model)):\(node.props["selected"] ?? [])"
  }
  private var selected: Binding<Set<DateComponents>> {
    Binding(
      get: { localDates ?? decodeDates(node.props["selected"] as? [String] ?? []) },
      set: { dates in
        localDates = dates
        localRevision = node.emit(model, "change", encodeDates(dates))
      })
  }
  var body: some View {
    MultiDatePicker(selection: selected, in: dateRange) { Text("") }
      .labelsHidden()
      .disabled(!node.bool("enabled", true))
      .bloomOnChange(of: signature) { _ in
        if node.acknowledged(by: model) >= localRevision { localDates = nil }
      }
  }
  private var dateRange: Range<Date> {
    let low = parseDate(node.string("min")) ?? .distantPast
    let high = parseDate(node.string("max")) ?? .distantFuture
    let exclusiveHigh = high == .distantFuture ? high : high.addingTimeInterval(86_400)
    return low..<max(low.addingTimeInterval(86_400), exclusiveHigh)
  }
  private func decodeDates(_ values: [String]) -> Set<DateComponents> {
    Set(
      values.compactMap { value in
        guard let date = parseDate(value) else { return nil }
        return Calendar.current.dateComponents([.year, .month, .day], from: date)
      })
  }
  private func encodeDates(_ values: Set<DateComponents>) -> [String] {
    values.compactMap { c in
      guard let year = c.year, let month = c.month, let day = c.day else { return nil }
      return String(format: "%04d-%02d-%02d", year, month, day)
    }.sorted()
  }
  private func parseDate(_ value: String) -> Date? {
    let parts = value.split(separator: "-").compactMap { Int($0) }
    guard parts.count == 3 else { return nil }
    return Calendar.current.date(
      from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
  }
}

private struct BloomNativePageView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  @State private var localSelection: String?
  @State private var localRevision = 0
  private var selection: Binding<String> {
    Binding(
      get: { localSelection ?? node.string("value") },
      set: { value in
        localSelection = value
        localRevision = node.emit(model, "select", value)
      })
  }
  var body: some View {
    TabView(selection: selection) {
      ForEach(node.children) { page in
        Group {
          if let content = page.slot("content") {
            BloomTreeNodeBoxView(
              box: model.box(for: content.id, fallback: content),
              model: model,
              namespace: namespace)
          } else {
            BloomTreeNodeBoxView(
              box: model.box(for: page.id, fallback: page),
              model: model,
              namespace: namespace)
          }
        }.tag(page.string("value"))
      }
    }
    .tabViewStyle(
      .page(indexDisplayMode: node.bool("showsPageIndicator", true) ? .automatic : .never)
    )
    .bloomOnChange(of: "\(node.acknowledged(by: model)):\(node.string("value"))") { _ in
      if node.acknowledged(by: model) >= localRevision { localSelection = nil }
    }
  }
}

private struct BloomNativeContentUnavailableView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  var body: some View {
    if #available(iOS 17.0, *) {
      if let query = node.props["searchQuery"] as? String {
        VStack(spacing: 16) {
          ContentUnavailableView.search(text: query)
          renderer.child("actions")
        }
      } else if node.props["systemImage"] == nil && !node.hasSlot("actions") {
        ContentUnavailableView(
          node.string("title"), image: "tray",
          description: Text(node.string("description")))
      } else {
        ContentUnavailableView {
          Label(
            node.string("title"),
            systemImage: node.string("systemImage", "exclamationmark.magnifyingglass"))
        } description: {
          if node.props["description"] != nil { Text(node.string("description")) }
        } actions: {
          renderer.child("actions")
        }
      }
    } else {
      VStack(spacing: 8) {
        if let symbol = node.props["systemImage"] as? String {
          Image(systemName: symbol).font(.largeTitle).foregroundStyle(.secondary)
        }
        Text(node.string("title")).font(.headline)
        if let description = node.props["description"] as? String {
          Text(description).foregroundStyle(.secondary)
        }
        renderer.child("actions")
      }.multilineTextAlignment(.center).padding()
    }
  }
}

private struct BloomNativeTableRow: Identifiable {
  let id: String
  let values: [String: String]
}

@available(iOS 17.4, *)
private struct BloomNativeTableColumn: Identifiable {
  let id: String
  let title: String
}

@available(iOS 17.4, *)
private struct BloomNativeTableComparator: SortComparator {
  let columnId: String
  var order: SortOrder

  func compare(_ lhs: BloomNativeTableRow, _ rhs: BloomNativeTableRow) -> ComparisonResult {
    let left = lhs.values[columnId] ?? ""
    let right = rhs.values[columnId] ?? ""
    return order == .forward
      ? left.localizedStandardCompare(right)
      : right.localizedStandardCompare(left)
  }
}

@available(iOS 17.4, *)
private struct BloomNativeTableView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  @State private var localSelection: Set<String> = []
  @State private var localSort: [BloomNativeTableComparator] = []
  @State private var selectionRevision = 0
  @State private var sortRevision = 0

  init(node: BloomTreeNode, model: BloomPropsModel) {
    self.node = node
    self.model = model
  }
  private var columns: [BloomNativeTableColumn] {
    (node.props["columns"] as? [[String: Any]] ?? []).compactMap { column in
      guard let id = column["id"] as? String else { return nil }
      return BloomNativeTableColumn(id: id, title: column["title"] as? String ?? "")
    }
  }
  private var rows: [BloomNativeTableRow] {
    let values = node.props["rows"] as? [[String: String]] ?? []
    let ids = node.props["rowIds"] as? [String] ?? []
    return values.enumerated().map { index, row in
      BloomNativeTableRow(id: index < ids.count ? ids[index] : "row:\(index)", values: row)
    }
  }
  private var selection: Binding<Set<String>> {
    Binding(
      get: {
        if node.bool("controlsSelection") {
          return Set(node.props["selectedRowIds"] as? [String] ?? [])
        }
        return localSelection
      },
      set: { value in
        localSelection = value
        selectionRevision = node.emit(model, "selection", Array(value).sorted())
      })
  }
  private var sortOrder: Binding<[BloomNativeTableComparator]> {
    Binding(
      get: {
        if node.bool("controlsSort") {
          guard let column = node.props["sortColumnId"] as? String else { return [] }
          return [
            BloomNativeTableComparator(
              columnId: column,
              order: node.bool("sortAscending", true) ? .forward : .reverse)
          ]
        }
        return localSort
      },
      set: { value in
        localSort = value
        let selected = value.first
        sortRevision = node.emit(
          model, "sort",
          selected.map {
            ["columnId": $0.columnId, "ascending": $0.order == .forward]
          } as Any?)
      })
  }
  private var selectionSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["selectedRowIds"] ?? []))"
  }
  private var sortSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["sortColumnId"] ?? NSNull())):\(node.bool("sortAscending", true))"
  }

  var body: some View {
    Group {
      if node.bool("selectionEnabled") {
        Table(rows, selection: selection, sortOrder: sortOrder) {
          TableColumnForEach(columns) { column in
            TableColumn(
              Text(column.title),
              sortUsing: BloomNativeTableComparator(
                columnId: column.id, order: .forward)
            ) { row in
              Text(row.values[column.id] ?? "")
            }
          }
        }
      } else {
        Table(rows, sortOrder: sortOrder) {
          TableColumnForEach(columns) { column in
            TableColumn(
              Text(column.title),
              sortUsing: BloomNativeTableComparator(
                columnId: column.id, order: .forward)
            ) { row in
              Text(row.values[column.id] ?? "")
            }
          }
        }
      }
    }
    .bloomOnChange(of: selectionSignature) { _ in
      if node.bool("controlsSelection"), node.acknowledged(by: model) >= selectionRevision {
        localSelection = []
      }
    }
    .bloomOnChange(of: sortSignature) { _ in
      if node.bool("controlsSort"), node.acknowledged(by: model) >= sortRevision {
        localSort = []
      }
    }
  }

}

/// Uses ordinary native SwiftUI rows on iOS 15 through 17.3, where the dynamic
/// TableColumnForEach API is unavailable.
private struct BloomNativeTableFallback: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  @State private var localSelection: Set<String>?
  @State private var localSortColumnId: String?
  @State private var localSortAscending = true
  @State private var selectionRevision = 0
  @State private var sortRevision = 0

  init(node: BloomTreeNode, model: BloomPropsModel) {
    self.node = node
    self.model = model
  }

  private var columns: [[String: Any]] { node.props["columns"] as? [[String: Any]] ?? [] }
  private var rows: [BloomNativeTableRow] {
    let values = node.props["rows"] as? [[String: String]] ?? []
    let ids = node.props["rowIds"] as? [String] ?? []
    let rows = values.enumerated().map { index, row in
      BloomNativeTableRow(id: index < ids.count ? ids[index] : "row:\(index)", values: row)
    }
    guard let sortColumnId else { return rows }
    return rows.sorted { lhs, rhs in
      let comparison = (lhs.values[sortColumnId] ?? "").localizedStandardCompare(
        rhs.values[sortColumnId] ?? "")
      if comparison == .orderedSame { return lhs.id < rhs.id }
      return localSortAscending
        ? comparison == .orderedAscending
        : comparison == .orderedDescending
    }
  }

  private var selection: Set<String> {
    localSelection ?? (node.props["selectedRowIds"] as? [String]).map(Set.init) ?? []
  }

  private var sortColumnId: String? {
    if let localSortColumnId { return localSortColumnId }
    return node.props["sortColumnId"] as? String
  }

  private var sortAscending: Bool {
    localSortColumnId == nil ? node.bool("sortAscending", true) : localSortAscending
  }

  private var selectionSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["selectedRowIds"] ?? []))"
  }

  private var sortSignature: String {
    "\(node.acknowledged(by: model)):\(String(describing: node.props["sortColumnId"] ?? NSNull())):\(node.bool("sortAscending", true))"
  }

  var body: some View {
    List {
      HStack(spacing: 8) {
        ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
          let columnId = column["id"] as? String ?? ""
          Button(action: { toggleSort(columnId) }) {
            HStack(spacing: 4) {
              Text(column["title"] as? String ?? "")
              if sortColumnId == columnId {
                Image(systemName: sortAscending ? "arrow.up" : "arrow.down")
                  .font(.caption2)
              }
            }
            .font(.caption.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
          }
          .buttonStyle(.plain)
          .accessibilityHint("Sort by this column")
        }
      }

      ForEach(rows) { row in
        if node.bool("selectionEnabled") {
          Button(action: { toggleSelection(row.id) }) {
            rowContent(row)
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(selection.contains(row.id) ? .isSelected : [])
        } else {
          rowContent(row)
        }
      }
    }
    .listStyle(.insetGrouped)
    .bloomOnChange(of: selectionSignature) { _ in
      if node.bool("controlsSelection"), node.acknowledged(by: model) >= selectionRevision {
        localSelection = nil
      }
    }
    .bloomOnChange(of: sortSignature) { _ in
      if node.bool("controlsSort"), node.acknowledged(by: model) >= sortRevision {
        localSortColumnId = nil
      }
    }
  }

  private func rowContent(_ row: BloomNativeTableRow) -> some View {
    HStack(spacing: 8) {
      if node.bool("selectionEnabled") {
        Image(systemName: selection.contains(row.id) ? "checkmark.circle.fill" : "circle")
          .foregroundStyle(selection.contains(row.id) ? Color.accentColor : .secondary)
          .accessibilityHidden(true)
      }
      ForEach(Array(columns.enumerated()), id: \.offset) { _, column in
        Text(row.values[column["id"] as? String ?? ""] ?? "")
          .frame(maxWidth: .infinity, alignment: .leading)
      }
    }
    .contentShape(Rectangle())
  }

  private func toggleSelection(_ rowId: String) {
    var next = selection
    if next.contains(rowId) {
      next.remove(rowId)
    } else {
      next.insert(rowId)
    }
    localSelection = next
    selectionRevision = node.emit(model, "selection", Array(next).sorted())
  }

  private func toggleSort(_ columnId: String) {
    let nextAscending = sortColumnId == columnId ? !sortAscending : true
    localSortColumnId = columnId
    localSortAscending = nextAscending
    sortRevision = node.emit(
      model, "sort", ["columnId": columnId, "ascending": nextAscending])
  }
}

private struct BloomNativeEditableListView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  @State private var localSelection: Set<String> = []

  private var selection: Binding<Set<String>> {
    Binding(
      get: {
        if node.bool("controlsSelection") {
          return Set(node.props["selectedIds"] as? [String] ?? [])
        }
        return localSelection
      },
      set: { selected in
        localSelection = selected
        node.emit(model, "selection", Array(selected).sorted())
      })
  }

  private var rowIds: [String] {
    node.children.map { $0.string("rowId") }
  }

  var body: some View {
    List(selection: selection) {
      ForEach(node.children) { row in
        BloomTreeNodeBoxView(
          box: model.box(for: row.id, fallback: row), model: model, namespace: namespace
        )
        .tag(row.string("rowId"))
        .deleteDisabled(!node.bool("supportsDelete"))
        .moveDisabled(!node.bool("supportsMove"))
      }
      .onDelete { offsets in
        guard node.bool("supportsDelete") else { return }
        let ids = offsets.compactMap { rowIds.indices.contains($0) ? rowIds[$0] : nil }
        node.emit(model, "delete", ids)
      }
      .onMove { offsets, destination in
        guard node.bool("supportsMove") else { return }
        let ids = offsets.sorted().compactMap {
          rowIds.indices.contains($0) ? rowIds[$0] : nil
        }
        node.emit(model, "move", ["rowIds": ids, "destination": destination])
      }
    }
    .toolbar {
      if node.bool("showsEditButton", true) {
        EditButton()
      }
    }
  }
}

private struct BloomNativeContextMenuView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  private var actions: [[String: Any]] { node.props["actions"] as? [[String: Any]] ?? [] }
  var body: some View {
    renderer.child("content").contextMenu {
      ForEach(actions.indices, id: \.self) { index in actionButton(actions[index]) }
    }
  }
  @ViewBuilder private func actionButton(_ action: [String: Any]) -> some View {
    let id = action["id"] as? String ?? ""
    let title = action["title"] as? String ?? ""
    let icon = action["systemImage"] as? String
    Button(role: (action["destructive"] as? Bool == true) ? .destructive : nil) {
      node.emit(model, "select", id)
    } label: {
      if let icon { Label(title, systemImage: icon) } else { Text(title) }
    }
  }
}

private struct BloomNativeSwipeActionsView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  private var actions: [[String: Any]] { node.props["actions"] as? [[String: Any]] ?? [] }
  var body: some View {
    renderer.child("content").swipeActions(
      edge: node.bool("leading") ? .leading : .trailing,
      allowsFullSwipe: node.bool("allowsFullSwipe", true)
    ) {
      ForEach(actions.indices, id: \.self) { index in actionButton(actions[index]) }
    }
  }
  @ViewBuilder private func actionButton(_ action: [String: Any]) -> some View {
    let id = action["id"] as? String ?? ""
    let title = action["title"] as? String ?? ""
    let icon = action["systemImage"] as? String
    Button(role: (action["destructive"] as? Bool == true) ? .destructive : nil) {
      node.emit(model, "select", id)
    } label: {
      if let icon { Label(title, systemImage: icon) } else { Text(title) }
    }
  }
}

private struct BloomNativeRefreshableView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  @State private var waitingForCompletion = false
  @State private var refreshRevision = 0
  @State private var continuation: CheckedContinuation<Void, Never>?

  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  private var signature: String {
    "\(node.acknowledged(by: model)):\(node.bool("isRefreshing"))"
  }

  @ViewBuilder var body: some View {
    if node.bool("enabled", true) {
      renderer.child("content")
        .refreshable { await waitForDart() }
        .bloomOnChange(of: signature) { _ in synchronize() }
        .onDisappear { finish() }
    } else {
      renderer.child("content")
    }
  }

  private func waitForDart() async {
    guard !waitingForCompletion else { return }
    waitingForCompletion = true
    refreshRevision = node.emit(model, "change", true)
    await withCheckedContinuation { pending in
      continuation = pending
      synchronize()
    }
  }

  private func synchronize() {
    let refreshing = node.bool("isRefreshing")
    guard waitingForCompletion,
      !refreshing,
      node.acknowledged(by: model) >= refreshRevision
    else { return }
    finish()
  }

  private func finish() {
    waitingForCompletion = false
    let pending = continuation
    continuation = nil
    pending?.resume()
  }
}

private struct BloomNativeGroupBoxView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }

  @ViewBuilder var body: some View {
    if node.hasSlot("label") {
      GroupBox {
        renderer.child("content")
      } label: {
        renderer.child("label")
      }
    } else {
      GroupBox {
        renderer.child("content")
      }
    }
  }
}

private struct BloomNativeOutlineItem: Identifiable {
  let id: String
  let title: String
  let systemImage: String?
  let children: [BloomNativeOutlineItem]?

  init?(_ map: [String: Any]) {
    guard let id = map["id"] as? String,
      let title = map["title"] as? String
    else { return nil }
    self.id = id
    self.title = title
    systemImage = map["systemImage"] as? String
    let descendants = (map["children"] as? [[String: Any]] ?? []).compactMap(
      BloomNativeOutlineItem.init)
    children = descendants.isEmpty ? nil : descendants
  }
}

private struct BloomNativeOutlineGroupView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  private var items: [BloomNativeOutlineItem] {
    (node.props["items"] as? [[String: Any]] ?? []).compactMap(BloomNativeOutlineItem.init)
  }

  var body: some View {
    OutlineGroup(items, children: \.children) { item in
      Button {
        node.emit(model, "select", item.id)
      } label: {
        if let icon = item.systemImage {
          Label(item.title, systemImage: icon)
        } else {
          Text(item.title)
        }
      }
      .buttonStyle(.plain)
    }
  }
}


private struct BloomNativeLabeledContentView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  let namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  @ViewBuilder private var label: some View {
    if node.hasSlot("label") { renderer.child("label") }
    else { Text(node.string("title")) }
  }
  @ViewBuilder var body: some View {
    if #available(iOS 16.0, *) {
      LabeledContent { renderer.child("content") } label: { label }
    } else {
      bloomUnsupportedComponent(node: node, model: model,
        feature: "SwiftUI LabeledContent", minimumIOSVersion: 16,
        content: AnyView(HStack { label; Spacer(); renderer.child("content") }))
    }
  }
}

private struct BloomNativeControlGroupView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  let namespace: Namespace.ID?
  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }
  @ViewBuilder private var group: some View {
    if #available(iOS 16.0, *), node.hasSlot("label") {
      ControlGroup { renderer.children } label: { renderer.child("label") }
    } else {
      ControlGroup { renderer.children }
    }
  }
  @ViewBuilder var body: some View {
    if #available(iOS 16.0, *) { styledGroup }
    else if node.hasSlot("label") {
      bloomUnsupportedComponent(node: node, model: model,
        feature: "SwiftUI labeled ControlGroup", minimumIOSVersion: 16,
        content: AnyView(VStack { renderer.child("label"); styledGroup }))
    } else { styledGroup }
  }
  @ViewBuilder private var styledGroup: some View {
    switch node.string("style") {
    case "navigation": group.controlGroupStyle(.navigation)
    case "menu":
      if #available(iOS 16.4, *) { group.controlGroupStyle(.menu) }
      else { unsupportedStyle("menu", major: 16, minor: 4) }
    case "compactMenu":
      if #available(iOS 16.4, *) { group.controlGroupStyle(.compactMenu) }
      else { unsupportedStyle("compact menu", major: 16, minor: 4) }
    case "palette":
      if #available(iOS 17.0, *) { group.controlGroupStyle(.palette) }
      else { unsupportedStyle("palette", major: 17) }
    default: group
    }
  }
  private func unsupportedStyle(_ style: String, major: Int, minor: Int = 0) -> AnyView {
    bloomUnsupportedComponent(node: node, model: model,
      feature: "SwiftUI ControlGroup \(style) style", minimumIOSVersion: major,
      minimumIOSMinorVersion: minor, content: AnyView(group))
  }
}

/// The primitives every scrolling feed row uses, rendered as typed views
/// rather than through `bloomComponentView`'s `AnyView`.
struct BloomFeedNodeView: View {
  let node: BloomTreeNode
  let model: BloomPropsModel
  var namespace: Namespace.ID? = nil

  private var renderer: BloomTreeNodeView {
    BloomTreeNodeView(node: node, model: model, namespace: namespace)
  }

  var body: some View {
    switch node.type {
    case "label":
      if node.hasSlot("icon") {
        Label {
          Text(node.string("title"))
        } icon: {
          BloomTreeSlotView(parent: node, slot: "icon", model: model, namespace: namespace)
        }
        .modifier(BloomTreeLabelSpacing(node: node))
      } else {
        Label(node.string("title"), systemImage: node.string("systemImage"))
          .modifier(BloomTreeLabelSpacing(node: node))
      }
    case "asyncImage":
      BloomNativeAsyncImage(node: node, model: model, namespace: namespace)
    case "lazyVStack":
      LazyVStack(alignment: node.horizontalAlignment, spacing: node.number("spacing", 8)) {
        renderer.prefetchingChildren
      }
    case "lazyHStack":
      LazyHStack(
        alignment: bloomVerticalAlignment(node.string("alignment")),
        spacing: node.number("spacing", 8)
      ) {
        renderer.prefetchingChildren
      }
    case "lazyGrid":
      BloomNativeLazyGridView(node: node, model: model, namespace: namespace)
    default:
      BloomUnhandledNodeView(node: node, model: model, namespace: namespace)
    }
  }
}

