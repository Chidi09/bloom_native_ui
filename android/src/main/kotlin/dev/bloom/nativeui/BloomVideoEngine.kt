package dev.bloom.nativeui

import android.content.Context
import android.net.Uri
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.database.StandaloneDatabaseProvider
import androidx.media3.datasource.DataSource
import androidx.media3.datasource.DataSpec
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.datasource.cache.CacheDataSource
import androidx.media3.datasource.cache.CacheWriter
import androidx.media3.datasource.cache.LeastRecentlyUsedCacheEvictor
import androidx.media3.datasource.cache.SimpleCache
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import java.io.File
import java.util.concurrent.Executors

/**
 * Shared Media3 disk cache, fast-start load control, and warmed ExoPlayer pool.
 */
@OptIn(UnstableApi::class)
internal object BloomVideoEngine {
    private const val MAX_CACHE_BYTES = 100L * 1024L * 1024L
    private const val PRELOAD_BYTES = 512L * 1024L
    private const val MAX_POOL_SIZE = 2

    @Volatile
    private var cache: SimpleCache? = null
    private val cacheLock = Any()
    private val playerPool = ArrayDeque<ExoPlayer>(MAX_POOL_SIZE)
    private val ioExecutor = Executors.newFixedThreadPool(2)

    private fun getCache(context: Context): SimpleCache {
        cache?.let { return it }
        synchronized(cacheLock) {
            cache?.let { return it }
            val cacheDir = File(context.cacheDir, "bloom_video_cache")
            if (!cacheDir.exists()) cacheDir.mkdirs()
            val evictor = LeastRecentlyUsedCacheEvictor(MAX_CACHE_BYTES)
            val dbProvider = StandaloneDatabaseProvider(context.applicationContext)
            return SimpleCache(cacheDir, evictor, dbProvider).also { cache = it }
        }
    }

    fun cacheDataSourceFactory(context: Context): CacheDataSource.Factory {
        val httpFactory = DefaultHttpDataSource.Factory()
            .setAllowCrossProtocolRedirects(true)
            .setConnectTimeoutMs(8_000)
            .setReadTimeoutMs(8_000)
        val upstreamFactory = DefaultDataSource.Factory(context.applicationContext, httpFactory)
        return CacheDataSource.Factory()
            .setCache(getCache(context.applicationContext))
            .setUpstreamDataSourceFactory(upstreamFactory)
            .setFlags(CacheDataSource.FLAG_IGNORE_CACHE_ON_ERROR)
    }

    fun acquirePlayer(context: Context): ExoPlayer {
        val pooled = synchronized(playerPool) {
            if (playerPool.isNotEmpty()) playerPool.removeFirst() else null
        }
        if (pooled != null) return pooled

        val loadControl = DefaultLoadControl.Builder()
            .setBufferDurationsMs(
                8_000,
                25_000,
                500,
                1_000,
            )
            .setPrioritizeTimeOverSizeThresholds(true)
            .build()

        return ExoPlayer.Builder(context.applicationContext)
            .setLoadControl(loadControl)
            .setMediaSourceFactory(DefaultMediaSourceFactory(LazyCacheDataSourceFactory(context.applicationContext)))
            .build()
    }

    fun releasePlayer(player: ExoPlayer) {
        runCatching {
            player.playWhenReady = false
            player.stop()
            player.clearMediaItems()
        }
        val shouldRelease = synchronized(playerPool) {
            if (playerPool.size < MAX_POOL_SIZE) {
                playerPool.addLast(player)
                false
            } else {
                true
            }
        }
        if (shouldRelease) {
            player.release()
        }
    }

    fun preload(context: Context, urls: List<String>) {
        if (urls.isEmpty()) return
        val appContext = context.applicationContext
        ioExecutor.execute {
            val factory = runCatching { cacheDataSourceFactory(appContext) }.getOrNull() ?: return@execute
            for (raw in urls.take(4)) {
                val uri = runCatching { Uri.parse(raw) }.getOrNull() ?: continue
                if (uri.scheme != "http" && uri.scheme != "https") continue
                runCatching {
                    val dataSource = factory.createDataSource()
                    val dataSpec = DataSpec.Builder()
                        .setUri(uri)
                        .setPosition(0L)
                        .setLength(PRELOAD_BYTES)
                        .build()
                    CacheWriter(dataSource, dataSpec, null, null).cache()
                }
            }
        }
    }
}

/**
 * Opens the disk cache on first use, when the player's loader thread asks for
 * a data source. The `SimpleCache` constructor blocks until its index is
 * loaded, so creating it here keeps that work off app start and off the main
 * thread that mounts the video view.
 */
@OptIn(UnstableApi::class)
private class LazyCacheDataSourceFactory(private val context: Context) : DataSource.Factory {
    private val delegate by lazy { BloomVideoEngine.cacheDataSourceFactory(context) }
    override fun createDataSource(): DataSource = delegate.createDataSource()
}
