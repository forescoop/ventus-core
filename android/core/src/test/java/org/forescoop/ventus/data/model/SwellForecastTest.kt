//

package org.forescoop.ventus.data.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class SwellForecastTest {
    private fun model(id: String, weathers: Map<TypeOfWeather, Double>) = ForecastModel(
        id,
        Forecast(
            initStamp = 1_700_000_000,
            modelName = "Model $id",
            weathers = (weathers + (TypeOfWeather.WINDSPD to 5.0)).map { (type, value) -> type.name to TimeWeather(mapOf("0" to value)) }.toMap()
        )
    )

    @Test
    fun readsSwellAndWaterTemperature() {
        val forecast = model("3", mapOf(
            TypeOfWeather.SWELLHGT to 1.4, TypeOfWeather.SWELLPER to 11.0,
            TypeOfWeather.SWELLDIR to 225.0, TypeOfWeather.WTMP to 13.5
        )).info!!
        assertEquals(1.4, forecast.swellHeight("0")!!, 0.0)
        assertEquals(11.0, forecast.swellPeriod("0")!!, 0.0)
        assertEquals(225.0, forecast.swellDirection("0")!!, 0.0)
        assertEquals(13.5, forecast.waterTemperature("0")!!, 0.0)
        assertNull(forecast.waveHeight("0"))
    }

    @Test
    fun mixAveragesSwellDirectionOnACircle() {
        val mix = blendForecasts(listOf(
            model("3", mapOf(TypeOfWeather.SWELLDIR to 350.0)),
            model("117", mapOf(TypeOfWeather.SWELLDIR to 10.0))
        ))!!
        val direction = mix.swellDirection("0")!!
        assertTrue("$direction", direction < 1 || direction > 359)
    }
}
