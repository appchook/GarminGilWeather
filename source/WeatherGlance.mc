import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// Reads only the small cached summary to stay within the glance memory limit.
(:glance)
class WeatherGlance extends WatchUi.GlanceView {
    function initialize() {
        GlanceView.initialize();
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        var width = dc.getWidth();
        var height = dc.getHeight();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        var summary = WeatherStore.getDictionary(WeatherStore.SUMMARY_KEY);
        var fields = summary == null ? null : WeatherData.parsePayload(summary["value"]);
        var updated = fields == null ? null : fields[1].toNumber();
        if (updated == null) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, height * 0.3, Graphics.FONT_SMALL, "Weather", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, height * 0.72, Graphics.FONT_XTINY, "No data yet", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        var iconSize = height * 0.8;
        Icons.weather(dc, fields[3].toNumber(), summary["isDay"], iconSize / 2, height / 2, iconSize);
        var x = iconSize + width * 0.04;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, height * 0.3, Graphics.FONT_SMALL,
            Format.temperature(fields[4].toFloat()) + "°  " + Format.percent(fields[5].toNumber()),
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var age = Time.now().value() - updated;
        var city = summary["city"];
        var detail = (city instanceof Lang.String ? city + ", " : "") + Format.shortAge(age);
        dc.setColor(age > 3600 ? Graphics.COLOR_ORANGE : Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, height * 0.72, Graphics.FONT_XTINY, detail,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
