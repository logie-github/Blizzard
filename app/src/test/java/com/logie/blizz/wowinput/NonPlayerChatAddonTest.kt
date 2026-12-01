package com.logie.blizz.wowinput

import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

class NonPlayerChatAddonTest {
    @Test
    fun theFolderHasEveryFileTheTocNames() {
        val files = NonPlayerChatAddon.files()
        val toc = files.getValue("NonPlayerChat.toc").decodeToString().lines()
        assertTrue(toc.any { it == "## Interface: 30300" })
        assertTrue(toc.any { it == "## SavedVariables: NonPlayerChatDB" })
        assertTrue(toc.any { it == "## SavedVariablesPerCharacter: NonPlayerChatCharDB" })
        val listed = toc.filter { it.isNotBlank() && !it.startsWith("#") }
        assertEquals(listOf("Data.lua", "Core.lua", "UI.lua"), listed)
        for (name in listed) assertTrue(files.getValue(name).size > 1000, name)
        assertTrue(files.getValue("Bindings.xml").decodeToString().contains("NPCHAT_TOGGLE"))
    }

    @Test
    fun theHeartIsAValidTga() {
        val tga = NonPlayerChatAddon.heartTga()
        assertEquals(18 + 32 * 32 * 4, tga.size)
        assertEquals(2, tga[2].toInt())
        assertEquals(32, tga[12].toInt())
        assertEquals(32, tga[16].toInt())
        fun alpha(col: Int, rowFromTop: Int): Int = tga[18 + ((31 - rowFromTop) * 32 + col) * 4 + 3].toInt() and 0xff
        assertEquals(0, alpha(0, 0), "corner is clear")
        assertEquals(255, alpha(16, 14), "middle is solid")
        assertEquals(0, alpha(16, 31), "below the point is clear")
        // symmetric left and right
        for (r in 0 until 32) for (c in 0 until 16) assertEquals(alpha(c, r), alpha(31 - c, r), "row $r column $c")
    }

    @Test
    fun installWritesTheFolderAndKeepsIt() {
        val client = kotlin.io.path.createTempDirectory("npc").toFile()
        try {
            NonPlayerChatAddon.install(client)
            val dir = File(client, "Interface/AddOns/NonPlayerChat")
            for (name in NonPlayerChatAddon.files().keys) assertTrue(File(dir, name).isFile, name)
            assertTrue(dir.listFiles()!!.none { it.name.endsWith(".blizz-tmp") })
            val before = File(dir, "UI.lua").lastModified()
            NonPlayerChatAddon.install(client)   // a second start changes nothing that is already right
            assertEquals(before, File(dir, "UI.lua").lastModified())
            File(dir, "Core.lua").writeText("old")
            NonPlayerChatAddon.install(client)   // an old copy is replaced
            assertTrue(File(dir, "Core.lua").length() > 1000)
        } finally {
            client.deleteRecursively()
        }
    }
}
