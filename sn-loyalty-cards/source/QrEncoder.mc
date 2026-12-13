import Toybox.Lang;

class QrMatrix {
    var size as Number;
    var modules as ByteArray; // size * size, 0 or 1

    function initialize(size as Number, modules as ByteArray) {
        self.size = size;
        self.modules = modules;
    }

    function get(x as Number, y as Number) as Number {
        return modules[y * size + x];
    }
}

// Fast, low-memory offline QR Code encoder (ISO/IEC 18004)
// Supports Versions 1..4, Byte mode, Error Correction Level L (up to 78 bytes).
// Uses in-place Mask 0 ((x + y) % 2 == 0) to stay well within Connect IQ watchdog and memory limits.
module QrEncoder {
    // Version parameters for V1..V4, ECC Level L (all single-block)
    const VER_SIZES = [21, 25, 29, 33];
    const VER_DATA_CW = [19, 34, 55, 80];
    const VER_ECC_CW = [7, 10, 15, 20];
    const VER_MAX_BYTES = [17, 32, 53, 78];
    const VER_ALIGN = [0, 18, 22, 26];

    // Precomputed 15-bit format info for ECC Level L (01) + Mask 0 (000)
    const FORMAT_INFO_L_M0 = 0x77C4;

    function encode(text as String) as QrMatrix? {
        var utf8 = text.toUtf8Array();
        var byteLen = utf8.size();
        if (byteLen == 0 || byteLen > 78) {
            return null;
        }

        var verIdx = 0;
        while (verIdx < 4 && byteLen > VER_MAX_BYTES[verIdx]) {
            verIdx++;
        }
        if (verIdx >= 4) {
            return null;
        }

        var size = VER_SIZES[verIdx];
        var dataCw = VER_DATA_CW[verIdx];
        var eccCw = VER_ECC_CW[verIdx];

        // 1. Build data + ECC codewords in a single ByteArray
        var allCw = buildCodewords(utf8, dataCw, eccCw);

        // 2. Allocate compact 1-byte-per-module matrix and function mask
        var totalCells = size * size;
        var mat = new [totalCells]b;
        var isFunc = new [totalCells]b;

        drawFunctionPatterns(mat, isFunc, size, VER_ALIGN[verIdx]);
        placeDataBitsMasked0(mat, isFunc, size, allCw);
        drawFormatInfo(mat, size, FORMAT_INFO_L_M0);

        return new QrMatrix(size, mat);
    }

    // Build Byte-mode data codewords + Reed-Solomon ECC directly into a ByteArray
    function buildCodewords(utf8 as Array<Number>, dataCw as Number, eccCw as Number) as ByteArray {
        var byteLen = utf8.size();
        var allCw = new [dataCw + eccCw]b;

        // Byte mode: 4-bit mode (0100), 8-bit length, payload bytes, 4-bit terminator (0000)
        // Byte 0: [0100][len high 4]
        allCw[0] = 0x40 | ((byteLen >> 4) & 0x0F);

        // Bytes 1..byteLen: [prev low 4][curr high 4]
        var prevLow = byteLen & 0x0F;
        for (var i = 0; i < byteLen; i++) {
            var b = utf8[i] & 0xFF;
            allCw[i + 1] = (prevLow << 4) | ((b >> 4) & 0x0F);
            prevLow = b & 0x0F;
        }

        // Final data byte: [last low 4][0000 terminator]
        allCw[byteLen + 1] = prevLow << 4;

        // Pad remaining data codewords with alternating 0xEC, 0x11
        var padToggle = 0;
        for (var i = byteLen + 2; i < dataCw; i++) {
            allCw[i] = (padToggle == 0) ? 0xEC : 0x11;
            padToggle = 1 - padToggle;
        }

        // Compute Reed-Solomon ECC over allCw[0..dataCw-1]
        var gen = new [eccCw]b;
        gen[eccCw - 1] = 1;
        var root = 1;
        for (var i = 0; i < eccCw; i++) {
            for (var j = 0; j < eccCw; j++) {
                var prod = gfMul(gen[j], root);
                if (j + 1 < eccCw) {
                    prod = prod ^ gen[j + 1];
                }
                gen[j] = prod;
            }
            root = gfMul(root, 2);
        }

        var rem = new [eccCw]b;
        for (var i = 0; i < dataCw; i++) {
            var factor = allCw[i] ^ rem[0];
            for (var j = 0; j < eccCw - 1; j++) {
                rem[j] = rem[j + 1];
            }
            rem[eccCw - 1] = 0;
            if (factor != 0) {
                for (var j = 0; j < eccCw; j++) {
                    rem[j] = rem[j] ^ gfMul(gen[j], factor);
                }
            }
        }

        for (var i = 0; i < eccCw; i++) {
            allCw[dataCw + i] = rem[i];
        }
        return allCw;
    }

    function gfMul(a as Number, b as Number) as Number {
        var res = 0;
        var aa = a;
        var bb = b;
        while (bb > 0) {
            if ((bb & 1) != 0) {
                res = res ^ aa;
            }
            aa = aa << 1;
            if ((aa & 0x100) != 0) {
                aa = aa ^ 0x11D;
            }
            bb = bb >> 1;
        }
        return res;
    }

    function setFunc(mat as ByteArray, isFunc as ByteArray, size as Number, x as Number, y as Number, dark as Number) as Void {
        if (x >= 0 && x < size && y >= 0 && y < size) {
            var idx = y * size + x;
            mat[idx] = dark;
            isFunc[idx] = 1;
        }
    }

    function drawFinder(mat as ByteArray, isFunc as ByteArray, size as Number, cx as Number, cy as Number) as Void {
        for (var dy = -4; dy <= 4; dy++) {
            for (var dx = -4; dx <= 4; dx++) {
                var ax = (dx < 0) ? -dx : dx;
                var ay = (dy < 0) ? -dy : dy;
                var dist = (ax > ay) ? ax : ay;
                var dark = (dist != 2 && dist != 4) ? 1 : 0;
                setFunc(mat, isFunc, size, cx + dx, cy + dy, dark);
            }
        }
    }

    function drawAlignment(mat as ByteArray, isFunc as ByteArray, size as Number, cx as Number, cy as Number) as Void {
        for (var dy = -2; dy <= 2; dy++) {
            for (var dx = -2; dx <= 2; dx++) {
                var ax = (dx < 0) ? -dx : dx;
                var ay = (dy < 0) ? -dy : dy;
                var dist = (ax > ay) ? ax : ay;
                var dark = (dist != 1) ? 1 : 0;
                setFunc(mat, isFunc, size, cx + dx, cy + dy, dark);
            }
        }
    }

    function drawFunctionPatterns(mat as ByteArray, isFunc as ByteArray, size as Number, alignCenter as Number) as Void {
        // Timing patterns
        for (var i = 0; i < size; i++) {
            var dark = ((i & 1) == 0) ? 1 : 0;
            setFunc(mat, isFunc, size, 6, i, dark);
            setFunc(mat, isFunc, size, i, 6, dark);
        }

        // Three finder patterns + separators
        drawFinder(mat, isFunc, size, 3, 3);
        drawFinder(mat, isFunc, size, size - 4, 3);
        drawFinder(mat, isFunc, size, 3, size - 4);

        // Alignment pattern for V2..V4
        if (alignCenter > 0) {
            drawAlignment(mat, isFunc, size, alignCenter, alignCenter);
        }

        // Reserve format info areas
        for (var i = 0; i <= 8; i++) {
            if (i != 6) {
                setFunc(mat, isFunc, size, 8, i, 0);
                setFunc(mat, isFunc, size, i, 8, 0);
            }
        }
        for (var i = 0; i < 8; i++) {
            setFunc(mat, isFunc, size, size - 1 - i, 8, 0);
        }
        for (var i = 0; i < 7; i++) {
            setFunc(mat, isFunc, size, 8, size - 1 - i, 0);
        }

        // Dark module
        setFunc(mat, isFunc, size, 8, size - 8, 1);
    }

    // Place data bits in zig-zag order and apply Mask 0 ((x + y) % 2 == 0) in-place
    function placeDataBitsMasked0(mat as ByteArray, isFunc as ByteArray, size as Number, cw as ByteArray) as Void {
        var totalBits = cw.size() * 8;
        var bitIdx = 0;
        var upward = true;

        var right = size - 1;
        while (right >= 1) {
            if (right == 6) {
                right--;
            }
            for (var vert = 0; vert < size; vert++) {
                var y = upward ? (size - 1 - vert) : vert;
                var rowOff = y * size;
                for (var j = 0; j < 2; j++) {
                    var x = right - j;
                    var idx = rowOff + x;
                    if (isFunc[idx] == 0) {
                        var dark = 0;
                        if (bitIdx < totalBits) {
                            dark = (cw[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1;
                            bitIdx++;
                        }
                        if (((x + y) & 1) == 0) {
                            dark = 1 - dark;
                        }
                        mat[idx] = dark;
                    }
                }
            }
            upward = !upward;
            right -= 2;
        }
    }

    function drawFormatInfo(mat as ByteArray, size as Number, bits as Number) as Void {
        // First copy: around top-left finder
        for (var i = 0; i <= 5; i++) {
            mat[i * size + 8] = (bits >> i) & 1;
        }
        mat[7 * size + 8] = (bits >> 6) & 1;
        mat[8 * size + 8] = (bits >> 7) & 1;
        mat[8 * size + 7] = (bits >> 8) & 1;
        for (var i = 9; i < 15; i++) {
            mat[8 * size + (14 - i)] = (bits >> i) & 1;
        }

        // Second copy: bottom-left & top-right
        for (var i = 0; i < 8; i++) {
            mat[8 * size + (size - 1 - i)] = (bits >> i) & 1;
        }
        for (var i = 8; i < 15; i++) {
            mat[(size - 15 + i) * size + 8] = (bits >> i) & 1;
        }
    }
}
