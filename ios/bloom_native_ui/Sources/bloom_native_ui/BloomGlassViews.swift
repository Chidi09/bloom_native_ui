import SwiftUI
import UIKit

extension View {
    @ViewBuilder
    func bloomOnChange<Value: Equatable>(of value: Value, perform: @escaping (Value) -> Void)
        -> some View
    {
        if #available(iOS 17.0, *) {
            onChange(of: value) { _, newValue in perform(newValue) }
        } else {
            onChange(of: value, perform: perform)
        }
    }

    @ViewBuilder
    func bloomGlass(
        cornerRadius: CGFloat,
        tint: Color?,
        interactive: Bool
    ) -> some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                if let tint {
                    self.glassEffect(
                        .regular.tint(tint).interactive(interactive),
                        in: .rect(cornerRadius: cornerRadius)
                    )
                } else {
                    self.glassEffect(
                        .regular.interactive(interactive),
                        in: .rect(cornerRadius: cornerRadius)
                    )
                }
            } else {
                bloomGlassFallback(cornerRadius: cornerRadius)
            }
        #else
            bloomGlassFallback(cornerRadius: cornerRadius)
        #endif
    }

    func bloomGlassFallback(cornerRadius: CGFloat) -> some View {
        background(
            .ultraThinMaterial,
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
        }
    }
}

extension View {
    /// Applies the Liquid Glass button style on iOS 26+ and the closest
    /// system style on older versions. `style` is "glass", "prominent" or "plain".
    @ViewBuilder
    func bloomButtonStyle(_ style: String) -> some View {
        #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                switch style {
                case "automatic": self.buttonStyle(.automatic)
                case "bordered": self.buttonStyle(.bordered)
                case "prominent": self.buttonStyle(.glassProminent)
                case "plain": self.buttonStyle(.plain)
                default: self.buttonStyle(.glass)
                }
            } else {
                bloomFallbackButtonStyle(style)
            }
        #else
            bloomFallbackButtonStyle(style)
        #endif
    }

    @ViewBuilder
    private func bloomFallbackButtonStyle(_ style: String) -> some View {
        switch style {
        case "automatic": self.buttonStyle(.automatic)
        case "prominent": self.buttonStyle(.borderedProminent)
        case "plain": self.buttonStyle(.plain)
        default: self.buttonStyle(.bordered)
        }
    }
}

struct GlassPanelView: View {
    @ObservedObject var model: BloomPropsModel

    var body: some View {
        HStack(spacing: 12) {
            if let icon = model.string("icon") {
                Image(systemName: icon)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                if let title = model.string("title") {
                    Text(title).font(.headline)
                }
                if let subtitle = model.string("subtitle") {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .bloomGlass(
            cornerRadius: CGFloat(model.double("cornerRadius", default: 24)),
            tint: model.color("tint"),
            interactive: false
        )
    }
}

struct GlassButtonView: View {
    @ObservedObject var model: BloomPropsModel

    private var label: String { model.string("label") ?? "" }
    private var style: String {
        let value = model.string("style") ?? "glass"
        return ["glass", "prominent", "plain"].contains(value) ? value : "glass"
    }

    var body: some View {
        Button {
            model.emit("press", nil)
        } label: {
            // The frame goes on the label so the button chrome (glass capsule,
            // bordered fill) stretches to the platform view's bounds.
            Group {
                if let icon = model.string("icon") {
                    Label(label, systemImage: icon)
                } else {
                    Text(label)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .bloomButtonStyle(style)
        .disabled(!model.bool("enabled", default: true))
        .controlSize(.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityLabel(label)
    }
}

struct GlassToggleView: View {
    @ObservedObject var model: BloomPropsModel
    @State private var localValue = false

    private var propsValue: Bool { model.bool("value", default: false) }

    var body: some View {
        Toggle(
            model.string("label") ?? "",
            isOn: Binding(
                get: { localValue },
                set: { newValue in
                    localValue = newValue
                    model.emit("change", newValue)
                }
            )
        )
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .bloomGlass(cornerRadius: 16, tint: nil, interactive: false)
        .disabled(!model.bool("enabled", default: true))
        .onAppear { localValue = propsValue }
        .bloomOnChange(of: propsValue) { localValue = $0 }
        .accessibilityLabel(model.string("label") ?? "")
    }
}

struct GlassSegmentedView: View {
    @ObservedObject var model: BloomPropsModel
    @State private var localIndex: Int?

    private var segments: [String] { model.stringList("segments") }
    private var propsIndex: Int? {
        guard !segments.isEmpty else { return nil }
        return min(max(model.int("selectedIndex", default: 0), 0), segments.count - 1)
    }

    var body: some View {
        Picker("Selection", selection: selection) {
            ForEach(segments.indices, id: \.self) { index in
                Text(segments[index]).tag(Optional(index))
            }
        }
        .pickerStyle(.segmented)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .bloomGlass(cornerRadius: 16, tint: nil, interactive: false)
        .disabled(!model.bool("enabled", default: true))
        .onAppear { localIndex = propsIndex }
        .bloomOnChange(of: propsIndex) { localIndex = $0 }
        .accessibilityLabel("Selection")
    }

    private var selection: Binding<Int?> {
        Binding(
            get: { localIndex ?? propsIndex },
            set: { newValue in
                localIndex = newValue
                if let newValue { model.emit("select", newValue) }
            }
        )
    }
}

/// Embeds the system tab controller with transparent placeholder pages;
/// Flutter continues to own the actual page content behind the native bar.
struct GlassTabBarView: UIViewControllerRepresentable {
    @ObservedObject var model: BloomPropsModel

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIViewController(context: Context) -> UITabBarController {
        let controller = UITabBarController()
        controller.view.backgroundColor = .clear
        controller.tabBar.isTranslucent = true
        controller.delegate = context.coordinator
        updateUIViewController(controller, context: context)
        return controller
    }

    func updateUIViewController(_ controller: UITabBarController, context: Context) {
        let items = model.mapList("items")
        // Preserve the system control across prop updates, including an event
        // echoed back from Dart, so an in-flight glass interaction continues.
        let ids = items.map { $0["id"] as? String ?? "" }
        let labels = items.map { $0["label"] as? String ?? "" }
        let icons = items.map { $0["icon"] as? String ?? "" }
        if context.coordinator.ids != ids || context.coordinator.labels != labels
            || context.coordinator.icons != icons
        {
            context.coordinator.ids = ids
            context.coordinator.labels = labels
            context.coordinator.icons = icons
            let pages = items.enumerated().map { index, item in
                let page = UIViewController()
                page.view.backgroundColor = .clear
                let icon = item["icon"] as? String
                let image = icon.flatMap {
                    UIImage(systemName: "\($0).fill") ?? UIImage(systemName: $0)
                }
                page.tabBarItem = UITabBarItem(
                    title: item["label"] as? String ?? "",
                    image: image,
                    tag: index
                )
                return page
            }
            controller.setViewControllers(pages, animated: false)
        }
        let requested = model.string("selectedId")
        let index = ids.firstIndex { $0 == requested } ?? 0
        if !ids.isEmpty, controller.selectedIndex != index {
            controller.selectedIndex = index
        }
    }

    final class Coordinator: NSObject, UITabBarControllerDelegate {
        let model: BloomPropsModel
        var ids: [String] = []
        var labels: [String] = []
        var icons: [String] = []

        init(model: BloomPropsModel) { self.model = model }

        func tabBarController(
            _ tabBarController: UITabBarController, didSelect viewController: UIViewController
        ) {
            let index = tabBarController.selectedIndex
            guard ids.indices.contains(index) else { return }
            model.emit("select", ids[index])
        }
    }
}

func bloomViewBuilder(for viewType: String) -> ((BloomPropsModel) -> AnyView)? {
    switch viewType {
    case "dev.bloom.native_ui/native_tree":
        return { AnyView(BloomNativeTreeView(model: $0)) }
    case "dev.bloom.native_ui/glass_panel":
        return { AnyView(GlassPanelView(model: $0)) }
    case "dev.bloom.native_ui/glass_button":
        return { AnyView(GlassButtonView(model: $0)) }
    case "dev.bloom.native_ui/glass_toggle":
        return { AnyView(GlassToggleView(model: $0)) }
    case "dev.bloom.native_ui/glass_segmented":
        return { AnyView(GlassSegmentedView(model: $0)) }
    case "dev.bloom.native_ui/glass_tab_bar":
        // Flutter's parent handles safe-area padding for this fixed-size host.
        return { AnyView(GlassTabBarView(model: $0).ignoresSafeArea()) }
    default:
        return nil
    }
}
