import Toybox.Lang;
import Toybox.Test;

function forecastFixture() as Dictionary {
    var times = [];
    var rain = [];
    var probability = [];
    var uv = [];
    for (var i = 0; i < 27; i += 1) {
        times.add(i * 3600);
        rain.add(i == 1 ? 0.25 : 0.0);
        probability.add(i == 1 ? 40 : 0);
        uv.add(i);
    }
    return {
        "current" => { "weather_code" => 3, "temperature_2m" => 12.5, "is_day" => 1 },
        "hourly" => {
            "time" => times,
            "rain" => rain,
            "precipitation_probability" => probability,
            "uv_index" => uv
        },
        "daily" => { "time" => [0, 86400, 172800, 259200, 345600] }
    };
}

(:test)
function hourShowsRainForFollowingHour(logger as Test.Logger) as Boolean {
    // Open-Meteo reports 0.25mm/40% for the hour ending at 1:00; it belongs to the 0:00 interval.
    var forecast = WeatherData.selectForecast(forecastFixture(), 1800);
    Test.assert(forecast != null);
    var hours = forecast["hours"];
    Test.assertEqual(hours.size(), 25);
    Test.assertEqual(hours[0]["time"], 0);
    Test.assertEqual(hours[0]["probability"], 40);
    Test.assertEqual(hours[0]["rain"], 0.25);
    Test.assertEqual(hours[0]["uv"], 0);
    Test.assertEqual(hours[1]["time"], 3600);
    Test.assertEqual(hours[1]["rain"], 0.0);
    Test.assertEqual(WeatherData.currentHour(forecast, 1800)["time"], 0);
    Test.assertEqual(WeatherData.currentHour(forecast, 5400)["time"], 3600);
    return true;
}

(:test)
function rejectsTooFewHours(logger as Test.Logger) as Boolean {
    var fixture = forecastFixture();
    fixture["hourly"]["time"] = [0, 3600];
    Test.assert(WeatherData.selectForecast(fixture, 1800) == null);
    return true;
}

(:test)
function rejectsUnorderedHours(logger as Test.Logger) as Boolean {
    var fixture = forecastFixture();
    fixture["hourly"]["time"][5] = 0;
    Test.assert(WeatherData.selectForecast(fixture, 1800) == null);
    return true;
}

(:test)
function dailyExcludesToday(logger as Test.Logger) as Boolean {
    var forecast = WeatherData.selectForecast(forecastFixture(), 1800);
    var days = WeatherData.upcomingDays(forecast, 1800, 4);
    Test.assertEqual(days.size(), 4);
    Test.assertEqual(days[0]["time"], 86400);
    Test.assertEqual(days[3]["time"], 345600);
    Test.assertEqual(WeatherData.todayEntry(forecast, 1800)["time"], 0);
    return true;
}

(:test)
function cachedForecastSkipsPastHours(logger as Test.Logger) as Boolean {
    var forecast = WeatherData.selectForecast(forecastFixture(), 1800);
    var hours = WeatherData.upcomingHours(forecast, 3 * 3600);
    Test.assertEqual(hours.size(), 21);
    Test.assertEqual(hours[0]["time"], 4 * 3600);
    return true;
}

(:test)
function payloadUsesDashForMissingValues(logger as Test.Logger) as Boolean {
    var forecast = WeatherData.selectForecast(forecastFixture(), 1800);
    forecast["current"]["condition"] = null;
    var fields = WeatherData.parsePayload(
        WeatherData.complication({ "updated" => 1800, "forecast" => forecast }));
    Test.assert(fields != null);
    Test.assertEqual(fields[1], "1800");
    Test.assertEqual(fields[2], "3600");
    Test.assertEqual(fields[3], "-");
    Test.assertEqual(fields[4], "12.5");
    Test.assertEqual(fields[5], "40");
    Test.assertEqual(fields[6], "0.25");
    Test.assertEqual(fields[7], "0");
    return true;
}

(:test)
function rejectsUnknownPayloadVersion(logger as Test.Logger) as Boolean {
    Test.assert(WeatherData.parsePayload("2|1|2|3|4|5|6|7") == null);
    Test.assert(WeatherData.parsePayload("1|1|2") == null);
    Test.assertEqual(WeatherData.parsePayload(WeatherData.UNAVAILABLE_PAYLOAD)[1], "-");
    return true;
}

(:test)
function rainAndWindLevels(logger as Test.Logger) as Boolean {
    Test.assertEqual(WeatherData.rainLevel(null, false), 0);
    Test.assertEqual(WeatherData.rainLevel(0.0, false), 0);
    Test.assertEqual(WeatherData.rainLevel(0.3, false), 1);
    Test.assertEqual(WeatherData.rainLevel(2.5, false), 3);
    Test.assertEqual(WeatherData.rainLevel(12.0, false), 4);
    Test.assertEqual(WeatherData.rainLevel(2.5, true), 2);
    Test.assertEqual(WeatherData.windLevel(null), 0);
    Test.assertEqual(WeatherData.windLevel(9), 1);
    Test.assertEqual(WeatherData.windLevel(25.0), 2);
    Test.assertEqual(WeatherData.windLevel(45), 3);
    return true;
}

(:test)
function outlookCoversNextSixHours(logger as Test.Logger) as Boolean {
    var fixture = forecastFixture();
    var temps = [];
    var codes = [];
    for (var i = 0; i < 27; i += 1) {
        temps.add(10.0 + i);
        codes.add(i == 6 ? 61 : 3);
    }
    fixture["hourly"]["temperature_2m"] = temps;
    fixture["hourly"]["weather_code"] = codes;
    var forecast = WeatherData.selectForecast(fixture, 1800);
    // Intervals starting at 0:00..6:00 overlap 0:30..6:30; current temperature is 12.5.
    var outlook = WeatherData.outlook(forecast, 1800, 6 * 3600);
    Test.assertEqual(outlook["minTemp"], 10.0);
    Test.assertEqual(outlook["maxTemp"], 16.0);
    Test.assertEqual(outlook["minChance"], 0);
    Test.assertEqual(outlook["maxChance"], 40);
    Test.assertEqual(outlook["laterCondition"], 61);
    return true;
}

(:test)
function mapsWeatherCodes(logger as Test.Logger) as Boolean {
    Test.assertEqual(Icons.kind(0), Icons.CLEAR);
    Test.assertEqual(Icons.kind(2), Icons.PARTLY);
    Test.assertEqual(Icons.kind(48), Icons.FOG);
    Test.assertEqual(Icons.kind(67), Icons.FREEZING);
    Test.assertEqual(Icons.kind(81), Icons.RAIN);
    Test.assertEqual(Icons.kind(86), Icons.SNOW);
    Test.assertEqual(Icons.kind(99), Icons.STORM);
    Test.assertEqual(Icons.kind(42), Icons.UNKNOWN);
    Test.assertEqual(Format.compass(350), "N");
    Test.assertEqual(Format.compass(200), "S");
    return true;
}
