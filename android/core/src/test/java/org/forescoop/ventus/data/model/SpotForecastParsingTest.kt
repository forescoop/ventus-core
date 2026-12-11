package org.forescoop.ventus.data.model

import com.google.gson.Gson
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SpotForecastParsingTest {
    @Test
    fun nullFieldsAreReadAsMissing() {
        val json = """{"id_spot":"209155","spotname":"Bariloche Classic","nickname":null,"tides":null,"sunrise":null,
            "models":[3],"forecast":{"3":{"initstamp":1765180800,"initdate":null,"model_name":null,"WINDSPD":{"0":5.0}}}}"""
        val forecast = Gson().fromJson(json, SpotForecast::class.java)
        assertEquals("Bariloche Classic", forecast.spotName)
        assertNull(forecast.tides)
        assertNull(forecast.nickname)
        assertEquals("3", forecast.forecasts.single().model)
        assertEquals(1765180800L, forecast.forecasts.single().info?.initStamp)
    }
}
