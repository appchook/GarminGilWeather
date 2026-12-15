# Weather app: requirements and assumptions

Status: draft for review; no implementation or detailed plan yet.

## Requirements

- Build a Garmin Connect IQ app for the Fenix 8 using Open-Meteo weather data.
- Provide current, hourly and daily screens visually inspired by [now.jpeg](now.jpeg), [hourly.jpeg](hourly.jpeg) and [daily.jpeg](daily.jpeg). The hourly screen should be horizontally browsable, with time, condition, temperature, wind and precipitation probability; the daily screen should show the next four days, excluding today, with condition, high/low temperatures and precipitation probability.
- On the Now screen, show the city and country or state corresponding to the location used for the displayed weather.
- On the Now screen, always show a small satellite icon next to the top-right Start button to indicate its function. Pressing the button immediately requests a fresh GPS location; display "(acquiring)" in the location field while the location is acquired and processed.
- Provide forecast rain amount as well as precipitation probability, including the amount in the data available to the watch face.
- Provide a Garmin-style glance with a concise current-weather summary.
- Attempt a background weather refresh every 15 minutes.
- Publish current condition, temperature, precipitation probability, forecast rain amount and UV index for compatible watch faces.
- Use the user's location for the forecast and BigDataCloud to resolve GPS coordinates to a location name.

## Proposed assumptions

- Use original assets rather than copying Garmin's. Show at least the next 24 hours; follow watch settings for units and time format.
- Open-Meteo's **precipitation** probability can include snow as well as rain. Show forecast rain amounts numerically, with units and the relevant time period, rather than inventing intensity thresholds. Hourly rain sums cover the hour preceding their timestamp. For the watch-face amount, assume the sum for the current hour, ending at the next hourly timestamp; use the corresponding probability and label their period clearly. Use the current hour's forecast UV index.
- Request a fresh GPS fix when the app is opened if the saved location is missing or at least six hours old. Reuse the last known location for 15-minute weather refreshes rather than activating GPS every time; this should use less battery, but location may become stale while travelling. Background GPS acquisition is not assumed to be available.
- After a manual GPS update, resolve the location name and refresh the weather for the new coordinates. Keep the previous weather identified as belonging to its previous location until the new weather is available. If GPS, location-name lookup or weather retrieval fails, end the acquiring state and indicate the failure; retain the last successful data where available.
- Use BigDataCloud's free client-side reverse-geocoding service. Coordinates are sent to BigDataCloud. Do not use IP-based geolocation as a substitute for GPS. If the location name cannot be resolved, indicate that it is unavailable rather than showing an unverified or stale name.
- Weather updates are best-effort, not guaranteed every 15 minutes: scheduling, background runtime limits, connectivity and Open-Meteo availability can delay them. Show cached data and its age when updates fail; show an explicit unavailable state if no data or location exists.
- Garmin permits up to four published complications per app; each has one string or numeric value rather than multiple independently typed weather fields. The user is developing the watch face and can implement decoding. Explore encoding all five values in one documented string, subject to platform limits and compatibility testing. The condition can be a code from a fixed documented set. Existing built-in weather fields are not replaced.
- The app is for personal, non-commercial use under Open-Meteo's applicable terms. Weather requests require internet connectivity, normally through a paired phone; location permission is required and coordinates are sent to Open-Meteo.
- Confirm compatibility across the intended Fenix 8 sizes and display variants, as well as real-device behavior, during planning and testing.

## References

- [Garmin background services](https://developer.garmin.com/connect-iq/articles/core-topics/Backgrounding.html)
- [Garmin complications](https://developer.garmin.com/connect-iq/articles/core-topics/Complications.html)
- [Garmin glances](https://developer.garmin.com/connect-iq/articles/core-topics/Glances.html)
- [Open-Meteo forecast API](https://open-meteo.com/en/docs)
- [BigDataCloud free client-side reverse geocoding](https://www.bigdatacloud.com/docs/free-api/free-reverse-geocode-to-city-api)
