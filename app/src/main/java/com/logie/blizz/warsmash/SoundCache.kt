package com.logie.blizz.warsmash

import com.badlogic.gdx.audio.Sound
import java.io.File

/**
 * Warcraft III's sounds with a ceiling on their memory. The engine loads a sound each time a script asks for one
 * (`CreateSound`, one per voice line of every cutscene, again on each run of the trigger) and never releases any, so a
 * long cutscene or a few missions fill the phone's memory with copies of the same decoded sounds.
 *
 * [get] hands out one [Sound] per file, whoever asks and however often. Its real player is made on first use and let go
 * again (disposed, made anew when played next) once the decoded sounds together pass [budgetBytes], least recently
 * used first. A sound is never let go while it may still be heard: not before [idleMillis] since it was last started,
 * and not while a looping instance of it runs. Nothing here runs per frame; the work is a map lookup per play.
 *
 * [open] makes the real player of a file; [size] estimates what it holds once decoded.
 */
internal class SoundCache(
    private val budgetBytes: Long = DEFAULT_BUDGET,
    private val idleMillis: Long = DEFAULT_IDLE_MILLIS,
    private val clock: () -> Long = { System.nanoTime() / 1_000_000 },
    private val size: (String) -> Long = ::decodedSize,
    private val open: (String) -> Sound,
) {
    private val entries = LinkedHashMap<String, Shared>()
    private var loadedBytes = 0L

    /** The sound of [path]: the same object each time. */
    @Synchronized
    fun get(path: String): Sound = entries.getOrPut(path) { Shared(path) }

    /** Bytes the loaded players are estimated to hold. */
    @get:Synchronized val loaded: Long get() = loadedBytes

    /** How many files have a player loaded now. */
    @get:Synchronized val loadedCount: Int get() = entries.values.count { it.real != null }

    /** Lets every player go (the app leaves the game). */
    @Synchronized
    fun clear() {
        entries.values.forEach { it.release() }
        entries.clear()
    }

    /** Brings the loaded players under the budget, keeping [keep] and anything possibly still playing. */
    private fun trim(keep: Shared) {
        if (loadedBytes <= budgetBytes) return
        val now = clock()
        // Least recently used first (the order the map keeps them in, moved to its end on each use).
        for (entry in entries.values.toList()) {
            if (loadedBytes <= budgetBytes) break
            if (entry === keep || entry.real == null || entry.loops.isNotEmpty() || now - entry.lastStart < idleMillis) continue
            entry.release()
        }
    }

    private inner class Shared(private val path: String) : Sound {
        var real: Sound? = null
        var bytes = 0L
        var lastStart = Long.MIN_VALUE / 2
        val loops = HashSet<Long>()

        /** The player, made if it was let go; the sound moves to the recent end of the order. */
        fun player(starting: Boolean): Sound = synchronized(this@SoundCache) {
            entries.remove(path)
            entries[path] = this
            val sound = real ?: open(path).also {
                real = it
                bytes = size(path)
                loadedBytes += bytes
            }
            if (starting) lastStart = clock()
            trim(this)
            sound
        }

        /** The player if there is one (stopping and adjusting a sound that was let go has nothing to reach). */
        fun current(): Sound? = synchronized(this@SoundCache) { real }

        fun release() {
            val sound = real ?: return
            real = null
            loadedBytes -= bytes
            bytes = 0
            loops.clear()
            runCatching { sound.dispose() }
        }

        private fun looped(id: Long): Long = id.also { if (it != -1L && it != 0L) synchronized(this@SoundCache) { loops.add(it) } }

        override fun play() = player(true).play()
        override fun play(volume: Float) = player(true).play(volume)
        override fun play(volume: Float, pitch: Float, pan: Float) = player(true).play(volume, pitch, pan)
        override fun loop() = looped(player(true).loop())
        override fun loop(volume: Float) = looped(player(true).loop(volume))
        override fun loop(volume: Float, pitch: Float, pan: Float) = looped(player(true).loop(volume, pitch, pan))

        override fun stop() {
            current()?.stop()
            synchronized(this@SoundCache) { loops.clear() }
        }

        override fun stop(soundId: Long) {
            current()?.stop(soundId)
            synchronized(this@SoundCache) { loops.remove(soundId) }
        }

        override fun pause() { current()?.pause() }
        override fun resume() { current()?.resume() }
        override fun pause(soundId: Long) { current()?.pause(soundId) }
        override fun resume(soundId: Long) { current()?.resume(soundId) }
        override fun setPitch(soundId: Long, pitch: Float) { current()?.setPitch(soundId, pitch) }
        override fun setVolume(soundId: Long, volume: Float) { current()?.setVolume(soundId, volume) }
        override fun setPan(soundId: Long, pan: Float, volume: Float) { current()?.setPan(soundId, pan, volume) }

        override fun setLooping(soundId: Long, looping: Boolean) {
            current()?.setLooping(soundId, looping)
            synchronized(this@SoundCache) { if (looping) loops.add(soundId) else loops.remove(soundId) }
        }

        /** The engine never disposes a sound; if it did, the player goes and the next play makes it anew. */
        override fun dispose() = synchronized(this@SoundCache) { release() }
    }

    companion object {
        /** Decoded sound the cache may hold: a campaign's voices and effects fit, far under the app's memory. */
        const val DEFAULT_BUDGET = 64L shl 20

        /** A sound started this recently stays loaded, whatever the budget (the longest voice line is well under it). */
        const val DEFAULT_IDLE_MILLIS = 60_000L

        /** What the file holds once decoded: WAV and FLAC about their size, MP3 about ten times it. */
        fun decodedSize(path: String): Long {
            val length = File(path).length()
            return if (path.endsWith(".mp3", ignoreCase = true)) length * 10 else length
        }
    }
}
