import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;

// Original vector icons drawn at runtime, so they scale to any screen size.
(:glance)
module Icons {
    const SUN = 0xFFC233;
    const MOON = 0xE8E4C8;
    const CLOUD = 0xFFFFFF;
    const CLOUD_DARK = 0x9A9A9A;
    const WATER = 0x3DA5FF;
    const BOLT = 0xFFD21F;
    const SATELLITE = 0x9FD4FF;
    const WIND_LIGHT = 0x5CD65C;
    const WIND_MEDIUM = 0xFFB020;
    const WIND_STRONG = 0xFF4D4D;

    const CLEAR = 0;
    const PARTLY = 1;
    const OVERCAST = 2;
    const FOG = 3;
    const DRIZZLE = 4;
    const RAIN = 5;
    const FREEZING = 6;
    const SNOW = 7;
    const STORM = 8;
    const UNKNOWN = -1;    

    // Maps Open-Meteo WMO weather codes to an icon family.
    function kind(code) as Number {
        if (!(code instanceof Lang.Number)) {
            return UNKNOWN;
        }
        if (code == 0) {
            return CLEAR;
        }
        if (code == 1 || code == 2) {
            return PARTLY;
        }
        if (code == 3) {
            return OVERCAST;
        }
        if (code == 45 || code == 48) {
            return FOG;
        }
        if (code >= 51 && code <= 57) {
            return DRIZZLE;
        }
        if (code == 66 || code == 67) {
            return FREEZING;
        }
        if ((code >= 61 && code <= 65) || (code >= 80 && code <= 82)) {
            return RAIN;
        }
        if ((code >= 71 && code <= 77) || code == 85 || code == 86) {
            return SNOW;
        }
        if (code >= 95 && code <= 99) {
            return STORM;
        }
        return UNKNOWN;
    }

    function weather(dc as Graphics.Dc, code, isDay, x as Numeric, y as Numeric, size as Numeric) as Void {
        var day = !(isDay instanceof Lang.Number) || isDay != 0;
        var family = kind(code);
        if (family == CLEAR) {
            celestial(dc, day, x, y, size * 0.4);
        } else if (family == PARTLY) {
            celestial(dc, day, x + size * 0.17, y - size * 0.15, size * 0.27);
            cloud(dc, x - size * 0.06, y + size * 0.08, size * 0.8, CLOUD);
        } else if (family == OVERCAST) {
            cloud(dc, x + size * 0.14, y - size * 0.12, size * 0.62, CLOUD_DARK);
            cloud(dc, x - size * 0.06, y + size * 0.08, size * 0.8, CLOUD);
        } else if (family == FOG) {
            cloud(dc, x, y - size * 0.16, size * 0.72, CLOUD_DARK);
            dc.setColor(CLOUD, Graphics.COLOR_TRANSPARENT);
            for (var i = 0; i < 3; i += 1) {
                var lineY = y + size * (0.12 + i * 0.12);
                dc.fillRoundedRectangle(x - size * 0.38, lineY, size * 0.76, size * 0.06, size * 0.03);
            }
        } else if (family == UNKNOWN) {
            dc.setColor(CLOUD, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x, y, Graphics.FONT_SMALL, "?", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        } else {
            cloud(dc, x, y - size * 0.14, size * 0.86, CLOUD);
            precipitation(dc, family, x, y + size * 0.16, size);
        }
    }

    function precipitation(dc as Graphics.Dc, family as Number, x as Numeric, top as Numeric, size as Numeric) as Void {
        var spacing = size * 0.22;
        if (family == STORM) {
            dc.setColor(BOLT, Graphics.COLOR_TRANSPARENT);
            dc.fillPolygon(scaled(x, top, size, [
                [0.06, -0.06], [-0.1, 0.14], [0.0, 0.14], [-0.06, 0.32],
                [0.13, 0.07], [0.03, 0.07], [0.1, -0.06]
            ]));
            return;
        }
        for (var i = -1; i <= 1; i += 1) {
            var px = x + i * spacing;
            if (family == SNOW) {
                flake(dc, px, top + size * 0.12, size * 0.07);
            } else if (family == DRIZZLE || (family == FREEZING && i == 0)) {
                dc.setColor(family == FREEZING ? CLOUD : WATER, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(px, top + size * 0.06, size * 0.035);
                dc.fillCircle(px - size * 0.05, top + size * 0.2, size * 0.035);
            } else {
                dc.setColor(WATER, Graphics.COLOR_TRANSPARENT);
                dc.setPenWidth(maximum(2, size * 0.05));
                dc.drawLine(px + size * 0.05, top, px - size * 0.04, top + size * 0.24);
                dc.setPenWidth(1);
            }
        }
    }

    function flake(dc as Graphics.Dc, x as Numeric, y as Numeric, radius as Numeric) as Void {
        dc.setColor(CLOUD, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(maximum(1, radius * 0.35));
        for (var i = 0; i < 3; i += 1) {
            var angle = i * Math.PI / 3;
            var dx = Math.cos(angle) * radius;
            var dy = Math.sin(angle) * radius;
            dc.drawLine(x - dx, y - dy, x + dx, y + dy);
        }
        dc.setPenWidth(1);
    }

    function uvIcon(dc as Graphics.Dc, x as Numeric, y as Numeric, size as Numeric, rayCount as Numeric) as Void {

        var s = size;

        // Sun body (filled triangle)
        dc.setColor(0xFFC000, Graphics.COLOR_TRANSPARENT);

        dc.fillPolygon([
            [x,          y],
            [x + s*0.72, y],
            [x,          y + s*0.72]
        ]);

        // Thin outline along the diagonal
        dc.setColor(0x555555, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(2);
        dc.drawLine(x, y + s*0.72, x + s*0.72, y);

        // Sun rays
        dc.setColor(0xFFB900, Graphics.COLOR_TRANSPARENT);

        var rayWidth = s * 0.1;
        if (rayWidth < 1) {
            rayWidth = 1;
        }
        dc.setPenWidth(rayWidth);
        
        var rayLength = s * 0.22;
        var rayGap = s * 0.04;

        // Distance between ray starting points along the diagonal
        var spacing = s * 0.13;

        // Center all rays around the middle of the diagonal
        var firstOffset = -(rayCount - 1) * spacing / 2.0;

        var i = 0;
        while (i < rayCount) {

            var offset = firstOffset + i * spacing;

            // Position along the diagonal edge
            var edgeX = x + s * 0.36 + offset;
            var edgeY = y + s * 0.36 - offset;

            // Start just outside the sun
            var x1 = edgeX + rayGap;
            var y1 = edgeY + rayGap;

            dc.drawLine(
                x1, y1,
                x1 + rayLength,
                y1 + rayLength
            );

            i += 1;
        }

    }

    function celestial(dc as Graphics.Dc, day as Boolean, x as Numeric, y as Numeric, radius as Numeric) as Void {
        if (day) {
            dc.setColor(SUN, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, radius * 0.55);
            dc.setPenWidth(maximum(2, radius * 0.14));
            for (var i = 0; i < 8; i += 1) {
                var angle = i * Math.PI / 4;
                var cos = Math.cos(angle);
                var sin = Math.sin(angle);
                dc.drawLine(x + cos * radius * 0.75, y + sin * radius * 0.75,
                    x + cos * radius * 1.05, y + sin * radius * 1.05);
            }
            dc.setPenWidth(1);
        } else {
            dc.setColor(MOON, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x, y, radius * 0.75);
            dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
            dc.fillCircle(x + radius * 0.4, y - radius * 0.3, radius * 0.62);
        }
    }

    function cloud(dc as Graphics.Dc, x as Numeric, y as Numeric, width as Numeric, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x - width * 0.22, y + width * 0.04, width * 0.17);
        dc.fillCircle(x - width * 0.01, y - width * 0.09, width * 0.24);
        dc.fillCircle(x + width * 0.22, y + width * 0.03, width * 0.18);
        dc.fillRoundedRectangle(x - width * 0.4, y, width * 0.8, width * 0.22, width * 0.11);
    }

    function drop(dc as Graphics.Dc, x as Numeric, y as Numeric, size as Numeric) as Void {
        dc.setColor(WATER, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(x, y + size * 0.15, size * 0.3);
        dc.fillPolygon([[x, y - size * 0.45], [x - size * 0.27, y + size * 0.08], [x + size * 0.27, y + size * 0.08]]);
    }

    // Three segments showing light / medium / strong wind, filled up to the level.
    function windMeter(dc as Graphics.Dc, x as Numeric, y as Numeric, width as Numeric, level as Number) as Void {
        var colors = [WIND_LIGHT, WIND_MEDIUM, WIND_STRONG];
        var gap = maximum(2, width * 0.06);
        var segment = (width - gap * 2) / 3.0;
        var height = maximum(4, width * 0.12);
        for (var i = 0; i < 3; i += 1) {
            dc.setColor(i < level ? colors[level - 1] : Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
            dc.fillRectangle(x - width / 2 + i * (segment + gap), y, segment, height);
        }
    }

    // Bar filled in quarters for rain levels 0-4.
    function rainBar(dc as Graphics.Dc, x as Numeric, y as Numeric, width as Numeric, level as Number) as Void {
        var height = maximum(5, width * 0.14);
        var left = x - width / 2;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(left, y, width, height, height / 2);
        if (level > 0) {
            dc.setColor(WATER, Graphics.COLOR_TRANSPARENT);
            dc.fillRoundedRectangle(left, y, width * level / 4.0, height, height / 2);
        }
    }

    // Points where the wind blows to; Open-Meteo gives the direction it comes from.
    function arrow(dc as Graphics.Dc, x as Numeric, y as Numeric, size as Numeric, fromDegrees) as Void {
        if (!WeatherData.isNumeric(fromDegrees)) {
            return;
        }
        var angle = Math.toRadians(fromDegrees.toFloat() + 180);
        dc.setColor(CLOUD, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(rotated(x, y, size, angle, [[0.0, -0.5], [0.32, 0.35], [0.0, 0.15], [-0.32, 0.35]]));
    }

    // Indicates the Start button's GPS action.
    /*
    function satellite(dc as Graphics.Dc, x as Numeric, y as Numeric, size as Numeric) as Void {
        var angle = -Math.PI / 4;
        dc.setColor(SATELLITE, Graphics.COLOR_TRANSPARENT);
        dc.fillPolygon(rotated(x, y, size, angle, [[-0.13, -0.13], [0.13, -0.13], [0.13, 0.13], [-0.13, 0.13]]));
        dc.fillPolygon(rotated(x, y, size, angle, [[-0.5, -0.12], [-0.2, -0.12], [-0.2, 0.12], [-0.5, 0.12]]));
        dc.fillPolygon(rotated(x, y, size, angle, [[0.2, -0.12], [0.5, -0.12], [0.5, 0.12], [0.2, 0.12]]));
        dc.setPenWidth(maximum(2, size * 0.06));
        var link = rotated(x, y, size, angle, [[-0.22, 0.0], [0.22, 0.0]]);
        dc.drawLine(link[0][0], link[0][1], link[1][0], link[1][1]);
        dc.drawArc(x, y, size * 0.62, Graphics.ARC_COUNTER_CLOCKWISE, 20, 70);
        dc.drawArc(x, y, size * 0.82, Graphics.ARC_COUNTER_CLOCKWISE, 20, 70);
        dc.setPenWidth(1);
    }
    */
    

    function rotated(x as Numeric, y as Numeric, size as Numeric, angle as Numeric, points as Array) as Array {
        var cos = Math.cos(angle);
        var sin = Math.sin(angle);
        var result = [];
        for (var i = 0; i < points.size(); i += 1) {
            var px = points[i][0] * size;
            var py = points[i][1] * size;
            result.add([x + px * cos - py * sin, y + px * sin + py * cos]);
        }
        return result;
    }

    function scaled(x as Numeric, y as Numeric, size as Numeric, points as Array) as Array {
        return rotated(x, y, size, 0, points);
    }

    function maximum(first as Numeric, second as Numeric) as Number {
        return (first > second ? first : second).toNumber();
    }
}
