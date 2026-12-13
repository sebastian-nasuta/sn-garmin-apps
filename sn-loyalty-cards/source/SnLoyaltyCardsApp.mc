import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

(:glance)
class SnLoyaltyCardsApp extends Application.AppBase {
    private var _view as SnLoyaltyCardsView?;
    private var _glanceView as SnLoyaltyCardsGlanceView?;

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state as Dictionary?) as Void {
    }

    function onStop(state as Dictionary?) as Void {
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        _view = new SnLoyaltyCardsView();
        return [_view, new SnLoyaltyCardsDelegate(_view)];
    }

    (:glance)
    function getGlanceView() as [GlanceView] or [GlanceView, GlanceViewDelegate] or Null {
        _glanceView = new SnLoyaltyCardsGlanceView();
        return [_glanceView];
    }

    (:glance)
    function getGlanceTheme() as Application.AppBase.GlanceTheme {
        return Application.AppBase.GLANCE_THEME_RED;
    }

    function onSettingsChanged() as Void {
        if (_view != null) {
            (_view as SnLoyaltyCardsView).reloadCards();
        }
        if (_glanceView != null) {
            (_glanceView as SnLoyaltyCardsGlanceView).reloadCards();
        }
        WatchUi.requestUpdate();
    }
}
