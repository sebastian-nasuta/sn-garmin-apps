import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

(:glance)
class SnLoyaltyCardsGlanceView extends WatchUi.GlanceView {
    private const SN_RED = 0xE62429;
    private const TEXT_MUTED = 0xB0B0B0;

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

        // Do NOT clear with opaque COLOR_BLACK — let the watch OS draw its native
        // rounded Glance card & focus highlight cleanly underneath.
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

        // SN red vertical accent bar aligned with the text block
        var barH = totalTextH - 4;
        if (barH < 12) {
            barH = 12;
        }
        var barY = (h - barH) / 2;
        dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(0, barY, 4, barH, 2);

        var textX = 12;
        var titleY = startY + (titleH / 2);
        var subY = startY + titleH + gap + (subH / 2);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, titleY, titleFont, _strAppName, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);

        var subtitle = _strGlanceEmpty;
        var count = _cards.size();
        if (count == 1) {
            subtitle = _cards[0].label + " · " + _strGlanceOne;
        } else if (count > 1) {
            subtitle = _cards[0].label + " · " + count.toString() + " " + _strGlanceSuffix;
        }

        dc.setColor(TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(textX, subY, subFont, subtitle, Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
