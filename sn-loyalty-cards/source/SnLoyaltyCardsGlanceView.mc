import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

(:glance)
class SnLoyaltyCardsGlanceView extends WatchUi.GlanceView {
    private const SN_RED = 0xE62429;
    private const TEXT_MUTED = 0xAAAAAA;

    private var _cards as Array<CardEntry> = [] as Array<CardEntry>;
    private var _strAppName as String = "SN Loyalty Cards";
    private var _strGlanceEmpty as String = "";
    private var _strGlanceOne as String = "";
    private var _strGlanceSuffix as String = "";

    function initialize() {
        GlanceView.initialize();
        reloadCards();
    }

    function onLayout(dc as Dc) as Void {
        _strAppName = WatchUi.loadResource(Rez.Strings.AppName) as String;
        _strGlanceEmpty = WatchUi.loadResource(Rez.Strings.GlanceEmpty) as String;
        _strGlanceOne = WatchUi.loadResource(Rez.Strings.GlanceOneCard) as String;
        _strGlanceSuffix = WatchUi.loadResource(Rez.Strings.GlanceCardsSuffix) as String;
    }

    function reloadCards() as Void {
        _cards = CardStore.loadCards();
    }

    function onUpdate(dc as Dc) as Void {
        var h = dc.getHeight();
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        // SN red vertical accent bar on the left
        var barH = (h * 64) / 100;
        var barY = (h - barH) / 2;
        dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(2, barY, 4, barH, 2);

        var textX = 14;
        var titleY = (h * 30) / 100;
        var subY = (h * 70) / 100;

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, titleY, Graphics.FONT_GLANCE, _strAppName, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var subtitle = _strGlanceEmpty;
        var count = _cards.size();
        if (count == 1) {
            subtitle = _cards[0].label + " · " + _strGlanceOne;
        } else if (count > 1) {
            subtitle = _cards[0].label + " · " + count.toString() + " " + _strGlanceSuffix;
        }

        dc.setColor(TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, subY, Graphics.FONT_XTINY, subtitle, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
