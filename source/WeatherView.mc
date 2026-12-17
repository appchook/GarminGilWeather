import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

const PAGE_NOW = 0;
const PAGE_HOURLY = 1;
const PAGE_COUNT = 3;

// Pages: Now, Hourly (scrolls horizontally through the hours) and Daily.
class WeatherView extends WatchUi.View {
    const HOURS_PER_PAGE = 4;
    const DAYS = 4;

    var page as Number = PAGE_NOW;
    private var _hourPage as Number = 0;
    private var _controller as WeatherController;
    private var _width as Number = 454;
    private var _height as Number = 454;
    private var _satellite as Graphics.BitmapType?;

    function initialize(controller as WeatherController) {
        View.initialize();
        _controller = controller;
        _satellite = WatchUi.loadResource(Rez.Drawables.Satellite) as Graphics.BitmapType;
    }

    function forecast() {
        var snapshot = _controller.snapshot;
        return snapshot == null ? null : snapshot["forecast"];
    }

    function hourPageCount() as Number {
        var count = WeatherData.upcomingHours(forecast(), Time.now().value()).size();
        return count == 0 ? 1 : (count + HOURS_PER_PAGE - 1) / HOURS_PER_PAGE;
    }

    function next() as Boolean {
        if (page < PAGE_COUNT - 1) {
            page += 1;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function previous() as Boolean {
        if (page > PAGE_NOW) {
            page -= 1;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function showNow() as Void {
        page = PAGE_NOW;
        WatchUi.requestUpdate();
    }

    // Moves the hourly view by whole pages of four hours; returns false at either end.
    function scrollHours(direction as Number) as Boolean {
        var target = _hourPage + direction;
        if (target >= 0 && target < hourPageCount()) {
            _hourPage = target;
            WatchUi.requestUpdate();
            return true;
        }
        return false;
    }

    // Button users advance with Start and wrap back to the first hours.
    function advanceHours() as Void {
        _hourPage = (_hourPage + 1) % hourPageCount();
        WatchUi.requestUpdate();
    }

    function dragThreshold() as Float {
        return _width * 0.12;
    }

    function satelliteCenter() as Array<Float> {
        return [_width * 0.82, _height * 0.22];
    }

    function isSatelliteTap(coordinates as Array) as Boolean {
        var center = satelliteCenter();
        var dx = coordinates[0] - center[0];
        var dy = coordinates[1] - center[1];
        var radius = _width * 0.12;
        return dx * dx + dy * dy <= radius * radius;
    }

    function drawSatellite(dc as Graphics.Dc, x as Numeric, y as Numeric, size as Numeric) as Void {
        dc.drawScaledBitmap(x, y, size, size, _satellite);
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        _width = dc.getWidth();
        _height = dc.getHeight();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();

        var now = Time.now().value();
        var hourPages = hourPageCount();
        if (_hourPage >= hourPages) {
            _hourPage = hourPages - 1;
        }
        if (page == PAGE_NOW) {
            drawNow(dc, now);
        } else if (page == PAGE_HOURLY) {
            drawHourly(dc, now, _hourPage);
        } else {
            drawDaily(dc, now);
        }
        drawPageIndicator(dc, PAGE_COUNT);
    }

    private function text(dc as Graphics.Dc, x as Numeric, y as Numeric, font as Graphics.FontType,
        value as String, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, value, Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Lines are stacked by real font heights: location downwards from the top, everything
    // else upwards from the status line, and the main temperature centred in the gap.
    private function drawNow(dc as Graphics.Dc, now as Number) as Void {
        var w = _width;
        var h = _height;
        var tiny = dc.getFontHeight(Graphics.FONT_XTINY);
        var small = dc.getFontHeight(Graphics.FONT_SMALL);
        var satellite = satelliteCenter();
        //Icons.satellite(dc, satellite[0], satellite[1], w * 0.08);
        drawSatellite(dc, satellite[0], satellite[1], w * 0.12);

        var locationY = h * 0.065;
        var acquiring = _controller.acquiring();
        text(dc, w / 2, locationY, Graphics.FONT_XTINY, locationText(dc),
            acquiring ? Graphics.COLOR_LT_GRAY : Graphics.COLOR_WHITE);

        var forecast = forecast();
        if (forecast == null || !(forecast["current"] instanceof Lang.Dictionary)) {
            text(dc, w / 2, h * 0.42, Graphics.FONT_SMALL, "No weather yet", Graphics.COLOR_WHITE);
            drawStatus(dc, now);
            return;
        }
        var current = forecast["current"];
        var hour = WeatherData.currentHour(forecast, now);
        var today = WeatherData.todayEntry(forecast, now);

        var uvY = statusY(dc) - (small * 0.5);
        var lowY = uvY - small;
        var lineY = lowY - 2;
        var highY = lineY - small;
        var feelsY = highY - (small * 1.4);
        var mainY = (locationY + tiny + feelsY) / 2;

        Icons.weather(dc, current["condition"], current["isDay"], w * 0.26, mainY, w * 0.2);
        drawTemperature(dc, w * 0.4, mainY, Format.temperature(current["temperature"]));
        text(dc, w / 2, feelsY, Graphics.FONT_SMALL,
            "Feels Like " + Format.temperature(current["apparent"]) + "°", Graphics.COLOR_WHITE);

        var curx = w * 0.22; // was: w * 0.22

        // Precipitation chance and rain amount for the current hour on the left; wind speed with
        // a strength meter on the right.
        var sideY = lineY - small * 0.55;        
        Icons.drop(dc, curx, sideY - small * 0.35, w * 0.065);
        /*
        text(dc, curx, sideY, Graphics.FONT_SMALL,
            Format.percent(hour == null ? null : hour["probability"]), Icons.WATER);
        text(dc, curx, sideY + small * 0.80, Graphics.FONT_SMALL,
            Format.rain(hour == null ? null : hour["rain"]), Graphics.COLOR_WHITE);
        */
        drawRain(dc, curx, sideY - small * 0.05, hour["probability"], hour["rain"], false);
        
        curx += w * 0.22; // was: w / 2        

        text(dc, curx, highY, Graphics.FONT_SMALL,
            Format.temperature(today == null ? null : today["high"]), Graphics.COLOR_WHITE);
        dc.setPenWidth(2);
        dc.drawLine(curx - (w*0.09), lineY, curx + w * 0.09, lineY);
        dc.setPenWidth(1);
        text(dc, curx, lineY + 2, Graphics.FONT_SMALL,
            Format.temperature(today == null ? null : today["low"]), Graphics.COLOR_WHITE);

        curx += w * 0.22; // was: w * 0.78
        
        Icons.arrow(dc, curx, sideY - small * 0.2, w * 0.065, current["windDirection"]);
        text(dc, curx, sideY, Graphics.FONT_SMALL, Format.windSpeed(current["windSpeed"]),
            Graphics.COLOR_WHITE);
        Icons.windMeter(dc, curx, sideY + small * 1.15, w * 0.12,
            WeatherData.windLevel(current["windSpeed"]));

        curx += w * 0.15;

        // UV with a sun symbol, at the same size as the other metrics.
        uvY = sideY - small * 0.55;
        var uvValue = hour == null ? 0 : hour["uv"];
        var uvText = Format.uv(hour == null ? null : hour["uv"]);
        var rayCount = uvValue * 5 / 10;
        if (rayCount < 1) {
            rayCount = 1;
        }
        if (rayCount > 5) {
            rayCount = 5;
        }
        Icons.uvIcon(dc, curx, uvY, small * 0.78, rayCount);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(curx + small * (0.78/2), uvY + small * 0.78, Graphics.FONT_SMALL, uvText, Graphics.TEXT_JUSTIFY_CENTER);
        drawStatus(dc, now);
    }

    // Bottom text line, low on the round screen.
    private function statusY(dc as Graphics.Dc) as Number {
        return (_height * 0.955 - dc.getFontHeight(Graphics.FONT_XTINY)).toNumber();
    }

    private function drawTemperature(dc as Graphics.Dc, x as Numeric, y as Numeric, value as String) as Void {
        var font = Graphics.FONT_NUMBER_MEDIUM;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(x, y, font, value, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
        var width = dc.getTextWidthInPixels(value, font);
        var height = dc.getFontHeight(font);
        var radius = height * 0.08;
        dc.setPenWidth(maximum(2, radius * 0.4));
        dc.drawCircle(x + width + radius * 2, y - height * 0.28, radius);
        dc.setPenWidth(1);
    }

    private function locationText(dc as Graphics.Dc) as String {
        if (_controller.acquiring()) {
            return "(acquiring)";
        }
        var snapshot = _controller.snapshot;
        if (snapshot == null) {
            return "Location unavailable";
        }
        var city = snapshot["city"];
        var area = snapshot["country"] != null ? snapshot["country"] : snapshot["region"];
        if (city == null && area == null) {
            return "Location unavailable";
        }
        var limit = _width * 0.56;
        var full = join(city, area);
        if (dc.getTextWidthInPixels(full, Graphics.FONT_XTINY) <= limit) {
            return full;
        }
        var short = join(city, snapshot["countryCode"]);
        if (dc.getTextWidthInPixels(short, Graphics.FONT_XTINY) <= limit || city == null) {
            return short;
        }
        return city;
    }

    private function join(first, second) as String {
        if (first == null) {
            return second == null ? "" : second;
        }
        return second == null ? first : first + ", " + second;
    }

    private function drawStatus(dc as Graphics.Dc, now as Number) as Void {
        var status = null;
        var color = Graphics.COLOR_LT_GRAY;
        var snapshot = _controller.snapshot;
        var updated = snapshot == null ? null : snapshot["updated"];
        var failure = _controller.failure;
        if (_controller.refreshing) {
            status = "Updating...";
        } else if (_controller.message != null) {
            status = _controller.message;
            color = Graphics.COLOR_ORANGE;
        } else if (failure != null && failure["time"] instanceof Lang.Number
            && (!(updated instanceof Lang.Number) || failure["time"] > updated)) {
            status = "Update failed";
            color = Graphics.COLOR_ORANGE;
        }
        if (updated instanceof Lang.Number) {
            if (now - updated > 3600) {
                color = Graphics.COLOR_ORANGE;
            }
            var age = Format.age(now - updated);
            var combined = status == null ? age : status + ", " + age;
            status = dc.getTextWidthInPixels(combined, Graphics.FONT_XTINY) <= _width * 0.5 ? combined
                : (status == null ? age : status);
        }
        if (status != null) {
            text(dc, _width / 2, statusY(dc), Graphics.FONT_XTINY, status, color);
        }
    }

    private function drawHourly(dc as Graphics.Dc, now as Number, index as Number) as Void {
        var w = _width;
        var h = _height;
        text(dc, w / 2, h * 0.035, Graphics.FONT_SMALL, "Hourly", Graphics.COLOR_WHITE);
        var hours = WeatherData.upcomingHours(forecast(), now);
        if (hours.size() == 0) {
            text(dc, w / 2, h * 0.45, Graphics.FONT_SMALL, "No hourly data", Graphics.COLOR_WHITE);
            return;
        }
        var count = 0;
        var bottom = 0;
        for (var i = 0; i < HOURS_PER_PAGE; i += 1) {
            var entryIndex = index * HOURS_PER_PAGE + i;
            if (entryIndex >= hours.size()) {
                break;
            }
            var entry = hours[entryIndex];
            var x = columnX(i);
            var y = drawColumnTop(dc, x, Format.hour(entry["time"]), entry["condition"], entry["isDay"]);
            text(dc, x, y, Graphics.FONT_MEDIUM, Format.temperature(entry["temperature"]) + "°",
                Graphics.COLOR_WHITE);
            y += dc.getFontHeight(Graphics.FONT_MEDIUM);

            // Wind: arrow and speed, with the strength meter underneath.
            var tiny = dc.getFontHeight(Graphics.FONT_XTINY);
            var speed = Format.windSpeed(entry["windSpeed"]);
            var arrowSize = tiny * 0.55;
            var groupWidth = arrowSize + 3 + dc.getTextWidthInPixels(speed, Graphics.FONT_XTINY);
            Icons.arrow(dc, x - groupWidth / 2 + arrowSize / 2, y + tiny * 0.52, arrowSize, entry["windDirection"]);
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(x - groupWidth / 2 + arrowSize + 3, y, Graphics.FONT_XTINY, speed, Graphics.TEXT_JUSTIFY_LEFT);
            y += tiny;
            Icons.windMeter(dc, x, y, w * 0.11, WeatherData.windLevel(entry["windSpeed"]));
            y += w * 0.025;

            bottom = drawRain(dc, x, y, entry["probability"], entry["rain"], false);
            count += 1;
        }
        drawDividers(dc, count, bottom);
        drawProgress(dc, index, hourPageCount());
    }

    private function drawDaily(dc as Graphics.Dc, now as Number) as Void {
        var w = _width;
        var h = _height;
        text(dc, w / 2, h * 0.035, Graphics.FONT_SMALL, "Daily", Graphics.COLOR_WHITE);
        var days = WeatherData.upcomingDays(forecast(), now, DAYS);
        if (days.size() == 0) {
            text(dc, w / 2, h * 0.45, Graphics.FONT_SMALL, "No daily data", Graphics.COLOR_WHITE);
            return;
        }
        var column = w * 0.2;
        var bottom = 0;
        for (var i = 0; i < days.size(); i += 1) {
            var entry = days[i];
            var x = columnX(i);
            var y = drawColumnTop(dc, x, Format.weekday(entry["time"]), entry["condition"], 1);
            var medium = dc.getFontHeight(Graphics.FONT_MEDIUM);
            text(dc, x, y, Graphics.FONT_MEDIUM, Format.temperature(entry["high"]) + "°", Graphics.COLOR_WHITE);
            y += medium;
            dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
            dc.setPenWidth(2);
            dc.drawLine(x - column * 0.35, y, x + column * 0.35, y);
            dc.setPenWidth(1);
            text(dc, x, y + 1, Graphics.FONT_MEDIUM, Format.temperature(entry["low"]) + "°", Graphics.COLOR_WHITE);
            y += medium;
            bottom = drawRain(dc, x, y, entry["probability"], entry["rain"], true);
        }
        drawDividers(dc, days.size(), bottom);
    }

    private function columnX(index as Number) as Float {
        return _width * (0.2 + 0.2 * index);
    }

    // Draws the column label and weather icon; returns the y where the values start.
    private function drawColumnTop(dc as Graphics.Dc, x as Numeric, label as String, condition, isDay) as Float {
        var y = _height * 0.135;
        text(dc, x, y, Graphics.FONT_SMALL, label, Graphics.COLOR_WHITE);
        y += dc.getFontHeight(Graphics.FONT_SMALL) + _height * 0.015;
        var size = _width * 0.14;
        Icons.weather(dc, condition, isDay, x, y + size * 0.4, size);
        return y + size * 0.72;
    }

    // Precipitation chance and rain amount at the same size, then the rain-level bar.
    // Returns the bottom of the bar.
    private function drawRain(dc as Graphics.Dc, x as Numeric, y as Numeric, chance, rain, daily as Boolean) as Float {
        var tinyHeight = dc.getFontHeight(Graphics.FONT_TINY);
        text(dc, x, y, Graphics.FONT_TINY, Format.percent(chance), Icons.WATER);
        y += tinyHeight * 0.9;
        text(dc, x, y, Graphics.FONT_TINY, Format.rainAmount(rain), Graphics.COLOR_WHITE);
        y += tinyHeight;
        Icons.rainBar(dc, x, y, _width * 0.13, WeatherData.rainLevel(rain, daily));
        return y + _width * 0.02;
    }

    private function drawDividers(dc as Graphics.Dc, count as Number, bottom as Numeric) as Void {
        dc.setColor(Graphics.COLOR_LT_GRAY, Graphics.COLOR_TRANSPARENT);
        for (var i = 1; i < count; i += 1) {
            var x = _width * (0.1 + 0.2 * i);
            dc.drawLine(x, _height * 0.135, x, bottom);
        }
    }

    private function drawProgress(dc as Graphics.Dc, index as Number, count as Number) as Void {
        var left = _width * 0.3;
        var width = _width * 0.4;
        var y = _height * 0.9;
        dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(left, y, width, 3);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRectangle(left + width * index / count, y - 1, width / count, 5);
    }

    private function drawPageIndicator(dc as Graphics.Dc, count as Number) as Void {
        var radius = _width * 0.465;
        var centerX = _width / 2;
        var centerY = _height / 2;
        for (var i = 0; i < count; i += 1) {
            var angle = (i - (count - 1) / 2.0) * 0.075;
            var x = centerX - radius * Math.cos(angle);
            var y = centerY + radius * Math.sin(angle);
            if (i == page) {
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 5);
            } else {
                dc.setColor(Graphics.COLOR_DK_GRAY, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x, y, 3);
            }
        }
    }

    private function maximum(first as Numeric, second as Numeric) as Number {
        return (first > second ? first : second).toNumber();
    }
}

class WeatherDelegate extends WatchUi.BehaviorDelegate {
    const DRAG_DEBOUNCE_MS = 600;

    private var _view as WeatherView;
    private var _controller as WeatherController;
    private var _dragStart as Array? = null;
    private var _lastDragScroll as Number = -DRAG_DEBOUNCE_MS;
    private var _lastBackScroll as Number = -DRAG_DEBOUNCE_MS;

    function initialize(view as WeatherView, controller as WeatherController) {
        BehaviorDelegate.initialize();
        _view = view;
        _controller = controller;
    }

    function onNextPage() as Boolean {
        return _view.next();
    }

    function onPreviousPage() as Boolean {
        return _view.previous();
    }

    // Fenix delivers an edge swipe to the right as Back, so on Hourly Back steps to earlier
    // hours first. A Back arriving right after a drag scroll is the same gesture, and vice versa.
    function onBack() as Boolean {
        if (_view.page == PAGE_HOURLY && System.getTimer() - _lastDragScroll < DRAG_DEBOUNCE_MS) {
            return true;
        }
        if (_view.page == PAGE_HOURLY && _view.scrollHours(-1)) {
            _lastBackScroll = System.getTimer();
            return true;
        }
        if (_view.page != PAGE_NOW) {
            _view.showNow();
            return true;
        }
        return false;
    }

    // Returning false lets onKey/onTap distinguish the Start button from screen taps.
    function onSelect() as Boolean {
        return false;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        if (keyEvent.getKey() != WatchUi.KEY_ENTER) {
            return false;
        }
        if (_view.page == PAGE_NOW) {
            _controller.acquire();
            return true;
        }
        if (_view.page == PAGE_HOURLY) {
            _view.advanceHours();
            return true;
        }
        return false;
    }

    // Horizontal scrolling is detected from raw drags, because the device does not report every
    // rightward swipe as a swipe event. Swipe events then only handle vertical paging.
    function onDrag(dragEvent as WatchUi.DragEvent) as Boolean {
        if (_view.page != PAGE_HOURLY) {
            _dragStart = null;
            return false;
        }
        var type = dragEvent.getType();
        var point = dragEvent.getCoordinates();
        if (type == WatchUi.DRAG_TYPE_START) {
            _dragStart = point;
        } else if (type == WatchUi.DRAG_TYPE_STOP && _dragStart != null) {
            var dx = point[0] - _dragStart[0];
            var dy = point[1] - _dragStart[1];
            _dragStart = null;
            var absX = dx < 0 ? -dx : dx;
            var absY = dy < 0 ? -dy : dy;
            if (absX > _view.dragThreshold() && absX > absY
                && System.getTimer() - _lastBackScroll >= DRAG_DEBOUNCE_MS) {
                _view.scrollHours(dx < 0 ? 1 : -1);
                _lastDragScroll = System.getTimer();
            }
        }
        return false;
    }

    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        var direction = swipeEvent.getDirection();
        return _view.page == PAGE_HOURLY
            && (direction == WatchUi.SWIPE_LEFT || direction == WatchUi.SWIPE_RIGHT);
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        if (_view.page == PAGE_NOW && _view.isSatelliteTap(clickEvent.getCoordinates())) {
            _controller.acquire();
            return true;
        }
        return false;
    }
}
