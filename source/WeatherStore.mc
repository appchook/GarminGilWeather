import Toybox.Application.Storage;
import Toybox.Complications;
import Toybox.Lang;
import Toybox.System;

// Persistent state shared by the foreground app, background service and glance.
(:background, :glance)
module WeatherStore {
    const LOCATION_KEY = "location";
    const SNAPSHOT_KEY = "snapshot";
    const FAILURE_KEY = "failure";
    const SUMMARY_KEY = "summary";

    function getDictionary(key as String) as Dictionary? {
        var value = Storage.getValue(key);
        return value instanceof Lang.Dictionary ? value : null;
    }

    function getLocation() as Dictionary? {
        return getDictionary(LOCATION_KEY);
    }

    function getSnapshot() as Dictionary? {
        return getDictionary(SNAPSHOT_KEY);
    }

    function getFailure() as Dictionary? {
        return getDictionary(FAILURE_KEY);
    }

    function saveLocation(location as Dictionary) as Void {
        Storage.setValue(LOCATION_KEY, location);
    }

    function sameLocation(first, second) as Boolean {
        return first instanceof Lang.Dictionary && second instanceof Lang.Dictionary
            && first["time"] == second["time"]
            && first["lat"] == second["lat"]
            && first["lon"] == second["lon"];
    }

    // Saves weather only if it belongs to the latest saved location and is not older
    // than the weather already stored, so late responses cannot overwrite newer data.
    function commit(location as Dictionary, forecast as Dictionary, updated as Number) as Boolean {
        if (!sameLocation(location, getLocation())) {
            return false;
        }
        var existing = getSnapshot();
        if (existing != null && existing["updated"] instanceof Lang.Number
            && sameLocation(location, existing) && existing["updated"] > updated) {
            return false;
        }
        var snapshot = {
            "version" => WeatherData.SNAPSHOT_VERSION,
            "updated" => updated,
            "lat" => location["lat"],
            "lon" => location["lon"],
            "time" => location["time"],
            "city" => location["city"],
            "region" => location["region"],
            "country" => location["country"],
            "countryCode" => location["countryCode"],
            "forecast" => forecast
        };
        Storage.setValue(SNAPSHOT_KEY, snapshot);
        Storage.deleteValue(FAILURE_KEY);
        publish(snapshot);
        return true;
    }

    function recordFailure(message as String, time as Number) as Void {
        Storage.setValue(FAILURE_KEY, { "time" => time, "message" => message });
    }

    function publish(snapshot) as Void {
        var value = snapshot == null ? null : WeatherData.complication(snapshot);
        if (value == null) {
            value = WeatherData.UNAVAILABLE_PAYLOAD;
        }
        var isDay = null;
        var outlook = null;
        if (snapshot instanceof Lang.Dictionary) {
            var forecast = snapshot["forecast"];
            if (forecast instanceof Lang.Dictionary && forecast["current"] instanceof Lang.Dictionary) {
                isDay = forecast["current"]["isDay"];
            }
            if (snapshot["updated"] instanceof Lang.Number) {
                outlook = WeatherData.outlook(forecast, snapshot["updated"], 6 * 3600);
            }
        }
        // The glance reads only this small summary to stay within its memory limit.
        Storage.setValue(SUMMARY_KEY, { "value" => value, "isDay" => isDay, "outlook" => outlook });
        if (Toybox has :Complications) {
            try {
                Complications.updateComplication(0, { :value => value });
            } catch (e) {
                System.println("Complication update failed: " + e.getErrorMessage());
            }
        }
    }
}
