import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

(:glance)
class SnLoyaltyCardsGlanceView extends WatchUi.GlanceView {
    private const TEXT_MUTED = 0xB8B8B8;

    private var _cards as Array<CardEntry> = [] as Array<CardEntry>;
    private var _strAppName as String = "SN Loyalty Cards";
    private var _strGlanceEmpty as String = "Add cards in settings";
    private var _strGlanceOne as String = "1 card";
    private var _strGlanceSuffix as String = "cards";
    private var _strGlanceMany as String = "cards";

    function initialize() {
        GlanceView.initialize();
        reloadCards();
    }

    function onLayout(dc as Dc) as Void {
        try {
            _strAppName = WatchUi.loadResource(Rez.Strings.AppName) as String;
            _strGlanceEmpty = WatchUi.loadResource(Rez.Strings.GlanceEmpty) as String;
            _strGlanceOne = WatchUi.loadResource(Rez.Strings.GlanceOneCard) as String;
            _strGlanceSuffix = WatchUi.loadResource(Rez.Strings.GlanceCardsSuffix) as String;
            _strGlanceMany = WatchUi.loadResource(Rez.Strings.GlanceCardsMany) as String;
        } catch (ex) {
        }
    }

    function reloadCards() as Void {
        _cards = CardStore.loadCards();
    }

    function onUpdate(dc as Dc) as Void {
        var h = dc.getHeight();

        var titleFont = Graphics.FONT_TINY;
        var subFont = Graphics.FONT_XTINY;
        var titleH = dc.getFontHeight(titleFont);
        var subH = dc.getFontHeight(subFont);
        var gap = 2;
        var totalTextH = titleH + gap + subH;
        var startY = (h - totalTextH) / 2;
        if (startY < 0) {
            startY = 0;
        }

        var textX = 4;
        var titleY = startY + (titleH / 2);
        var subY = startY + titleH + gap + (subH / 2);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, titleY, titleFont, _strAppName, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var subtitle = _strGlanceEmpty;
        var count = _cards.size();
        if (count == 1) {
            subtitle = _strGlanceOne;
        } else if (count >= 2 && count <= 4) {
            subtitle = count.toString() + " " + _strGlanceSuffix;
        } else if (count >= 5) {
            subtitle = count.toString() + " " + _strGlanceMany;
        }

        dc.setColor(TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, subY, subFont, subtitle, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
