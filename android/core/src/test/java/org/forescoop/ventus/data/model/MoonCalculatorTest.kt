//
//  MoonCalculatorTest.kt
//  Ventus
//

package org.forescoop.ventus.data.model

import org.forescoop.ventus.data.model.MoonCalculator.Event
import org.forescoop.ventus.data.model.MoonCalculator.Phase
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Date
import kotlin.math.abs

class MoonCalculatorTest {
    private data class Reference(
        val time: Long,
        val phaseAngle: Double,
        val phase: Phase,
        val place: String,
        val latitude: Double,
        val longitude: Double,
        val rise: Long?,
        val set: Long?
    )

    private val references = listOf(
        Reference(1767225600L, 146.142, Phase.WAXING_GIBBOUS, "Bariloche", -41.13, -71.31, 1767309097L, 1767250116L),
        Reference(1768366800L, 308.654, Phase.WANING_CRESCENT, "Quito", -0.18, -78.47, 1768376560L, 1768421249L),
        Reference(1769508000L, 106.002, Phase.FIRST_QUARTER, "Tokyo", 35.68, 139.69, 1769568760L, 1769533556L),
        Reference(1770649200L, 271.030, Phase.THIRD_QUARTER, "Reykjavik", 64.15, -21.94, 1770706774L, 1770712696L),
        Reference(1771790400L, 67.805, Phase.FIRST_QUARTER, "Bariloche", -41.13, -71.31, 1771867590L, 1771811988L),
        Reference(1772931600L, 233.212, Phase.WANING_GIBBOUS, "Quito", -0.18, -78.47, 1772937659L, 1772982221L),
        Reference(1774072800L, 29.012, Phase.WAXING_CRESCENT, "Tokyo", 35.68, 139.69, 1774130946L, 1774092627L),
        Reference(1775214000L, 195.688, Phase.FULL_MOON, "Reykjavik", 64.15, -21.94, 1775259047L, 1775282308L),
        Reference(1776355200L, 348.726, Phase.NEW_MOON, "Bariloche", -41.13, -71.31, 1776425393L, 1776375072L),
        Reference(1777496400L, 159.150, Phase.FULL_MOON, "Quito", -0.18, -78.47, 1777499284L, 1777543733L),
        Reference(1778637600L, 308.767, Phase.WANING_CRESCENT, "Tokyo", 35.68, 139.69, 1778693378L, 1778650455L),
        Reference(1779778800L, 123.502, Phase.WAXING_GIBBOUS, "Reykjavik", 64.15, -21.94, 1779815292L, 1779849668L),
        Reference(1780920000L, 270.994, Phase.THIRD_QUARTER, "Bariloche", -41.13, -71.31, 1780983027L, 1780938542L),
        Reference(1782061200L, 87.559, Phase.FIRST_QUARTER, "Quito", -0.18, -78.47, 1782061415L, 1782105839L),
        Reference(1783202400L, 235.125, Phase.WANING_GIBBOUS, "Tokyo", 35.68, 139.69, 1783256778L, 1783210149L),
        Reference(1784343600L, 49.995, Phase.WAXING_CRESCENT, "Reykjavik", 64.15, -21.94, 1784371462L, 1784416610L),
        Reference(1785484800L, 199.639, Phase.FULL_MOON, "Bariloche", -41.13, -71.31, 1785542869L, 1785502673L),
        Reference(1786626000L, 10.784, Phase.NEW_MOON, "Quito", -0.18, -78.47, 1786711621L, 1786666914L),
        Reference(1787767200L, 163.362, Phase.FULL_MOON, "Tokyo", 35.68, 139.69, 1787820490L, 1787770275L),
        Reference(1788908400L, 331.592, Phase.WANING_CRESCENT, "Reykjavik", 64.15, -21.94, 1788924637L, 1788983873L),
        Reference(1790049600L, 126.256, Phase.WAXING_GIBBOUS, "Bariloche", -41.13, -71.31, 1790102100L, 1790066258L),
        Reference(1791190800L, 293.729, Phase.WANING_CRESCENT, "Quito", -0.18, -78.47, 1791272497L, 1791227641L),
        Reference(1792332000L, 88.991, Phase.FIRST_QUARTER, "Tokyo", 35.68, 139.69, 1792383316L, 1792419782L),
        Reference(1793473200L, 256.148, Phase.THIRD_QUARTER, "Reykjavik", 64.15, -21.94, 1793478156L, 1793551109L)
    )

    @Test
    fun phaseMatchesTheReferenceEngine() {
        for (reference in references) {
            val angle = MoonCalculator.phaseAngle(Date(reference.time * 1000))
            assertTrue("${reference.time}", MoonCalculator.angularDifference(angle, reference.phaseAngle) < 0.2)
            assertEquals(MoonCalculator.illumination(reference.phaseAngle), MoonCalculator.illumination(angle), 0.002)
            assertEquals("${reference.time}", reference.phase, MoonCalculator.phase(angle))
        }
    }

    @Test
    fun riseAndSetMatchTheReferenceEngine() {
        for (reference in references) {
            val tolerance = if (abs(reference.latitude) > 60) 300 else 120
            for ((event, expected) in listOf(Event.RISE to reference.rise, Event.SET to reference.set)) {
                val label = "${reference.place} ${reference.time} $event"
                val found = MoonCalculator.nextEvent(event, Date(reference.time * 1000), reference.latitude, reference.longitude)
                assertEquals(label, expected == null, found == null)
                if (found != null && expected != null) {
                    assertTrue(label, abs(found.time / 1000 - expected) <= tolerance)
                }
            }
        }
    }

    @Test
    fun phasesAndIllumination() {
        assertEquals(Phase.NEW_MOON, MoonCalculator.phase(0.0))
        assertEquals(Phase.NEW_MOON, MoonCalculator.phase(359.0))
        assertEquals(Phase.WAXING_CRESCENT, MoonCalculator.phase(45.0))
        assertEquals(Phase.FIRST_QUARTER, MoonCalculator.phase(90.0))
        assertEquals(Phase.FULL_MOON, MoonCalculator.phase(180.0))
        assertEquals(Phase.THIRD_QUARTER, MoonCalculator.phase(270.0))
        assertEquals(Phase.WANING_CRESCENT, MoonCalculator.phase(315.0))
        assertEquals(0.0, MoonCalculator.illumination(0.0), 1e-9)
        assertEquals(0.5, MoonCalculator.illumination(90.0), 1e-9)
        assertEquals(1.0, MoonCalculator.illumination(180.0), 1e-9)
    }
}
