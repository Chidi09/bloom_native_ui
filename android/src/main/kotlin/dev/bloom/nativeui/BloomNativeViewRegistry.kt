package dev.bloom.nativeui

import androidx.compose.runtime.Composable

/**
 * Context passed to custom Android native view builders registered via
 * [BloomNativeViewRegistry].
 */
class BloomNativeViewContext internal constructor(
    val props: Map<String, Any?>,
    val children: List<@Composable () -> Unit>,
    val slots: Map<String, @Composable () -> Unit>,
    val emit: (name: String, value: Any?) -> Int,
)

typealias BloomNativeViewBuilder = @Composable (BloomNativeViewContext) -> Unit

/**
 * Allows host Android applications to register custom Jetpack Compose or
 * AndroidView builders for custom [BloomNativeNode] types.
 */
object BloomNativeViewRegistry {
    private val builders = HashMap<String, BloomNativeViewBuilder>()

    @JvmStatic
    fun register(type: String, builder: BloomNativeViewBuilder) {
        synchronized(builders) {
            builders[type] = builder
        }
    }

    @JvmStatic
    fun unregister(type: String) {
        synchronized(builders) {
            builders.remove(type)
        }
    }

    internal fun builderFor(type: String): BloomNativeViewBuilder? =
        synchronized(builders) { builders[type] }
}
