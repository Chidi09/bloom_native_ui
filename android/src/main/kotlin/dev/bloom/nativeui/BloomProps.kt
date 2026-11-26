package dev.bloom.nativeui

import androidx.compose.ui.graphics.Color

internal class BloomProps(private val values: Map<String, Any?>) {
    fun string(key: String): String? = values[key] as? String

    fun bool(key: String, default: Boolean): Boolean =
        values[key] as? Boolean ?: default

    fun double(key: String, default: Double): Double = when (val value = values[key]) {
        is Int -> value.toDouble()
        is Long -> value.toDouble()
        is Double -> value
        else -> default
    }

    fun int(key: String, default: Int): Int = when (val value = values[key]) {
        is Int -> value
        is Long -> value.toInt()
        else -> default
    }

    fun stringList(key: String): List<String> =
        (values[key] as? List<*>)?.filterIsInstance<String>() ?: emptyList()

    fun mapList(key: String): List<Map<String, Any?>> =
        (values[key] as? List<*>)?.mapNotNull { entry ->
            val map = entry as? Map<*, *> ?: return@mapNotNull null
            map.entries.mapNotNull { (mapKey, value) ->
                (mapKey as? String)?.let { it to value }
            }.toMap()
        } ?: emptyList()

    fun color(key: String): Color? {
        val argb = when (val value = values[key]) {
            is Int -> value.toLong() and 0xFFFFFFFFL
            is Long -> value and 0xFFFFFFFFL
            else -> return null
        }
        return Color(argb.toInt())
    }
}
