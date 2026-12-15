import Toybox.Application;
import Toybox.Background;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.WatchUi;

(:background)
class GilWeatherApp extends Application.AppBase {
    const REFRESH_SECONDS = 15 * 60;

    private var _controller = null;

    function initialize() {
        AppBase.initialize();
    }

    function onStop(state as Dictionary?) as Void {
        if (_controller != null) {
            _controller.stop();
        }
    }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        if (Background.getTemporalEventRegisteredTime() == null) {
            Background.registerForTemporalEvent(new Time.Duration(REFRESH_SECONDS));
        }
        var controller = new WeatherController();
        _controller = controller;
        var view = new WeatherView(controller);
        controller.start();
        return [view, new WeatherDelegate(view, controller)];
    }

    (:glance)
    function getGlanceView() as [WatchUi.GlanceView] or [WatchUi.GlanceView, WatchUi.GlanceViewDelegate] or Null {
        return [new WeatherGlance()];
    }

    function getServiceDelegate() as [System.ServiceDelegate] {
        return [new WeatherService()];
    }

    function onBackgroundData(data as Application.PersistableType) as Void {
        if (_controller != null) {
            _controller.reload();
        }
    }

    function onStorageChanged() as Void {
        if (_controller != null) {
            _controller.reload();
        }
    }
}
