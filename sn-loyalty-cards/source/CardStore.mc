import Toybox.Application;
import Toybox.Application.Properties;
import Toybox.Application.Storage;
import Toybox.Lang;

(:glance)
class CardEntry {
    var label as String;
    var code as String;
    var configuredType as Number;
    var resolvedType as Number;

    function initialize(label as String, code as String, configuredType as Number, resolvedType as Number) {
        self.label = label;
        self.code = code;
        self.configuredType = configuredType;
        self.resolvedType = resolvedType;
    }
}

(:glance)
module CardStore {
    const TYPE_AUTO = 0;
    const TYPE_EAN13 = 1;
    const TYPE_CODE128 = 2;
    const TYPE_QR = 3;

    const MAX_SLOTS = 5;
    const STORAGE_KEY_LAST_INDEX = "lastCardIndex";

    function loadCards() as Array<CardEntry> {
        var cards = [] as Array<CardEntry>;
        var labelKeys = ["card1Label", "card2Label", "card3Label", "card4Label", "card5Label"];
        var codeKeys = ["card1Code", "card2Code", "card3Code", "card4Code", "card5Code"];
        var typeKeys = ["card1Type", "card2Type", "card3Type", "card4Type", "card5Type"];

        for (var i = 0; i < MAX_SLOTS; i++) {
            var rawCode = getStringProperty(codeKeys[i]);
            var code = trimString(rawCode);
            if (code.length() == 0) {
                continue;
            }

            var rawLabel = getStringProperty(labelKeys[i]);
            var label = trimString(rawLabel);
            if (label.length() == 0) {
                label = "Card " + (i + 1).toString();
            }

            var configuredType = getNumberProperty(typeKeys[i], TYPE_AUTO);
            var resolvedType = configuredType;
            if (resolvedType == TYPE_AUTO) {
                resolvedType = detectType(code);
            }

            cards.add(new CardEntry(label, code, configuredType, resolvedType));
        }

        return cards;
    }

    function detectType(code as String) as Number {
        if (isValidEan13(code)) {
            return TYPE_EAN13;
        }
        if (code.length() <= 24 && isCode128Ascii(code)) {
            return TYPE_CODE128;
        }
        return TYPE_QR;
    }

    function isValidEan13(code as String) as Boolean {
        if (code.length() != 13) {
            return false;
        }
        var chars = code.toCharArray();
        var sum = 0;
        for (var i = 0; i < 12; i++) {
            var d = chars[i].toNumber() - 48;
            if (d < 0 || d > 9) {
                return false;
            }
            if ((i % 2) == 0) {
                sum += d;
            } else {
                sum += d * 3;
            }
        }
        var last = chars[12].toNumber() - 48;
        if (last < 0 || last > 9) {
            return false;
        }
        var expected = (10 - (sum % 10)) % 10;
        return last == expected;
    }

    function isCode128Ascii(code as String) as Boolean {
        if (code.length() == 0) {
            return false;
        }
        var chars = code.toCharArray();
        for (var i = 0; i < chars.size(); i++) {
            var v = chars[i].toNumber();
            if (v < 32 || v > 126) {
                return false;
            }
        }
        return true;
    }

    function getLastIndex(cardCount as Number) as Number {
        if (cardCount <= 0) {
            return 0;
        }
        try {
            var saved = Storage.getValue(STORAGE_KEY_LAST_INDEX);
            if (saved instanceof Number) {
                var idx = saved as Number;
                if (idx >= 0 && idx < cardCount) {
                    return idx;
                }
            }
        } catch (ex) {
        }
        return 0;
    }

    function saveLastIndex(index as Number) as Void {
        try {
            Storage.setValue(STORAGE_KEY_LAST_INDEX, index);
        } catch (ex) {
        }
    }

    function getStringProperty(key as String) as String {
        try {
            var val = Properties.getValue(key);
            if (val != null) {
                return val.toString();
            }
        } catch (ex) {
        }
        return "";
    }

    function getNumberProperty(key as String, fallback as Number) as Number {
        try {
            var val = Properties.getValue(key);
            if (val instanceof Number) {
                return val as Number;
            }
            if (val instanceof String) {
                var parsed = (val as String).toNumber();
                if (parsed != null) {
                    return parsed;
                }
            }
        } catch (ex) {
        }
        return fallback;
    }

    function trimString(text as String) as String {
        var len = text.length();
        if (len == 0) {
            return "";
        }
        var chars = text.toCharArray();
        var start = 0;
        while (start < len && isWhitespace(chars[start].toNumber())) {
            start++;
        }
        var end = len - 1;
        while (end >= start && isWhitespace(chars[end].toNumber())) {
            end--;
        }
        if (start > end) {
            return "";
        }
        return text.substring(start, end + 1) as String;
    }

    function isWhitespace(ch as Number) as Boolean {
        return ch == 32 || ch == 9 || ch == 10 || ch == 13;
    }
}
