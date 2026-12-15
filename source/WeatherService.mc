import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;

// Runs every 15 minutes (best effort) and refreshes weather for the saved location.
// It never activates GPS or calls the reverse-geocoding service.
(:background)
class WeatherService extends System.ServiceDelegate {
    private var _location as Dictionary? = null;
    private var _client as WeatherClient? = null;

    function initialize() {
        ServiceDelegate.initialize();
    }

    function onTemporalEvent() as Void {
        var location = WeatherStore.getLocation();
        if (location == null || location["lat"] == null || location["lon"] == null) {
            Background.exit(false);
            return;
        }
        _location = location;
        _client = new WeatherClient(method(:onWeather));
        _client.request(location["lat"], location["lon"]);
    }

    function onWeather(client, forecast, error) as Void {
        var now = Time.now().value();
        if (forecast != null && _location != null) {
            WeatherStore.commit(_location, forecast, now);
            Background.exit(true);
        } else {
            WeatherStore.recordFailure(error == null ? "Update failed" : error, now);
            Background.exit(false);
        }
    }
}
