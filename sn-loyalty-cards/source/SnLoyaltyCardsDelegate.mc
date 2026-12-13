import Toybox.Lang;
import Toybox.WatchUi;

class SnLoyaltyCardsDelegate extends WatchUi.BehaviorDelegate {
    private var _view as SnLoyaltyCardsView;

    function initialize(view as SnLoyaltyCardsView) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onPreviousPage() as Boolean {
        _view.prevCard();
        return true;
    }

    function onNextPage() as Boolean {
        _view.nextCard();
        return true;
    }

    function onSelect() as Boolean {
        _view.nextCard();
        return true;
    }

    function onBack() as Boolean {
        return false;
    }
}
