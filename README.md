# Gil Weather

A Connect IQ watch app for the fēnix 8 47mm/51mm (`fenix847mm`) with Open-Meteo forecasts, a glance, 15-minute background refresh and a complication for watch faces. See [REQUIREMENTS.md](REQUIREMENTS.md) and [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md).

## Build and install

Build with the Connect IQ SDK (or the Monkey C VS Code extension):

```powershell
monkeyc -f monkey.jungle -d fenix847mm -o bin\GilWeather.prg -y <path-to-developer_key> -r
```

To sideload, connect the watch by USB and copy `bin\GilWeather.prg` to `GARMIN\APPS` on the watch.

Run the unit tests (the simulator must be running):

```powershell
monkeyc -f monkey.jungle -d fenix847mm -o bin\GilWeatherTests.prg -y <path-to-developer_key> -t
monkeydo bin\GilWeatherTests.prg fenix847mm /t
```

## Using the app

| Page | Controls |
| --- | --- |
| Now | **Start** or tap the satellite icon: acquire a fresh GPS fix |
| Hourly | Swipe left/right or **Start**: later hours; **Back**: earlier hours, then Now |
| Daily | Today is excluded; shows the next four days |

Up/Down or vertical swipes move between pages. Times follow the watch's time zone and 12/24-hour setting; units follow the watch's temperature and distance settings.

An hourly column labelled *9* shows the 9:00 temperature, condition and wind, plus rain amount and chance for 9:00–10:00.

Wind meters show 1–3 segments for light (under 20 km/h), medium (under 39 km/h) and strong wind. Rain bars fill in quarters. Hourly thresholds are 0.1, 1, 2.5 and 7.6 mm; daily thresholds are 0.2, 2.5, 10 and 25 mm.

The glance shows the current condition with the lowest temperature and precipitation chance over the next six hours. It then shows the condition expected in six hours, with the highest temperature and chance over that period.

## Watch-face complication

The app publishes one public complication. Its `longLabel` is **`Gil Weather data`**, and it uses complication resource ID `0`. The value is an ASCII string:

```
1|<updated>|<interval_end>|<wmo>|<temp_c>|<precip_pct>|<rain_mm>|<uv>
```

| Field | Meaning |
| --- | --- |
| `1` | Format version. Ignore values with any other version. |
| `updated` | Unix time (UTC seconds) of the weather fetch. Use it to detect stale data. |
| `interval_end` | Unix time ending the hour interval used for chance, rain and UV, which started one hour earlier. |
| `wmo` | Current [WMO weather code](https://open-meteo.com/en/docs) from Open-Meteo, for example 0 for clear, 3 for overcast, 61–65 for rain and 95 for thunderstorm. |
| `temp_c` | Current temperature in °C, rounded to one decimal place. |
| `precip_pct` | Precipitation chance for the interval, including rain or snow (0–100). |
| `rain_mm` | Forecast rain for the interval in mm, rounded to two decimal places. |
| `uv` | UV index at the start of the interval, rounded to one decimal place. |

An unavailable field is `-`, never `0`. Before the first successful fetch, the value is `1|-|-|-|-|-|-|-`. If an update fails, the previous value and its `updated` time remain in place.

### Subscribing from a watch face

The watch face needs the `ComplicationSubscriber` permission. Look up the complication once by label, then save its ID:

```monkeyc
var iterator = Complications.getComplications();
var complication = iterator.next();
while (complication != null) {
    if ("Gil Weather data".equals(complication.longLabel)) {
        mWeatherId = complication.complicationId;
        Storage.setValue("weatherComplication", mWeatherId);
        break;
    }
    complication = iterator.next();
}
Complications.registerComplicationChangeCallback(method(:onComplicationChanged));
Complications.subscribeToUpdates(mWeatherId);
```

In the callback, read `Complications.getComplication(id).value` and split on `|`. Catch `ComplicationNotFoundException` in case the app is uninstalled.

## Privacy and providers

- [Open-Meteo](https://open-meteo.com/) receives the saved coordinates on every weather refresh. Free access is limited to non-commercial use.
- [BigDataCloud](https://www.bigdatacloud.com/docs/free-api/free-reverse-geocode-to-city-api) receives the coordinates only after a fresh GPS fix in the app. It also sees the phone's IP address. The app accepts only coordinate-based results and rejects IP-based fallback.
- Requests travel through the paired phone, so they fail without a phone connection.

## Known limitations

- Background refresh is best effort: the system can delay or skip temporal events, and the background process has a 30-second limit.
- GPS is acquired only when the app is opened and the location is at least six hours old, or when requested manually. Background refreshes reuse the last location.
- After a background update, complication delivery to watch faces still needs testing on a real watch. A community report describes delayed delivery on another device until the app is opened.
- Daily day names use the watch's time zone. Near midnight while travelling across time zones, the day label can be wrong.
- In the simulator, GPS callbacks require **Simulation → Activity Data** to be playing and **Settings → Set GPS Quality** to be at least Usable. Otherwise, positions arrive as last-known and are ignored.
