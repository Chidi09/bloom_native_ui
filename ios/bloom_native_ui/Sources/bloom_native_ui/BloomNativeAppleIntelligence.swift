import SwiftUI
import UIKit
#if canImport(ImagePlayground)
import ImagePlayground
#endif

@MainActor
func bloomNativeAppleIntelligenceView(
    node: BloomTreeNode, model: BloomPropsModel, namespace: Namespace.ID?
) -> AnyView? {
    guard node.type == "system.imagePlayground" else { return nil }
    return AnyView(BloomImagePlaygroundHost(node: node, model: model, namespace: namespace))
}

private struct BloomImagePlaygroundHost: View {
    let node: BloomTreeNode
    @ObservedObject var model: BloomPropsModel
    let namespace: Namespace.ID?

    private var content: AnyView {
        BloomTreeNodeView(node: node, model: model, namespace: namespace).child("content")
    }

    private var isPresentedBinding: Binding<Bool> {
        Binding(
            get: { node.bool("presented") },
            set: { if !$0 { node.emit(model, "dismiss") } }
        )
    }

    @ViewBuilder var body: some View {
        #if canImport(ImagePlayground)
            if #available(iOS 18.1, *) {
                playgroundSheetContent
            } else {
                unsupportedContent(minimumOS: "18.1")
            }
        #else
            unsupportedContent(minimumOS: "18.1")
        #endif
    }

    #if canImport(ImagePlayground)
        @available(iOS 18.1, *)
        @ViewBuilder private var playgroundSheetContent: some View {
            let concepts = (node.props["concepts"] as? [String] ?? []).map {
                ImagePlaygroundConcept.text($0)
            }
            let sourceImageURL = (node.props["sourceImage"] as? String).flatMap(URL.init(string:))
            content.imagePlaygroundSheet(
                isPresented: isPresentedBinding,
                concepts: concepts,
                sourceImageURL: sourceImageURL,
                onCompletion: { url in
                    node.emit(model, "created", url.absoluteString)
                    node.emit(model, "dismiss")
                },
                onCancellation: {
                    node.emit(model, "dismiss")
                }
            )
        }
    #endif

    private func unsupportedContent(minimumOS: String) -> some View {
        content.onAppear {
            if node.bool("hasUnavailableHandler") {
                node.emit(
                    model,
                    "unavailable",
                    [
                        "feature": "ImagePlayground",
                        "minimumOSVersion": minimumOS,
                        "currentOSVersion": UIDevice.current.systemVersion,
                        "message": "Image Playground requires iOS \(minimumOS) or later on supported devices.",
                    ]
                )
            }
        }
    }
}
