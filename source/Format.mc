import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;

// Display formatting that follows the watch's unit and clock settings.
// Source units are Open-Meteo defaults: Celsius, km/h and millimetres.
(:glance)
module Format {
    function numeric(value) as Float? {
        return WeatherData.isNumeric(value) ? value.toFloat() : null;
    }

    function rounded(value as Float) as Number {
        return Math.round(value).toNumber();
    }

    function statute(setting) as Boolean {
        return setting == System.UNIT_STATUTE;
    }

    function temperature(celsius) as String {
        var value = numeric(celsius);
        if (value == null) {
            return "--";
        }
        if (statute(System.getDeviceSettings().temperatureUnits)) {
            value = value * 1.8 + 32;
        }
        return rounded(value).toString();
    }

    function windSpeed(kmh) as String {
        var value = numeric(kmh);
        if (value == null) {
            return "--";
        }
        if (statute(System.getDeviceSettings().distanceUnits)) {
            value = value * 0.621371;
        }
        return rounded(value).toString();
    }

    function rain(mm) as String {
        var amount = rainAmount(mm);
        return amount.equals("--") ? amount : amount; // + rainUnit();
    }

    function rainAmount(mm) as String {
        var value = numeric(mm);
        if (value == null) {
            return "-.-";
        }
        if (statute(System.getDeviceSettings().distanceUnits)) {
            return (value / 25.4).format("%.2f");
        }
        return value.format("%.1f");
    }

    function rainUnit() as String {
        return statute(System.getDeviceSettings().distanceUnits) ? "in" : "mm";
    }

    function percent(value) as String {
        var number = numeric(value);
        return number == null ? "--%" : rounded(number) + "%";
    }

    function uv(value) as String {
        var number = numeric(value);
        return number == null ? "--" : rounded(number).toString();
    }

    function compass(degrees) as String {
        var value = numeric(degrees);
        if (value == null) {
            return "--";
        }
        var directions = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"];
        var index = rounded(value / 45.0) % 8;
        if (index < 0) {
            index += 8;
        }
        return directions[index];
    }

    // Times are shown in the watch's time zone.
    function hour(time as Number) as String {
        var info = Gregorian.info(new Time.Moment(time), Time.FORMAT_SHORT);
        var value = info.hour as Number;
        if (System.getDeviceSettings().is24Hour) {
            return value.toString();
        }
        var display = value % 12 == 0 ? 12 : value % 12;
        return display + (value < 12 ? "a" : "p");
    }

    // Daily times are local midnight; noon avoids small time-zone offsets changing the day.
    function weekday(time as Number) as String {
        var info = Gregorian.info(new Time.Moment(time + 43200), Time.FORMAT_MEDIUM);
        return info.day_of_week as String;
    }

    function age(seconds as Number) as String {
        var value = shortAge(seconds);
        return value.equals("now") ? "just now" : value + " ago";
    }

    function shortAge(seconds as Number) as String {
        if (seconds < 60) {
            return "now";
        }
        if (seconds < 3600) {
            return (seconds / 60) + "m";
        }
        if (seconds < 172800) {
            return (seconds / 3600) + "h";
        }
        return (seconds / 86400) + "d";
    }
}
