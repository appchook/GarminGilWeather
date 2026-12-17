import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// <icon> current temp | 6-hour temperature max over min -> 6-hour precipitation chance max over min.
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
        var white = stale ? Graphics.COLOR_ORANGE : Graphics.COLOR_WHITE;
        var blue = stale ? Graphics.COLOR_ORANGE : Icons.WATER;
        var current = Format.temperature(fields[4].toFloat()) + "°";
        var minTemp = Format.temperature(outlook["minTemp"]) + "°";
        var maxTemp = Format.temperature(outlook["maxTemp"]) + "°";
        var minChance = Format.percent(outlook["minChance"]);
        var maxChance = Format.percent(outlook["maxChance"]);

        // The glance canvas extends past the round bezel, so lay out within the visible part.
        var usable = width * 0.86;
        var mainFont = Graphics.FONT_SMALL;
        var font = Graphics.FONT_TINY;
        if (dc.getFontHeight(font) * 2 > height) {
            font = Graphics.FONT_XTINY;
        }
        var icon = height * 0.55;
        var gap = width * 0.03;
        var mainTempWidth = dc.getTextWidthInPixels(current, mainFont);

        //var arrow = width * 0.07;
        var needed = icon + mainTempWidth + gap * 5.5 + gap
            + rangeWidth(dc, font, minTemp, maxTemp) + rangeWidth(dc, font, minChance, maxChance);
        if (needed > usable) {
            mainFont = Graphics.FONT_TINY;
            needed = icon + mainTempWidth + gap * 5.5 + gap
                + rangeWidth(dc, font, minTemp, maxTemp) + rangeWidth(dc, font, minChance, maxChance);
            if (needed > usable) {
                gap = maximum(4, gap - (needed - usable) / 5.5);
            }
        }

        var middle = height / 2;
        var x = icon / 2;
        Icons.weather(dc, fields[3].toNumber(), summary["isDay"], x, middle, icon);
        x += icon / 2 + gap;
        dc.setColor(white, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, middle, mainFont, current, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        
        dc.setColor(Graphics.COLOR_YELLOW, Graphics.COLOR_TRANSPARENT);
        dc.drawText(icon / 2 + (mainTempWidth / 2), height / 6, Graphics.FONT_XTINY, "Gil's", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        dc.drawText(icon / 2 + (mainTempWidth / 2), height * 5 / 6 , Graphics.FONT_XTINY, "weather", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        
        dc.setColor(white, Graphics.COLOR_TRANSPARENT);
        x += dc.getTextWidthInPixels(current, mainFont) + gap * 2;

        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x, height * 0.2, x, height * 0.8);
        dc.setPenWidth(1);
        x += gap * 2;

        x += drawRange(dc, x, middle, font, minTemp, maxTemp, white) + gap;

        /*
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x, middle, x + arrow - 4, middle);
        dc.setPenWidth(1);
        dc.fillPolygon([[x + arrow, middle], [x + arrow - 7, middle - 5], [x + arrow - 7, middle + 5]]);
        x += arrow + gap;
        */
        x += gap * 2;
        drawRange(dc, x, middle, font, minChance, maxChance, blue);
    }

    function rangeWidth(dc as Graphics.Dc, font as Graphics.FontType, low as String, high as String) as Number {
        return maximum(dc.getTextWidthInPixels(low, font), dc.getTextWidthInPixels(high, font)).toNumber();
    }

    // Maximum above a divider, minimum below it, centred on the line.
    function drawRange(dc as Graphics.Dc, x as Numeric, middle as Numeric, font as Graphics.FontType,
        low as String, high as String, color as Number) as Number {
        var fontHeight = dc.getFontHeight(font);
        var width = rangeWidth(dc, font, low, high);
        var center = x + width / 2;
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(center, middle - fontHeight - 1, font, high, Graphics.TEXT_JUSTIFY_CENTER);
        dc.drawText(center, middle + 1, font, low, Graphics.TEXT_JUSTIFY_CENTER);
        dc.setPenWidth(2);
        dc.drawLine(x, middle, x + width, middle);
        dc.setPenWidth(1);
        return width;
    }

    function maximum(first as Numeric, second as Numeric) as Numeric {
        return first > second ? first : second;
    }
}
