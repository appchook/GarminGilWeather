import Toybox.Lang;

// Pure data handling: Open-Meteo response selection and the watch-face payload.
(:background, :glance)
module WeatherData {
    // version|updated|interval_end|wmo|temp_c|precip_pct|rain_mm|uv
    const UNAVAILABLE_PAYLOAD = "1|-|-|-|-|-|-|-";
    // Increment when the stored forecast layout changes, so old caches are refreshed.
    const SNAPSHOT_VERSION = 2;
    const HOURS = 24;

    function isNumeric(value) as Boolean {
        return value instanceof Lang.Number || value instanceof Lang.Float
            || value instanceof Lang.Double || value instanceof Lang.Long;
    }

    function arrayValue(values, index as Number) {
        if (!(values instanceof Lang.Array) || index < 0 || index >= values.size()) {
            return null;
        }
        return values[index];
    }

    function fieldValue(source, name as String, index as Number) {
        if (!(source instanceof Lang.Dictionary)) {
            return null;
        }
        return arrayValue(source[name], index);
    }

    // Returns the forecast to store, or null if the response is malformed or incomplete.
    // Each stored hour covers the interval starting at "time": temperature, condition and wind
    // are the values at that time, while rain and its probability come from the next Open-Meteo
    // entry, because Open-Meteo reports those for the hour ending at the timestamp.
    // The first entry is the interval containing "now", followed by HOURS future intervals.
    function selectForecast(response, now as Number) as Dictionary? {
        if (!(response instanceof Lang.Dictionary)) {
            return null;
        }
        var current = response["current"];
        var hourly = response["hourly"];
        var daily = response["daily"];
        if (!(current instanceof Lang.Dictionary) || !(hourly instanceof Lang.Dictionary)
            || !(daily instanceof Lang.Dictionary)) {
            return null;
        }
        var hours = hourly["time"];
        var days = daily["time"];
        if (!(hours instanceof Lang.Array) || !(days instanceof Lang.Array) || days.size() < 5) {
            return null;
        }

        var hourIndex = -1;
        var previous = -1;
        for (var i = 0; i < hours.size(); i += 1) {
            var time = hours[i];
            if (!(time instanceof Lang.Number) || time <= previous) {
                return null;
            }
            if (time <= now) {
                hourIndex = i;
            }
            previous = time;
        }
        if (hourIndex < 0 || hourIndex + HOURS + 1 >= hours.size()) {
            return null;
        }

        var selectedHours = [];
        for (var j = hourIndex; j <= hourIndex + HOURS; j += 1) {
            selectedHours.add({
                "time" => hours[j],
                "temperature" => fieldValue(hourly, "temperature_2m", j),
                "condition" => fieldValue(hourly, "weather_code", j),
                "isDay" => fieldValue(hourly, "is_day", j),
                "windSpeed" => fieldValue(hourly, "wind_speed_10m", j),
                "windDirection" => fieldValue(hourly, "wind_direction_10m", j),
                "uv" => fieldValue(hourly, "uv_index", j),
                "probability" => fieldValue(hourly, "precipitation_probability", j + 1),
                "rain" => fieldValue(hourly, "precipitation", j + 1)
            });
        }

        var selectedDays = [];
        for (var k = 0; k < days.size(); k += 1) {
            if (!(days[k] instanceof Lang.Number)) {
                return null;
            }
            selectedDays.add({
                "time" => days[k],
                "condition" => fieldValue(daily, "weather_code", k),
                "high" => fieldValue(daily, "temperature_2m_max", k),
                "low" => fieldValue(daily, "temperature_2m_min", k),
                "probability" => fieldValue(daily, "precipitation_probability_max", k),
                "rain" => fieldValue(daily, "precipitation_sum", k) 
            });
        }

        return {
            "current" => {
                "temperature" => current["temperature_2m"],
                "apparent" => current["apparent_temperature"],
                "condition" => current["weather_code"],
                "isDay" => current["is_day"],
                "windSpeed" => current["wind_speed_10m"],
                "windDirection" => current["wind_direction_10m"]
            },
            "hours" => selectedHours,
            "days" => selectedDays
        };
    }

    function entries(forecast, key as String) as Array {
        if (!(forecast instanceof Lang.Dictionary) || !(forecast[key] instanceof Lang.Array)) {
            return [];
        }
        return forecast[key];
    }

    // The hour interval containing "now", or null if the cached data doesn't cover it.
    function currentHour(forecast, now as Number) as Dictionary? {
        var hours = entries(forecast, "hours");
        for (var i = 0; i < hours.size(); i += 1) {
            var hour = hours[i];
            if (hour instanceof Lang.Dictionary && hour["time"] instanceof Lang.Number
                && hour["time"] <= now && now < hour["time"] + 3600) {
                return hour;
            }
        }
        return null;
    }

    // Hour intervals starting in the future, so cached data never shows past hours.
    function upcomingHours(forecast, now as Number) as Array {
        var result = [];
        var hours = entries(forecast, "hours");
        for (var i = 0; i < hours.size(); i += 1) {
            var hour = hours[i];
            if (hour instanceof Lang.Dictionary && hour["time"] instanceof Lang.Number
                && hour["time"] > now) {
                result.add(hour);
            }
        }
        return result;
    }

    // Daily times are local midnight at the forecast location.
    function todayEntry(forecast, now as Number) as Dictionary? {
        var days = entries(forecast, "days");
        for (var i = 0; i < days.size(); i += 1) {
            var day = days[i];
            if (day instanceof Lang.Dictionary && day["time"] instanceof Lang.Number
                && day["time"] <= now && now < day["time"] + 86400) {
                return day;
            }
        }
        return null;
    }

    function upcomingDays(forecast, now as Number, count as Number) as Array {
        var result = [];
        var days = entries(forecast, "days");
        for (var i = 0; i < days.size() && result.size() < count; i += 1) {
            var day = days[i];
            if (day instanceof Lang.Dictionary && day["time"] instanceof Lang.Number
                && day["time"] > now) {
                result.add(day);
            }
        }
        return result;
    }

    // 0-4 rain level for the bar graphs. Hourly thresholds follow common rain-rate classes
    // (light < 2.5mm/h, heavy >= 7.6mm/h); daily thresholds are for 24-hour totals.
    function rainLevel(mm, daily as Boolean) as Number {
        if (!isNumeric(mm)) {
            return 0;
        }
        var limits = daily ? [0.2, 2.5, 10.0, 25.0] : [0.1, 1.0, 2.5, 7.6];
        var level = 0;
        for (var i = 0; i < limits.size(); i += 1) {
            if (mm >= limits[i]) {
                level = i + 1;
            }
        }
        return level;
    }

    // 1 light (< 20 km/h, up to a gentle breeze), 2 medium (< 39 km/h), 3 strong; 0 if unknown.
    function windLevel(kmh) as Number {
        if (!isNumeric(kmh)) {
            return 0;
        }
        return kmh < 20 ? 1 : (kmh < 39 ? 2 : 3);
    }

    // Minimum and maximum temperature and precipitation chance over the hour intervals that
    // overlap the next "span" seconds, plus the condition expected at the end of that span.
    function outlook(forecast, now as Number, span as Number) as Dictionary? {
        var hours = entries(forecast, "hours");
        var current = forecast instanceof Lang.Dictionary ? forecast["current"] : null;
        var end = now + span;
        var temps = [];
        var chances = [];
        var later = null;
        if (current instanceof Lang.Dictionary && isNumeric(current["temperature"])) {
            temps.add(current["temperature"]);
        }
        for (var i = 0; i < hours.size(); i += 1) {
            var hour = hours[i];
            if (!(hour instanceof Lang.Dictionary) || !(hour["time"] instanceof Lang.Number)) {
                continue;
            }
            var start = hour["time"];
            if (start + 3600 <= now || start >= end) {
                continue;
            }
            if (isNumeric(hour["temperature"])) {
                temps.add(hour["temperature"]);
            }
            if (isNumeric(hour["probability"])) {
                chances.add(hour["probability"]);
            }
            later = hour;
        }
        if (temps.size() == 0 && chances.size() == 0) {
            return null;
        }
        return {
            "minTemp" => extreme(temps, false),
            "maxTemp" => extreme(temps, true),
            "minChance" => extreme(chances, false),
            "maxChance" => extreme(chances, true),
            "laterCondition" => later == null ? null : later["condition"],
            "laterIsDay" => later == null ? null : later["isDay"]
        };
    }

    function extreme(values as Array, highest as Boolean) {
        var result = null;
        for (var i = 0; i < values.size(); i += 1) {
            if (result == null || (highest ? values[i] > result : values[i] < result)) {
                result = values[i];
            }
        }
        return result;
    }

    function payloadValue(value, decimals as Number) as String {
        if (value instanceof Lang.Number || value instanceof Lang.Long) {
            return value.toString();
        }
        if (value instanceof Lang.Float || value instanceof Lang.Double) {
            return value.format("%." + decimals + "f");
        }
        return "-";
    }

    function complication(snapshot) as String? {
        if (!(snapshot instanceof Lang.Dictionary)) {
            return null;
        }
        var forecast = snapshot["forecast"];
        var hours = entries(forecast, "hours");
        if (hours.size() == 0 || !(hours[0] instanceof Lang.Dictionary)
            || !(forecast["current"] instanceof Lang.Dictionary)) {
            return null;
        }
        var current = forecast["current"];
        var hour = hours[0];
        var intervalEnd = hour["time"] instanceof Lang.Number ? hour["time"] + 3600 : null;
        return "1|" + payloadValue(snapshot["updated"], 0)
            + "|" + payloadValue(intervalEnd, 0)
            + "|" + payloadValue(current["condition"], 0)
            + "|" + payloadValue(current["temperature"], 1)
            + "|" + payloadValue(hour["probability"], 0)
            + "|" + payloadValue(hour["rain"], 2)
            + "|" + payloadValue(hour["uv"], 1);
    }

    function splitText(text as String, delimiter as String) as Array<String> {
        var result = [];
        var rest = text;
        var index = rest.find(delimiter);
        while (index != null) {
            result.add(rest.substring(0, index));
            rest = rest.substring(index + delimiter.length(), rest.length());
            index = rest.find(delimiter);
        }
        result.add(rest);
        return result;
    }

    function parsePayload(value) as Array<String>? {
        if (!(value instanceof Lang.String)) {
            return null;
        }
        var fields = splitText(value, "|");
        if (fields.size() != 8 || !fields[0].equals("1")) {
            return null;
        }
        return fields;
    }
}
