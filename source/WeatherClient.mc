import Toybox.Communications;
import Toybox.Lang;
import Toybox.PersistedContent;
import Toybox.Time;

// Fetches and selects an Open-Meteo forecast. Used by both the app and the background service.
// The completion is invoked as (client, forecast or null, error message or null).
(:background)
class WeatherClient {
    private var _completion as Method;

    function initialize(completion as Method) {
        _completion = completion;
    }

    function request(latitude, longitude) as Void {
        Communications.makeWebRequest(
            "https://api.open-meteo.com/v1/forecast",
            {
                "latitude" => latitude,
                "longitude" => longitude,
                "current" => "temperature_2m,apparent_temperature,weather_code,wind_speed_10m,wind_direction_10m,is_day",
                "hourly" => "temperature_2m,weather_code,wind_speed_10m,wind_direction_10m,precipitation_probability,precipitation,uv_index,is_day",
                "daily" => "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,precipitation_sum",
                "forecast_days" => 5,
                "forecast_hours" => 27,
                "timezone" => "auto",
                "timeformat" => "unixtime"
            },
            { :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON },
            method(:onResponse)
        );
    }

    function onResponse(code as Number,
        data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        if (code != 200) {
            _completion.invoke(self, null, errorText(code));
            return;
        }
        var forecast = WeatherData.selectForecast(data, Time.now().value());
        if (forecast == null) {
            _completion.invoke(self, null, "Incomplete weather data");
            return;
        }
        _completion.invoke(self, forecast, null);
    }

    function errorText(code as Number) as String {
        if (code == Communications.BLE_CONNECTION_UNAVAILABLE) {
            return "No phone connection";
        }
        if (code == Communications.NETWORK_REQUEST_TIMED_OUT || code == Communications.BLE_HOST_TIMEOUT
            || code == Communications.BLE_SERVER_TIMEOUT) {
            return "Weather timed out";
        }
        if (code == Communications.NETWORK_RESPONSE_TOO_LARGE
            || code == Communications.NETWORK_RESPONSE_OUT_OF_MEMORY) {
            return "Weather data too large";
        }
        return "Weather error " + code;
    }
}
