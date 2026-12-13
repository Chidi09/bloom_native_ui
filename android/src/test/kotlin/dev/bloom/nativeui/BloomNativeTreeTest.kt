package dev.bloom.nativeui

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class BloomNativeTreeTest {
    @Test
    fun applyFullTreeAndPatchUpdatesOnlyChangedNodes() {
        val store = BloomTreeStore(
            mapOf(
                "root" to mapOf(
                    "id" to "root",
                    "type" to "column",
                    "props" to mapOf("spacing" to 12.0),
                    "children" to listOf(
                        mapOf(
                            "id" to "root/k:title",
                            "type" to "text",
                            "props" to mapOf("text" to "Hello"),
                            "children" to emptyList<Any>(),
                            "slots" to emptyMap<String, Any>(),
                        ),
                        mapOf(
                            "id" to "root/k:count",
                            "type" to "text",
                            "props" to mapOf("text" to "0"),
                            "children" to emptyList<Any>(),
                            "slots" to emptyMap<String, Any>(),
                        ),
                    ),
                    "slots" to emptyMap<String, Any>(),
                ),
                "acknowledged" to mapOf("root/k:count" to 1),
            ),
        )

        val titleBefore = store.nodeOrNull("root/k:title")
        assertNotNull(titleBefore)
        assertEquals(1, store.acknowledged("root/k:count"))

        // Patch only the counter node; title node must keep exact object identity.
        store.applyPatch(
            mapOf(
                "rootId" to "root",
                "updated" to mapOf(
                    "root/k:count" to mapOf(
                        "id" to "root/k:count",
                        "type" to "text",
                        "props" to mapOf("text" to "1"),
                        "childIds" to emptyList<String>(),
                        "slotIds" to emptyMap<String, String>(),
                    ),
                ),
                "removed" to emptyList<String>(),
                "acknowledged" to mapOf("root/k:count" to 2),
            ),
        )

        val titleAfter = store.nodeOrNull("root/k:title")
        val countAfter = store.nodeOrNull("root/k:count")
        assertSame(titleBefore, titleAfter)
        assertEquals("1", countAfter?.string("text"))
        assertEquals(2, store.acknowledged("root/k:count"))
    }

    @Test
    fun applyPatchRemovesDeletedNodes() {
        val store = BloomTreeStore(
            mapOf(
                "root" to mapOf(
                    "id" to "root",
                    "type" to "column",
                    "props" to emptyMap<String, Any>(),
                    "children" to listOf(
                        mapOf(
                            "id" to "root/i:0",
                            "type" to "text",
                            "props" to mapOf("text" to "Temp"),
                            "children" to emptyList<Any>(),
                            "slots" to emptyMap<String, Any>(),
                        ),
                    ),
                    "slots" to emptyMap<String, Any>(),
                ),
            ),
        )
        assertNotNull(store.nodeOrNull("root/i:0"))
        store.applyPatch(
            mapOf(
                "rootId" to "root",
                "updated" to emptyMap<String, Any>(),
                "removed" to listOf("root/i:0"),
            ),
        )
        assertNull(store.nodeOrNull("root/i:0"))
    }

    @Test
    fun iconMapperResolvesCommonSfSymbols() {
        assertNotNull(BloomIconMapper.resolve("house"))
        assertNotNull(BloomIconMapper.resolve("magnifyingglass"))
        assertNotNull(BloomIconMapper.resolve("gearshape.fill"))
        assertNotNull(BloomIconMapper.resolve("chevron.left"))
        assertNotNull(BloomIconMapper.resolve("chevron.right"))
        assertNull(BloomIconMapper.resolve("nonexistent.symbol.xyz"))
    }

    @Test
    fun imageLoaderComputeSampleSizeDownsamplesLargeImages() {
        assertEquals(1, BloomImageLoader.computeSampleSize(200, 200, 200, 200))
        assertEquals(1, BloomImageLoader.computeSampleSize(300, 300, 200, 200))
        assertEquals(4, BloomImageLoader.computeSampleSize(800, 800, 200, 200))
        assertEquals(8, BloomImageLoader.computeSampleSize(1600, 1600, 200, 200))
        assertEquals(1, BloomImageLoader.computeSampleSize(0, 0, 200, 200))
    }

    private fun leaf(id: String, type: String) = mapOf(
        "id" to id,
        "type" to type,
        "props" to emptyMap<String, Any>(),
        "children" to emptyList<Any>(),
        "slots" to emptyMap<String, Any>(),
    )

    @Test
    fun firstAcknowledgementReachesAReaderThatReadZero() {
        val store = BloomTreeStore(mapOf("root" to leaf("root", "textField")))
        assertEquals(0, store.acknowledged("root"))
        store.applyPatch(
            mapOf(
                "rootId" to "root",
                "updated" to emptyMap<String, Any>(),
                "removed" to emptyList<String>(),
                "acknowledged" to mapOf("root" to 1),
            ),
        )
        assertEquals(1, store.acknowledged("root"))
    }

    @Test
    fun contentShapeSeparatesLayoutsAndMatchesEqualOnes() {
        fun card(id: String, vararg types: String) = mapOf(
            "id" to id,
            "type" to "column",
            "props" to emptyMap<String, Any>(),
            "children" to types.mapIndexed { i, t -> leaf("$id/i:$i", t) },
            "slots" to emptyMap<String, Any>(),
        )
        val store = BloomTreeStore(
            mapOf(
                "root" to mapOf(
                    "id" to "root",
                    "type" to "lazyVStack",
                    "props" to emptyMap<String, Any>(),
                    "children" to listOf(
                        card("root/i:0", "asyncImage", "text"),
                        card("root/i:1", "asyncImage", "text"),
                        card("root/i:2", "text", "toggle"),
                    ),
                    "slots" to emptyMap<String, Any>(),
                ),
            ),
        )
        assertEquals("column[asyncImage,text]", store.contentShape("root/i:0"))
        assertEquals(store.contentShape("root/i:0"), store.contentShape("root/i:1"))
        assertEquals("column[text,toggle]", store.contentShape("root/i:2"))
        assertNull(store.contentShape("missing"))
    }
}

