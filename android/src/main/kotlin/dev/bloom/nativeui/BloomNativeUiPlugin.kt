package dev.bloom.nativeui

import android.app.Activity
import android.content.ComponentCallbacks2
import android.content.res.Configuration
import android.os.Build
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

class BloomNativeUiPlugin : FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware {
    private var channel: MethodChannel? = null
    private var appContext: android.content.Context? = null
    private var experiencesBridge: BloomNativeSystemExperiencesBridge? = null
    private var applicationBridge: BloomNativeApplicationBridge? = null
    private val memoryCallbacks = object : ComponentCallbacks2 {
        override fun onTrimMemory(level: Int) = BloomImageLoader.trimMemory(level)
        override fun onConfigurationChanged(newConfig: Configuration) = Unit
        @Deprecated("Superseded by onTrimMemory; never called since API 34.")
        override fun onLowMemory() = BloomImageLoader.trimMemory(ComponentCallbacks2.TRIM_MEMORY_BACKGROUND)
    }

    internal companion object {
        @Volatile
        private var currentActivityRef: WeakReference<Activity>? = null

        val currentActivity: Activity?
            get() = currentActivityRef?.get()
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        appContext = binding.applicationContext
        binding.applicationContext.registerComponentCallbacks(memoryCallbacks)

        val methodChannel = MethodChannel(
            binding.binaryMessenger,
            "dev.bloom.native_ui",
        )
        channel = methodChannel
        methodChannel.setMethodCallHandler(this)

        experiencesBridge = BloomNativeSystemExperiencesBridge(
            context = binding.applicationContext,
            messenger = binding.binaryMessenger,
        )
        applicationBridge = BloomNativeApplicationBridge(
            context = binding.applicationContext,
            messenger = binding.binaryMessenger,
        )

        val viewTypes = listOf(
            "dev.bloom.native_ui/glass_panel",
            "dev.bloom.native_ui/glass_button",
            "dev.bloom.native_ui/glass_toggle",
            "dev.bloom.native_ui/glass_segmented",
            "dev.bloom.native_ui/glass_tab_bar",
            "dev.bloom.native_ui/native_tree",
        )
        for (viewType in viewTypes) {
            val content = bloomContentFor(viewType) ?: continue
            binding.platformViewRegistry.registerViewFactory(
                viewType,
                BloomViewFactory(binding.binaryMessenger, viewType, content),
            )
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "capabilities" -> result.success(
                mapOf(
                    "platform" to "android",
                    "nativeViews" to true,
                    "nativeGlass" to (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S),
                    "osVersion" to Build.VERSION.SDK_INT,
                ),
            )
            "preloadVideos" -> {
                val ctx = appContext
                val urls = (call.argument<List<*>>("urls"))?.filterIsInstance<String>() ?: emptyList()
                if (ctx != null && urls.isNotEmpty()) {
                    BloomVideoEngine.preload(ctx, urls)
                }
                result.success(null)
            }
            "deviceProfile" -> {
                val ctx = appContext
                val activityManager = ctx?.getSystemService(android.app.ActivityManager::class.java)
                val power = ctx?.getSystemService(android.os.PowerManager::class.java)
                val memory = android.app.ActivityManager.MemoryInfo()
                activityManager?.getMemoryInfo(memory)
                result.success(
                    mapOf(
                        "totalMemoryBytes" to memory.totalMem,
                        "lowRamDevice" to (activityManager?.isLowRamDevice ?: false),
                        "lowPowerMode" to (power?.isPowerSaveMode ?: false),
                    ),
                )
            }
            "haptic" -> {
                val kind = call.argument<String>("kind").orEmpty()
                val view = currentActivity?.window?.decorView
                when {
                    view == null -> result.success(null)
                    BloomHaptics.play(view, kind) -> result.success(null)
                    else -> result.notImplemented()
                }
            }
            else -> result.notImplemented()
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        experiencesBridge?.dispose()
        experiencesBridge = null
        applicationBridge?.dispose()
        applicationBridge = null
        binding.applicationContext.unregisterComponentCallbacks(memoryCallbacks)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        currentActivityRef = WeakReference(binding.activity)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        currentActivityRef = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        currentActivityRef = WeakReference(binding.activity)
    }

    override fun onDetachedFromActivity() {
        currentActivityRef = null
    }
}
