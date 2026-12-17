package org.forescoop.ventus.data.provider

import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ProviderLogoTest {
    @Test
    fun bundledLogosKeepTheirDrawables() = runBlocking {
        val logo = ProviderLogo(1, 2, "https://example.com", "Bundled")
        assertFalse(logo.isRemote)
        assertEquals(1, logo.light)
        assertEquals(2, logo.dark)
        assertNull(logo.loadRemote())
        assertEquals("https://example.com", logo.destination(null))
    }

    @Test
    fun aBundledLogoCanCarryATitle() {
        assertNull(ProviderLogo(1, 1, "https://example.com", "Bundled").title)
        assertEquals("Name", ProviderLogo(1, 1, "https://example.com", "Bundled", title = "Name").title)
        assertNull(ProviderLogo("https://example.com", "Remote") { null }.title)
    }

    @Test
    fun remoteLogosLoadTheirUrls() = runBlocking {
        val expected = RemoteProviderLogo("https://example.com/light.png", "https://example.com/dark.png", "https://example.com/legal")
        val logo = ProviderLogo("https://example.com", "Remote") { expected }
        assertTrue(logo.isRemote)
        val loaded = logo.loadRemote()
        assertEquals(expected, loaded)
        assertEquals("https://example.com/light.png", loaded!!.imageUrl(false))
        assertEquals("https://example.com/dark.png", loaded.imageUrl(true))
        assertEquals("https://example.com/legal", logo.destination(loaded))
    }

    @Test
    fun remoteLogosFallBackToTheLightImageAndTheLink() = runBlocking {
        val remote = RemoteProviderLogo("https://example.com/light.png")
        val logo = ProviderLogo("https://example.com", "Remote") { null }
        assertEquals("https://example.com/light.png", remote.imageUrl(true))
        assertEquals("https://example.com", logo.destination(remote))
        assertNull(logo.loadRemote())
        assertEquals("https://example.com", logo.destination(logo.loadRemote()))
    }
}
