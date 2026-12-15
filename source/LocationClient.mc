import Toybox.Communications;
import Toybox.Lang;
import Toybox.PersistedContent;

// Resolves a freshly acquired GPS fix to a place name with BigDataCloud.
// The completion is invoked as (client, place dictionary or null).
class LocationClient {
    private var _completion as Method;

    function initialize(completion as Method) {
        _completion = completion;
    }

    function request(latitude as Numeric, longitude as Numeric) as Void {
        Communications.makeWebRequest(
            "https://api.bigdatacloud.net/data/reverse-geocode-client",
            {
                "latitude" => latitude.format("%.5f"),
                "longitude" => longitude.format("%.5f"),
                "localityLanguage" => "en"
            },
            { :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON },
            method(:onResponse)
        );
    }

    function onResponse(code as Number,
        data as Dictionary or String or ByteArray or PersistedContent.Iterator or Null) as Void {
        if (code != 200 || !(data instanceof Lang.Dictionary)) {
            _completion.invoke(self, null);
            return;
        }
        // Only accept coordinate-based results, never the service's IP-based fallback.
        var source = data["lookupSource"];
        if (!(source instanceof Lang.String) || !source.equals("coordinates")) {
            _completion.invoke(self, null);
            return;
        }
        var city = text(data["city"]);
        if (city == null) {
            city = text(data["locality"]);
        }
        var place = {
            "city" => city,
            "region" => text(data["principalSubdivision"]),
            "country" => text(data["countryName"]),
            "countryCode" => text(data["countryCode"])
        };
        if (place["city"] == null && place["region"] == null && place["country"] == null) {
            _completion.invoke(self, null);
            return;
        }
        _completion.invoke(self, place);
    }

    function text(value) as String? {
        if (value instanceof Lang.String && value.length() > 0) {
            return value;
        }
        return null;
    }
}
