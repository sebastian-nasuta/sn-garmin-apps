import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

class SnLoyaltyCardsView extends WatchUi.View {
    private const SN_RED = 0xE62429;
    private const TEXT_MUTED = 0x9A9A9A;
    private const DOT_INACTIVE = 0x3A3A3A;

    private var _cards as Array<CardEntry> = [] as Array<CardEntry>;
    private var _currentIndex as Number = 0;

    private var _cachedIndex as Number = -1;
    private var _cached1D as Array<Number>? = null;
    private var _cachedQr as QrMatrix? = null;
    private var _cachedIsEan13 as Boolean = false;

    private var _logoBitmap as WatchUi.BitmapResource?;
    private var _strEmptyTitle as String = "";
    private var _strEmptyHint as String = "";
    private var _strInvalidCode as String = "";

    function initialize() {
        View.initialize();
        reloadCards();
    }

    function onLayout(dc as Dc) as Void {
        _logoBitmap = WatchUi.loadResource(Rez.Drawables.SnLogo) as WatchUi.BitmapResource;
        _strEmptyTitle = WatchUi.loadResource(Rez.Strings.EmptyTitle) as String;
        _strEmptyHint = WatchUi.loadResource(Rez.Strings.EmptyHint) as String;
        _strInvalidCode = WatchUi.loadResource(Rez.Strings.InvalidCode) as String;
    }

    function reloadCards() as Void {
        _cards = CardStore.loadCards();
        _currentIndex = CardStore.getLastIndex(_cards.size());
        invalidateCache();
    }

    function nextCard() as Void {
        var count = _cards.size();
        if (count <= 1) {
            return;
        }
        _currentIndex = (_currentIndex + 1) % count;
        CardStore.saveLastIndex(_currentIndex);
        invalidateCache();
        WatchUi.requestUpdate();
    }

    function prevCard() as Void {
        var count = _cards.size();
        if (count <= 1) {
            return;
        }
        _currentIndex = (_currentIndex - 1 + count) % count;
        CardStore.saveLastIndex(_currentIndex);
        invalidateCache();
        WatchUi.requestUpdate();
    }

    private function invalidateCache() as Void {
        _cachedIndex = -1;
        _cached1D = null;
        _cachedQr = null;
        _cachedIsEan13 = false;
    }

    private function ensureEncoded() as Void {
        if (_cards.size() == 0) {
            return;
        }
        if (_cachedIndex == _currentIndex) {
            return;
        }

        _cachedIndex = _currentIndex;
        _cached1D = null;
        _cachedQr = null;
        _cachedIsEan13 = false;

        var card = _cards[_currentIndex];
        var t = card.resolvedType;

        if (t == CardStore.TYPE_EAN13) {
            _cached1D = BarcodeEncoder.encodeEan13(card.code);
            _cachedIsEan13 = (_cached1D != null);
        } else if (t == CardStore.TYPE_CODE128) {
            _cached1D = BarcodeEncoder.encodeCode128(card.code);
        } else if (t == CardStore.TYPE_QR) {
            _cachedQr = QrEncoder.encode(card.code);
        }
    }

    function onUpdate(dc as Dc) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        if (_cards.size() == 0) {
            drawEmptyState(dc, w, h);
            return;
        }

        ensureEncoded();
        var card = _cards[_currentIndex];

        // 1. Top pagination dots (when > 1 card)
        if (_cards.size() > 1) {
            drawPaginationDots(dc, w, (h * 9) / 100);
        }

        // 2. Card label + SN red accent line
        var labelY = (_cards.size() > 1) ? ((h * 17) / 100) : ((h * 14) / 100);
        var labelFont = (card.label.length() > 14) ? Graphics.FONT_XTINY : Graphics.FONT_SMALL;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, labelY, labelFont, card.label, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        var accentW = (w * 14) / 100;
        var accentY = labelY + (dc.getFontHeight(labelFont) / 2) + 4;
        dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle((w - accentW) / 2, accentY, accentW, 3, 1);

        // 3. Barcode or QR white card
        if (_cachedQr != null) {
            drawQrCard(dc, w, h, _cachedQr as QrMatrix);
        } else if (_cached1D != null) {
            draw1DCard(dc, w, h, _cached1D as Array<Number>, _cachedIsEan13);
        } else {
            dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h / 2, Graphics.FONT_TINY, _strInvalidCode, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }

        // 4. Bottom code text + counter
        var footerY = (h * 82) / 100;
        var displayCode = formatDisplayCode(card.code);
        dc.setColor(TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, footerY, Graphics.FONT_XTINY, displayCode, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        if (_cards.size() > 1) {
            var counter = (_currentIndex + 1).toString() + " / " + _cards.size().toString();
            dc.setColor(DOT_INACTIVE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, (h * 90) / 100, Graphics.FONT_XTINY, counter, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        }
    }

    private function drawPaginationDots(dc as Dc, w as Number, y as Number) as Void {
        var count = _cards.size();
        var dotR = 3;
        var activeW = 14;
        var spacing = 10;

        var totalW = (count - 1) * (dotR * 2) + activeW + (count - 1) * spacing;
        var x = (w - totalW) / 2;

        for (var i = 0; i < count; i++) {
            if (i == _currentIndex) {
                dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
                dc.fillRoundedRectangle(x, y - dotR, activeW, dotR * 2, dotR);
                x += activeW + spacing;
            } else {
                dc.setColor(DOT_INACTIVE, Graphics.COLOR_TRANSPARENT);
                dc.fillCircle(x + dotR, y, dotR);
                x += (dotR * 2) + spacing;
            }
        }
    }

    private function draw1DCard(dc as Dc, w as Number, h as Number, modules as Array<Number>, isEan13 as Boolean) as Void {
        var cardW = (w * 84) / 100;
        var cardH = (h * 40) / 100;
        var cardX = (w - cardW) / 2;
        var cardY = (h - cardH) / 2;
        var radius = (w * 4) / 100;

        // Crisp white card with quiet zone
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cardX, cardY, cardW, cardH, radius);

        var modCount = modules.size();
        var minQuiet = (cardW * 7) / 100;
        if (minQuiet < 10) {
            minQuiet = 10;
        }
        var availW = cardW - (minQuiet * 2);
        var barW = availW / modCount;
        if (barW < 1) {
            barW = 1;
        }

        var totalBarcodeW = modCount * barW;
        var startX = (w - totalBarcodeW) / 2;
        var padY = (cardH * 12) / 100;
        var barTop = cardY + padY;
        var fullBarH = cardH - (padY * 2);
        var normalBarH = isEan13 ? ((fullBarH * 90) / 100) : fullBarH;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        var i = 0;
        while (i < modCount) {
            if (modules[i] == 1) {
                var runStart = i;
                var isGuard = isEan13 && isEanGuard(i);
                while (i < modCount && modules[i] == 1 && (!isEan13 || isEanGuard(i) == isGuard)) {
                    i++;
                }
                var runLen = i - runStart;
                var drawH = isGuard ? fullBarH : normalBarH;
                dc.fillRectangle(startX + runStart * barW, barTop, runLen * barW, drawH);
            } else {
                i++;
            }
        }
    }

    private function isEanGuard(idx as Number) as Boolean {
        return (idx <= 2) || (idx >= 45 && idx <= 49) || (idx >= 92);
    }

    private function drawQrCard(dc as Dc, w as Number, h as Number, qr as QrMatrix) as Void {
        var minDim = (w < h) ? w : h;
        var cardSide = (minDim * 54) / 100;
        var cardX = (w - cardSide) / 2;
        var cardY = (h - cardSide) / 2 + (h * 2) / 100;
        var radius = (minDim * 3) / 100;

        // Pure white square card
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(cardX, cardY, cardSide, cardSide, radius);

        // At least 2-module quiet zone on each side
        var cellSize = cardSide / (qr.size + 4);
        if (cellSize < 2) {
            cellSize = cardSide / (qr.size + 2);
        }
        if (cellSize < 1) {
            cellSize = 1;
        }

        var qrPx = qr.size * cellSize;
        var originX = cardX + (cardSide - qrPx) / 2;
        var originY = cardY + (cardSide - qrPx) / 2;

        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        for (var y = 0; y < qr.size; y++) {
            var x = 0;
            while (x < qr.size) {
                if (qr.get(x, y) == 1) {
                    var runStart = x;
                    while (x < qr.size && qr.get(x, y) == 1) {
                        x++;
                    }
                    dc.fillRectangle(originX + runStart * cellSize, originY + y * cellSize, (x - runStart) * cellSize, cellSize);
                } else {
                    x++;
                }
            }
        }
    }

    private function drawEmptyState(dc as Dc, w as Number, h as Number) as Void {
        if (_logoBitmap != null) {
            var bmp = _logoBitmap as WatchUi.BitmapResource;
            dc.drawBitmap((w - bmp.getWidth()) / 2, (h * 18) / 100, bmp);
        }

        var accentW = (w * 18) / 100;
        dc.setColor(SN_RED, Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle((w - accentW) / 2, (h * 41) / 100, accentW, 3, 1);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, (h * 51) / 100, Graphics.FONT_SMALL, _strEmptyTitle, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(TEXT_MUTED, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, (h * 68) / 100, Graphics.FONT_XTINY, _strEmptyHint, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    private function formatDisplayCode(code as String) as String {
        if (code.length() <= 20) {
            return code;
        }
        return (code.substring(0, 17) as String) + "...";
    }
}
