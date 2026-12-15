import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// <current icon> min temp / min chance  -6->  <icon in 6 hours> max temp / max chance.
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
        var outlook = summary == null ? null : summary["outlook"];
        if (updated == null || !(outlook instanceof Lang.Dictionary)) {
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, height * 0.3, Graphics.FONT_SMALL, "Weather", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.drawText(0, height * 0.72, Graphics.FONT_XTINY, "No data yet", Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
            return;
        }

        // Values older than an hour are shown in orange.
        var stale = Time.now().value() - updated > 3600;
        var font = Graphics.FONT_TINY;
        var minTemp = Format.temperature(outlook["minTemp"]) + "°";
        var maxTemp = Format.temperature(outlook["maxTemp"]) + "°";
        var minChance = Format.percent(outlook["minChance"]);
        var maxChance = Format.percent(outlook["maxChance"]);
        var icon = height * 0.62;
        var arrow = width * 0.12;
        var gap = width * 0.025;
        var blocks = blockWidth(dc, font, minTemp, minChance) + blockWidth(dc, font, maxTemp, maxChance);
        if (icon * 2 + arrow + gap * 6 + blocks > width) {
            font = Graphics.FONT_XTINY;
            blocks = blockWidth(dc, font, minTemp, minChance) + blockWidth(dc, font, maxTemp, maxChance);
            icon = minimum(icon, (width - arrow - gap * 6 - blocks) / 2);
        }

        var x = icon / 2;
        Icons.weather(dc, fields[3].toNumber(), summary["isDay"], x, height / 2, icon);
        x += icon / 2 + gap;
        x += drawBlock(dc, x, height, font, minTemp, minChance, stale) + gap;

        var middle = height / 2;
        var arrowY = middle + dc.getFontHeight(Graphics.FONT_XTINY) * 0.4;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + arrow / 2, middle - 2, Graphics.FONT_XTINY, "6",
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.setPenWidth(2);
        dc.drawLine(x, arrowY, x + arrow - 4, arrowY);
        dc.setPenWidth(1);
        dc.fillPolygon([[x + arrow, arrowY], [x + arrow - 8, arrowY - 5], [x + arrow - 8, arrowY + 5]]);
        x += arrow + gap * 2;

        Icons.weather(dc, outlook["laterCondition"], outlook["laterIsDay"], x + icon / 2, middle, icon);
        x += icon + gap;
        drawBlock(dc, x, height, font, maxTemp, maxChance, stale);
    }

    function blockWidth(dc as Graphics.Dc, font as Graphics.FontType, temp as String, chance as String) as Number {
        return (dc.getTextWidthInPixels(temp, font) * 0.7 + dc.getTextWidthInPixels(chance, font)).toNumber();
    }

    // Temperature aligned to the top, chance to the bottom, joined by a diagonal stroke.
    function drawBlock(dc as Graphics.Dc, x as Numeric, height as Numeric, font as Graphics.FontType,
        temp as String, chance as String, stale as Boolean) as Number {
        var tempWidth = dc.getTextWidthInPixels(temp, font);
        var chanceX = x + tempWidth * 0.7;
        var fontHeight = dc.getFontHeight(font);
        var middle = height * 0.5;
        dc.setColor(stale ? Graphics.COLOR_ORANGE : Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, middle - fontHeight * 0.95, font, temp, Graphics.TEXT_JUSTIFY_LEFT);
        dc.setPenWidth(2);
        dc.drawLine(x + tempWidth * 0.1, middle + fontHeight * 0.5, chanceX + 2, middle + fontHeight * 0.05);
        dc.setPenWidth(1);
        dc.setColor(stale ? Graphics.COLOR_ORANGE : Icons.WATER, Graphics.COLOR_TRANSPARENT);
        dc.drawText(chanceX, middle - fontHeight * 0.05, font, chance, Graphics.TEXT_JUSTIFY_LEFT);
        return blockWidth(dc, font, temp, chance);
    }

    function minimum(first as Numeric, second as Numeric) as Numeric {
        return first < second ? first : second;
    }
}
