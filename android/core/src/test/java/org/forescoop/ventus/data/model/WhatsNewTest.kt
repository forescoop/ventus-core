package org.forescoop.ventus.data.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

class WhatsNewTest {
    private val whatsNew = WhatsNew.parse(File("../../Sources/Ventus/Resources/WhatsNew/whats-new.json").readText())

    @Test
    fun parsesSharedFile() {
        assertNotNull(whatsNew)
        assertTrue(whatsNew!!.version.isNotEmpty())
        assertTrue(whatsNew.newItems("en").isNotEmpty())
    }

    @Test
    fun everyItemHasEveryLanguage() {
        val items = whatsNew!!.new + whatsNew.soon
        items.forEach { assertEquals(setOf("en", "es", "de", "fr", "pt"), it.keys) }
    }

    @Test
    fun fallsBackToEnglish() {
        assertEquals(whatsNew!!.newItems("en"), whatsNew.newItems("ja"))
    }
}
