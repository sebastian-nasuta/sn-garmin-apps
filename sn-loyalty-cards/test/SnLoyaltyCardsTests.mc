import Toybox.Lang;
import Toybox.Test;

(:test)
function testEan13Validation(logger as Logger) as Boolean {
    Test.assertEqual(true, CardStore.isValidEan13("5901234123457"));
    Test.assertEqual(false, CardStore.isValidEan13("5901234123458"));
    Test.assertEqual(false, CardStore.isValidEan13("12345"));
    Test.assertEqual(false, CardStore.isValidEan13("590123412345A"));
    return true;
}

(:test)
function testAutoDetection(logger as Logger) as Boolean {
    Test.assertEqual(CardStore.TYPE_EAN13, CardStore.detectType("5901234123457"));
    Test.assertEqual(CardStore.TYPE_CODE128, CardStore.detectType("1234567890123456"));
    Test.assertEqual(CardStore.TYPE_CODE128, CardStore.detectType("ABC-987654"));
    Test.assertEqual(CardStore.TYPE_QR, CardStore.detectType("https://lidlplus.example/card/12345678901234567890"));
    return true;
}

(:test)
function testEan13Encoding(logger as Logger) as Boolean {
    var mods13 = BarcodeEncoder.encodeEan13("5901234123457");
    Test.assert(mods13 != null);
    var m13 = mods13 as Array<Number>;
    Test.assertEqual(95, m13.size());
    // Start guard: 101
    Test.assertEqual(1, m13[0]);
    Test.assertEqual(0, m13[1]);
    Test.assertEqual(1, m13[2]);
    // Center guard: 01010
    Test.assertEqual(0, m13[45]);
    Test.assertEqual(1, m13[46]);
    Test.assertEqual(0, m13[47]);
    Test.assertEqual(1, m13[48]);
    Test.assertEqual(0, m13[49]);
    // End guard: 101
    Test.assertEqual(1, m13[92]);
    Test.assertEqual(0, m13[93]);
    Test.assertEqual(1, m13[94]);

    // 12-digit input should compute identical 95 modules
    var mods12 = BarcodeEncoder.encodeEan13("590123412345");
    Test.assert(mods12 != null);
    var m12 = mods12 as Array<Number>;
    Test.assertEqual(95, m12.size());
    for (var i = 0; i < 95; i++) {
        Test.assertEqual(m13[i], m12[i]);
    }
    return true;
}

(:test)
function testCode128Encoding(logger as Logger) as Boolean {
    // 16 digits -> Code C: Start(1) + 8 pairs + Check(1) = 10 symbols * 11 + 13 = 123 modules
    var cNumeric = BarcodeEncoder.encodeCode128("1234567890123456");
    Test.assert(cNumeric != null);
    Test.assertEqual(123, (cNumeric as Array<Number>).size());

    // Odd 5 digits -> Start C(1) + 2 pairs + Code B(1) + 1 digit + Check(1) = 6 * 11 + 13 = 79 modules
    var cOdd = BarcodeEncoder.encodeCode128("12345");
    Test.assert(cOdd != null);
    Test.assertEqual(79, (cOdd as Array<Number>).size());

    // Alphanumeric -> Code B: Start(1) + 4 chars + Check(1) = 6 * 11 + 13 = 79 modules
    var cAlpha = BarcodeEncoder.encodeCode128("LIDL");
    Test.assert(cAlpha != null);
    Test.assertEqual(79, (cAlpha as Array<Number>).size());

    // Empty returns null
    Test.assert(BarcodeEncoder.encodeCode128("") == null);
    return true;
}

(:test)
function testQrEncoding(logger as Logger) as Boolean {
    // Version 1 (<= 17 bytes): 21x21
    var qr1 = QrEncoder.encode("LIDL-123456789");
    Test.assert(qr1 != null);
    var m1 = qr1 as QrMatrix;
    Test.assertEqual(21, m1.size);
    // Top-left finder center (3,3) is dark, ring (1,1) is light, border (0,0) is dark
    Test.assertEqual(1, m1.get(0, 0));
    Test.assertEqual(0, m1.get(1, 1));
    Test.assertEqual(1, m1.get(3, 3));
    // Dark module at (8, size - 8)
    Test.assertEqual(1, m1.get(8, 21 - 8));

    // Version 2 (18..32 bytes): 25x25
    var qr2 = QrEncoder.encode("1234567890123456789012345");
    Test.assert(qr2 != null);
    Test.assertEqual(25, (qr2 as QrMatrix).size);

    // Version 3 (33..53 bytes): 29x29
    var qr3 = QrEncoder.encode("https://example.com/loyalty/card/1234567890");
    Test.assert(qr3 != null);
    Test.assertEqual(29, (qr3 as QrMatrix).size);

    // Version 4 (54..78 bytes): 33x33
    var qr4 = QrEncoder.encode("123456789012345678901234567890123456789012345678901234567890123456789012345678");
    Test.assert(qr4 != null);
    Test.assertEqual(33, (qr4 as QrMatrix).size);

    // Empty and >78 bytes return null
    Test.assert(QrEncoder.encode("") == null);
    Test.assert(QrEncoder.encode("1234567890123456789012345678901234567890123456789012345678901234567890123456789") == null);
    return true;
}
