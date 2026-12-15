# Fenix 8 weather app: implementation plan

Based on [requirements and assumptions](REQUIREMENTS.md). This is a plan, not an implementation.

## 1. Validate the highest-risk integrations first

1. Use the installed Connect IQ SDK to identify the exact Fenix 8 device targets, screen sizes, memory limits and available simulator profiles. Install missing device profiles only if required. Set up a minimal device app with glance, background and complication publisher permissions.
2. Prototype an Open-Meteo background request and persistent storage with the app closed. Measure response size, memory usage and execution time against device limits.
3. Publish a representative string complication from the background service and verify with a small subscriber watch face. Test on a real Fenix 8 without reopening the app: simulator behavior alone is not sufficient. There is a [community report](https://forums.garmin.com/developer/connect-iq/f/discussion/442985/custom-complication-published-via-updatecomplication-from-background-service-doesn-t-reach-watch-face-until-app-is-opened-closed) of delayed delivery on another device; treat this as a risk, not a confirmed Fenix 8 defect.
4. If any gate fails, document the evidence and agree on a compliant alternative before treating that requirement as complete.

## 2. Project and data model

- Create the Monkey C project, manifest, device resources and signing/build configuration. Add communications, position, background and complication publisher permissions as required by the SDK.
- Define a compact, versioned weather snapshot: coordinates and fix time; resolved locality and its associated coordinates; fetch time; current conditions; hourly entries; daily entries; and explicit missing/error states. Store only supported persistent types and observe the 32 KB per-value limit and device storage limits.
- Keep each displayed weather snapshot tied to the coordinates used to fetch it. Guard asynchronous callbacks and overlapping foreground/background requests so an older result cannot overwrite a newer location or forecast. Use a single coherent committed snapshot, subject to verified storage behavior.
- Keep GPS coordinates, location names and weather data local except for the requests necessary to the two chosen providers. Never include a real location in logs or committed test fixtures.

## 3. Location and refresh flow

1. On first open, or when the saved fix is at least six hours old, request a one-shot GPS fix. Pressing Start on Now always initiates a fresh fix, even if the existing one is recent. Keep the satellite icon visible in every Now-screen state.
2. During GPS acquisition, reverse geocoding and weather processing, show `(acquiring)`. After a fresh fix, request the locality from BigDataCloud and weather from Open-Meteo; only accept results for the latest request. Use `city`, falling back to `locality`, plus country or state when available.
3. On success, display the new forecast with its matching location. If reverse geocoding fails but weather succeeds, show the new forecast with location unavailable; do not attach the previous location name. If GPS or weather retrieval fails, show the failure and retain the last successful weather with its correct location and age. Clear the acquiring state on every terminal outcome, including timeout, denied permission and missing connectivity.
4. Register a 15-minute temporal background event. Reuse the saved GPS coordinates for weather only; do not activate GPS or call BigDataCloud with saved coordinates in the background. Publish a new snapshot and complication after a successful refresh. Handle scheduler delays, timeout, reboot and registration lifecycle; surface failed or stale updates.

## 4. Open-Meteo integration

- Request only needed fields: current temperature, apparent temperature, weather code, wind speed and direction; hourly time, weather code, temperature, wind speed/direction, precipitation probability, rain and UV index; daily time, weather code, high/low temperature and maximum precipitation probability. Include today's high/low for Now and four full days starting tomorrow.
- Fetch at least 24 future hourly entries. Bound the hourly and daily response windows and split requests if necessary to fit the background memory/time budget; verify that the chosen API parameters actually return all required hours and days. Preserve the last complete usable snapshot if a multi-request refresh fails.
- Treat weather codes as Open-Meteo WMO codes and provide an original icon mapping, including unknown and night states. Use source units consistently; convert for display according to watch settings.
- Hourly rain and precipitation probability describe the hour **ending** at the timestamp. For the complication, select the interval containing the current time, ending at the next hourly timestamp; use its rain amount and probability. Select the corresponding current-hour UV forecast and document its timestamp. Do not present precipitation probability as rain-only probability.
- Use timestamps and location time zones carefully: verify midnight boundaries, daylight-saving changes, travel between time zones and the provider's daily timestamp semantics. Do not assume one fixed UTC offset is valid across DST transitions. If the device cannot represent the forecast location's time zone correctly, surface that limitation rather than presenting misleading times.
- Reject malformed or incomplete responses and handle unavailable fields individually; never turn missing values into zero. Show last successful update time and clear error/unavailable states.

## 5. Watch UI and glance

- Implement Now, Hourly and Daily views inspired by the supplied screenshots, using original graphics. Now shows location, current conditions, feels-like, today's high/low, precipitation probability and wind; it always shows the satellite action indicator.
- Hourly supports horizontal browsing through at least 24 future hours with condition, temperature, wind, precipitation probability and rain amount. Daily shows tomorrow through day four, with conditions, highs/lows and precipitation probability. Make the rain amount and its time period accessible without crowding the screen.
- Support the watch's buttons and touchscreen as available. Reserve Start on Now for the GPS action and provide clear navigation among views. Scale layouts for each supported Fenix 8 size and display technology.
- Implement a glance that reads the cached snapshot and shows a concise condition and temperature, plus stale/unavailable status. Opening the glance launches the app.

## 6. Watch-face data contract

- Publish one public complication with a stable resource ID and a compact, versioned ASCII string; validate actual string size and background delivery on device before finalizing. Proposed format:

  `1|<updated_utc>|<interval_end_utc>|<wmo>|<temp_c>|<precip_pct>|<rain_mm>|<uv>`

  Times are Unix seconds; temperature is Celsius; rain is millimetres for the preceding hour ending at `interval_end_utc`; probability is percent for that same interval; UV is the current-hour forecast. Use `-` for an unavailable field, never zero. The timestamp lets the watch face detect stale data. Document rounding, valid ranges, code mapping and invalid/unknown-version handling alongside the final implementation.
- Publish from both successful foreground and background refreshes. If refresh fails, retain the previous value with its original timestamp; before any successful data, publish unavailable. Do not overwrite fresh data with a late result.
- Document how the watch face discovers and subscribes to the complication and decodes the contract. The user's watch face is a separate project; use a minimal test subscriber to verify integration rather than assuming it exists here.

## 7. Verification and delivery

- Add focused automated tests for response parsing, missing/null fields, WMO mapping, unit conversion, hourly interval selection, midnight/DST and four-days-excluding-today, snapshot ordering, and complication encoding/decoding.
- In the simulator, exercise all views, buttons, GPS acquisition, connection failures, stale cache, 15-minute event registration and app restart. Compile for each installed Fenix 8 target.
- On the physical watch, confirm readable layouts, glance, satellite action, GPS and reverse-geocoding failures, permissions, background updates with the app closed, and receipt of all five fields by a subscriber. Measure background resource usage and observe repeated refreshes and battery impact; record device/firmware and any limitations.
- Deliver build/install instructions, the data contract, provider and privacy notes, test results and known limitations. Do not claim real-device or provider-policy validation until performed.

## References

- [Garmin background services](https://developer.garmin.com/connect-iq/articles/core-topics/Backgrounding.html)
- [Garmin complications](https://developer.garmin.com/connect-iq/articles/core-topics/Complications.html)
- [Garmin storage API](https://developer.garmin.com/connect-iq/api-docs/Toybox/Application/Storage.html)
- [Open-Meteo forecast API](https://open-meteo.com/en/docs)
- [BigDataCloud reverse geocoding](https://www.bigdatacloud.com/docs/free-api/free-reverse-geocode-to-city-api)
