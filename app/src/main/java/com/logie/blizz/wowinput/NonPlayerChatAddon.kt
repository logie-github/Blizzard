// SPDX-License-Identifier: GPL-3.0-or-later

package com.logie.blizz.wowinput

import java.io.File

/**
 * Non-Player Chat, the app's own role-playing add-on for the 3.3.5a clients (Wrath+, Wrath Remix, Wrath++): every
 * friendly person gets a Speak topic in the gossip window and a Speak button at the target; their words are written by
 * the add-on, so people without speaking parts talk too. A relationship for each person (hearts, Befriend, Flirt, gifts),
 * a questline of six steps from hello to wedding, a menu in the style of Stardew Valley's (Relationships, Quests,
 * Journal, Records, Options), a quest tracker, and ElvUI's look when ElvUI is loaded. Saved per character by the game
 * (`WTF/.../SavedVariables/NonPlayerChat.lua`), so an update of the add-on keeps everything.
 *
 * The add-on's Lua is in `app/src/main/resources/NonPlayerChat` (the same files the game loads); its heart picture is made
 * here ([heartTga]). [install] puts the folder into the client's `Interface/AddOns` before each start, like [TouchAddon].
 * The Lua is tested outside the game with `tools/nonplayerchat/run.py`.
 */
object NonPlayerChatAddon {
    const val FOLDER = "NonPlayerChat"

    /** The files of the add-on, as they are named in the resources and the game's folder. */
    val FILES = listOf("NonPlayerChat.toc", "Bindings.xml", "Data.lua", "Core.lua", "UI.lua")

    /** The text of one of the add-on's files, from the app's resources. */
    fun source(name: String): ByteArray =
        NonPlayerChatAddon::class.java.classLoader!!.getResourceAsStream("$FOLDER/$name")?.use { it.readBytes() }
            ?: error("the add-on's file $name is missing from the app")

    /** Every file the folder holds, by name. */
    fun files(): Map<String, ByteArray> = FILES.associateWith { source(it) } + ("heart.tga" to heartTga())

    /**
     * A white heart, 32 by 32, uncompressed 32-bit TGA with a soft edge (4 by 4 samples a pixel), which the add-on
     * tints red, rose or grey. Drawn from the curve (x^2 + y^2 - 1)^3 = x^2 y^3.
     */
    fun heartTga(size: Int = 32): ByteArray {
        val out = java.io.ByteArrayOutputStream()
        val header = ByteArray(18)
        header[2] = 2
        header[12] = (size and 0xff).toByte(); header[13] = (size shr 8).toByte()
        header[14] = (size and 0xff).toByte(); header[15] = (size shr 8).toByte()
        header[16] = 32
        header[17] = 8   // eight bits of alpha, rows from the bottom
        out.write(header)
        val samples = 4
        for (row in size - 1 downTo 0) {
            for (col in 0 until size) {
                var inside = 0
                for (sy in 0 until samples) for (sx in 0 until samples) {
                    val x = (col + (sx + 0.5) / samples - size / 2.0) / (size * 0.4)
                    val y = (size / 2.0 - (row + (sy + 0.5) / samples)) / (size * 0.4) + 0.12
                    val a = x * x + y * y - 1
                    if (a * a * a - x * x * y * y * y <= 0) inside++
                }
                val alpha = (inside * 255 / (samples * samples)).toByte()
                out.write(byteArrayOf(0xff.toByte(), 0xff.toByte(), 0xff.toByte(), alpha))   // B G R A
            }
        }
        return out.toByteArray()
    }

    /** Writes the add-on into [client]'s `Interface/AddOns`, each file whole or not at all. */
    fun install(client: File) {
        val dir = File(client, "Interface/AddOns/$FOLDER")
        dir.mkdirs()
        for ((name, bytes) in files()) {
            val target = File(dir, name)
            if (target.isFile && target.readBytes().contentEquals(bytes)) continue
            val tmp = File(dir, "$name.blizz-tmp")
            tmp.writeBytes(bytes)
            if (!tmp.renameTo(target)) { target.writeBytes(bytes); tmp.delete() }
        }
    }
}
