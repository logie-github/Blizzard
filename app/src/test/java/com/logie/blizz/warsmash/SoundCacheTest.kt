package com.logie.blizz.warsmash

import com.badlogic.gdx.audio.Sound
import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

/** The sound cache: one player per file, the memory ceiling, and nothing let go while it may be heard. */
class SoundCacheTest {
    private class Fake(val path: String) : Sound {
        var disposed = false
        var plays = 0
        var nextId = 1L
        override fun play(): Long { plays++; return nextId++ }
        override fun play(volume: Float): Long = play()
        override fun play(volume: Float, pitch: Float, pan: Float): Long = play()
        override fun loop(): Long = play()
        override fun loop(volume: Float): Long = play()
        override fun loop(volume: Float, pitch: Float, pan: Float): Long = play()
        override fun stop() = Unit
        override fun pause() = Unit
        override fun resume() = Unit
        override fun dispose() { disposed = true }
        override fun stop(soundId: Long) = Unit
        override fun pause(soundId: Long) = Unit
        override fun resume(soundId: Long) = Unit
        override fun setLooping(soundId: Long, looping: Boolean) = Unit
        override fun setPitch(soundId: Long, pitch: Float) = Unit
        override fun setVolume(soundId: Long, volume: Float) = Unit
        override fun setPan(soundId: Long, pan: Float, volume: Float) = Unit
    }

    private var now = 0L
    private val made = ArrayList<Fake>()

    private fun cache(budget: Long = 100, idle: Long = 1000) =
        SoundCache(budget, idle, { now }, { 40L }) { path -> Fake(path).also(made::add) }

    @Test
    fun oneSoundPerFileHoweverOftenAsked() {
        val c = cache()
        assertSame(c.get("a.wav"), c.get("a.wav"))
        c.get("a.wav").play()
        c.get("a.wav").play()
        assertEquals(1, made.size)
        assertEquals(2, made[0].plays)
    }

    @Test
    fun nothingIsLoadedUntilPlayed() {
        val c = cache()
        c.get("a.wav")
        assertEquals(0, made.size)
        assertEquals(0L, c.loaded)
    }

    @Test
    fun theLeastRecentlyUsedGoesWhenOverBudgetAndComesBackWhenPlayed() {
        val c = cache(budget = 100, idle = 1000)
        c.get("a.wav").play(); now += 2000
        c.get("b.wav").play(); now += 2000
        c.get("c.wav").play() // 120 > 100: a is the oldest, idle long enough
        assertTrue(made[0].disposed)
        assertEquals(80L, c.loaded)
        assertEquals(2, c.loadedCount)
        c.get("a.wav").play() // made anew, b (older than c) goes
        assertEquals(4, made.size)
        assertTrue(made[1].disposed)
        assertEquals(80L, c.loaded)
    }

    @Test
    fun aSoundStartedRecentlyIsNotLetGo() {
        val c = cache(budget = 100, idle = 1000)
        c.get("a.wav").play(); now += 10
        c.get("b.wav").play(); now += 10
        c.get("c.wav").play()
        assertTrue(made.none { it.disposed })
        assertEquals(120L, c.loaded) // over the budget until they have had time to be heard
        now += 5000
        c.get("d.wav").play()
        assertEquals(2, made.count { it.disposed })
        assertEquals(80L, c.loaded)
    }

    @Test
    fun aLoopingSoundStaysUntilStopped() {
        val c = cache(budget = 50, idle = 10)
        val rain = c.get("rain.wav")
        val id = rain.loop()
        now += 100_000
        c.get("b.wav").play(); now += 100_000
        c.get("c.wav").play()
        assertTrue(!made[0].disposed)
        rain.stop(id)
        now += 100_000
        c.get("d.wav").play()
        assertTrue(made[0].disposed)
    }

    @Test
    fun clearLetsEverythingGo() {
        val c = cache()
        c.get("a.wav").play()
        c.get("b.wav").play()
        c.clear()
        assertTrue(made.all { it.disposed })
        assertEquals(0L, c.loaded)
    }

    @Test
    fun stoppingASoundThatWasLetGoDoesNotLoadIt() {
        val c = cache(budget = 50, idle = 10)
        val a = c.get("a.wav")
        a.play(); now += 1000
        c.get("b.wav").play()
        assertTrue(made[0].disposed)
        val before = made.size
        a.stop(); a.stop(1L)
        assertEquals(before, made.size)
    }
}
