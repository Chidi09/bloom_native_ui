import SwiftUI
import UIKit
#if canImport(RealityKit)
import RealityKit
#endif

@MainActor
func bloomNativeRealityView(node: BloomTreeNode, model: BloomPropsModel) -> AnyView? {
    guard node.type == "system.realityView" else { return nil }
    return AnyView(BloomRealityHostView(node: node, model: model))
}

private struct BloomRealityHostView: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel

    @ViewBuilder var body: some View {
        #if canImport(RealityKit)
            if #available(iOS 18.0, *) {
                realityContent
            } else {
                unsupportedView
            }
        #else
            unsupportedView
        #endif
    }

    #if canImport(RealityKit)
        @available(iOS 18.0, *)
        @ViewBuilder private var realityContent: some View {
            let base = RealityView { content in
                do {
                    let entity: Entity
                    if let assetName = node.props["assetName"] as? String, !assetName.isEmpty {
                        entity = try await Entity(named: assetName)
                    } else if let rawUrl = node.props["modelUrl"] as? String,
                              let url = URL(string: rawUrl), url.isFileURL {
                        entity = try await Entity(contentsOf: url)
                    } else {
                        node.emit(model, "error", [
                            "code": "invalid_model",
                            "message": "RealityView requires assetName or a local file modelUrl.",
                        ])
                        return
                    }
                    if let scale = (node.props["scale"] as? NSNumber)?.floatValue, scale > 0 {
                        entity.scale = SIMD3<Float>(repeating: scale)
                    }
                    entity.generateCollisionShapes(recursive: true)
                    content.add(entity)
                    node.emit(model, "loaded")
                } catch {
                    node.emit(model, "error", [
                        "code": "reality_load_failed",
                        "message": error.localizedDescription,
                    ])
                }
            }
            .gesture(
                SpatialTapGesture().targetedToAnyEntity().onEnded { value in
                    node.emit(model, "tap", value.entity.name)
                }
            )

            #if compiler(>=6.2)
                if #available(iOS 26.0, *), node.bool("allowsCameraControls", true) {
                    base.realityViewCameraControls(.orbit)
                } else {
                    base
                }
            #else
                base
            #endif
        }
    #endif

    private var unsupportedView: some View {
        bloomUnsupportedComponent(
            node: node,
            model: model,
            feature: "RealityView",
            minimumIOSVersion: 18,
            content: AnyView(EmptyView())
        )
    }
}
