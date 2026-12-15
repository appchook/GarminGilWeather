import Toybox.Lang;
import Toybox.Position;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// Coordinates foreground GPS acquisition, place-name lookup and weather refresh.
class WeatherController {
    const IDLE = 0;
    const GPS = 1;
    const GEOCODE = 2;
    const WEATHER = 3;

    const LOCATION_MAX_AGE = 6 * 3600;
    const WEATHER_MAX_AGE = 15 * 60;
    const GPS_TIMEOUT_MS = 120000;

    var phase as Number = IDLE;
    var refreshing as Boolean = false;
    var message as String? = null;
    var snapshot as Dictionary? = null;
    var failure as Dictionary? = null;

    private var _timer as Timer.Timer? = null;
    private var _fix as Dictionary? = null;
    private var _location as Dictionary? = null;
    private var _geocoder as LocationClient? = null;
    private var _client as WeatherClient? = null;

    function initialize() {
        snapshot = WeatherStore.getSnapshot();
        failure = WeatherStore.getFailure();
    }

    function acquiring() as Boolean {
        return phase != IDLE;
    }

    function reload() as Void {
        snapshot = WeatherStore.getSnapshot();
        failure = WeatherStore.getFailure();
        WatchUi.requestUpdate();
    }

    function start() as Void {
        WeatherStore.publish(snapshot);
        var location = WeatherStore.getLocation();
        var now = Time.now().value();
        if (location == null || !(location["time"] instanceof Lang.Number)
            || now - location["time"] >= LOCATION_MAX_AGE) {
            acquire();
            return;
        }
        if (snapshot == null || !(snapshot["updated"] instanceof Lang.Number)
            || snapshot["version"] != WeatherData.SNAPSHOT_VERSION
            || now - snapshot["updated"] >= WEATHER_MAX_AGE
            || !WeatherStore.sameLocation(location, snapshot)) {
            refresh(location);
        }
    }

    // Always starts a fresh fix, even if the saved one is recent.
    function acquire() as Void {
        if (phase == GPS) {
            return;
        }
        cancel();
        phase = GPS;
        message = null;
        Position.enableLocationEvents(Position.LOCATION_CONTINUOUS, method(:onPosition));
        _timer = new Timer.Timer();
        _timer.start(method(:onTimeout), GPS_TIMEOUT_MS, false);
        WatchUi.requestUpdate();
    }

    function onPosition(info as Position.Info) as Void {
        if (phase != GPS) {
            return;
        }
        var position = info.position;
        var accuracy = info.accuracy;
        // Wait for a real fix; a last-known position is not a fresh location.
        if (position == null || accuracy == null || accuracy < Position.QUALITY_POOR) {
            return;
        }
        stopGps();
        var degrees = position.toDegrees();
        _fix = { "lat" => degrees[0], "lon" => degrees[1], "time" => Time.now().value() };
        phase = GEOCODE;
        _geocoder = new LocationClient(method(:onPlace));
        _geocoder.request(degrees[0], degrees[1]);
        WatchUi.requestUpdate();
    }

    function onTimeout() as Void {
        if (phase == GPS) {
            stopGps();
            fail("GPS fix timed out");
        }
    }

    function onPlace(client, place) as Void {
        if (phase != GEOCODE || client != _geocoder || _fix == null) {
            return;
        }
        _geocoder = null;
        var location = {
            "lat" => _fix["lat"],
            "lon" => _fix["lon"],
            "time" => _fix["time"],
            "city" => null,
            "region" => null,
            "country" => null,
            "countryCode" => null
        };
        if (place instanceof Lang.Dictionary) {
            location["city"] = place["city"];
            location["region"] = place["region"];
            location["country"] = place["country"];
            location["countryCode"] = place["countryCode"];
        }
        WeatherStore.saveLocation(location);
        phase = WEATHER;
        startWeather(location);
    }

    function refresh(location as Dictionary) as Void {
        cancel();
        refreshing = true;
        message = null;
        startWeather(location);
    }

    function onWeather(client, forecast, error) as Void {
        if (client != _client || _location == null) {
            return;
        }
        _client = null;
        phase = IDLE;
        refreshing = false;
        var now = Time.now().value();
        if (forecast == null) {
            message = error;
            WeatherStore.recordFailure(error == null ? "Update failed" : error, now);
        } else {
            WeatherStore.commit(_location, forecast, now);
        }
        reload();
    }

    function stop() as Void {
        cancel();
    }

    private function startWeather(location as Dictionary) as Void {
        _location = location;
        _client = new WeatherClient(method(:onWeather));
        _client.request(location["lat"], location["lon"]);
        WatchUi.requestUpdate();
    }

    private function fail(text as String) as Void {
        phase = IDLE;
        refreshing = false;
        message = text;
        WatchUi.requestUpdate();
    }

    private function stopGps() as Void {
        if (_timer != null) {
            _timer.stop();
            _timer = null;
        }
        Position.enableLocationEvents(Position.LOCATION_DISABLE, null);
    }

    // Pending responses are ignored afterwards because their client no longer matches.
    private function cancel() as Void {
        if (phase == GPS) {
            stopGps();
        }
        _geocoder = null;
        _client = null;
        phase = IDLE;
        refreshing = false;
    }
}
