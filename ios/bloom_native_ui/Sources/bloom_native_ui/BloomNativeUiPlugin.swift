import Flutter
import UIKit

public class BloomNativeUiPlugin: NSObject, FlutterPlugin {
    private let channel: FlutterMethodChannel

    private init(channel: FlutterMethodChannel) {
        self.channel = channel
        super.init()
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "dev.bloom.native_ui",
            binaryMessenger: registrar.messenger()
        )
        let instance = BloomNativeUiPlugin(channel: channel)
        registrar.addMethodCallDelegate(instance, channel: channel)
        registerBloomNativeSystemExperiences(with: registrar)
        registerBloomNativeApplication(with: registrar)

        let viewTypes = [
            "dev.bloom.native_ui/glass_panel",
            "dev.bloom.native_ui/glass_button",
            "dev.bloom.native_ui/glass_toggle",
            "dev.bloom.native_ui/glass_segmented",
            "dev.bloom.native_ui/glass_tab_bar",
            "dev.bloom.native_ui/native_tree",
        ]
        for viewType in viewTypes {
            guard let builder = bloomViewBuilder(for: viewType) else { continue }
            registrar.register(
                BloomViewFactory(
                    messenger: registrar.messenger(),
                    viewType: viewType,
                    builder: builder
                ),
                withId: viewType
            )
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "preloadVideos" {
            let raw = (call.arguments as? [String: Any])?["urls"] as? [String] ?? []
            // Flutter calls plugin handlers on the main thread.
            MainActor.assumeIsolated { BloomVideoAssetPool.preload(raw) }
            result(nil)
            return
        }
        if call.method == "deviceProfile" {
            let info = ProcessInfo.processInfo
            result([
                "totalMemoryBytes": Int64(clamping: info.physicalMemory),
                "lowRamDevice": false,
                "lowPowerMode": info.isLowPowerModeEnabled,
            ])
            return
        }
        if call.method == "haptic" {
            let kind = (call.arguments as? [String: Any])?["kind"] as? String ?? ""
            result(BloomHaptics.play(named: kind) ? nil : FlutterMethodNotImplemented)
            return
        }
        guard call.method == "capabilities" else {
            result(FlutterMethodNotImplemented)
            return
        }
        let majorVersion =
            UIDevice.current.systemVersion
            .split(separator: ".")
            .first
            .flatMap { Int($0) } ?? 0
        result([
            "platform": "ios",
            "nativeViews": true,
            "nativeGlass": majorVersion >= 26,
            "osVersion": majorVersion,
        ])
    }
}
