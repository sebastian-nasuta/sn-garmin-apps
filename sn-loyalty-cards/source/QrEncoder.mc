import Toybox.Lang;

class QrMatrix {
    var size as Number;
    var modules as Array<Number>; // size * size, 0 or 1

    function initialize(size as Number, modules as Array<Number>) {
        self.size = size;
        self.modules = modules;
    }

    function get(x as Number, y as Number) as Number {
        return modules[y * size + x];
    }
}

// Pure offline QR Code encoder (ISO/IEC 18004)
// Supports Versions 1..4, Byte mode, Error Correction Level L (up to 78 bytes).
module QrEncoder {
    // Version parameters for V1..V4, ECC Level L (all single-block)
    const VER_SIZES = [21, 25, 29, 33];
    const VER_DATA_CW = [19, 34, 55, 80];
    const VER_ECC_CW = [7, 10, 15, 20];
    const VER_MAX_BYTES = [17, 32, 53, 78];
    const VER_ALIGN = [0, 18, 22, 26];

    // Precomputed 15-bit format info for ECC Level L (01) + masks 0..7
    const FORMAT_INFO_L = [
        0x77C4, 0x72F3, 0x7DAA, 0x789D,
        0x662F, 0x6318, 0x6C41, 0x6976
    ];

    function encode(text as String) as QrMatrix? {
        var bytes = stringToBytes(text);
        var byteLen = bytes.size();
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

        // 1. Build data codewords (Byte mode: 0100 + 8-bit length + bytes + terminator + pad)
        var data = buildDataCodewords(bytes, dataCw);

        // 2. Compute Reed-Solomon ECC codewords
        var ecc = computeReedSolomon(data, eccCw);

        // 3. Concatenate data + ECC
        var allCw = new Array<Number>[dataCw + eccCw];
        for (var i = 0; i < dataCw; i++) {
            allCw[i] = data[i];
        }
        for (var i = 0; i < eccCw; i++) {
            allCw[dataCw + i] = ecc[i];
        }

        // 4. Build base matrix (function patterns + reservation map)
        var base = new Array<Number>[size * size];
        var isFunc = new Array<Boolean>[size * size];
        for (var i = 0; i < size * size; i++) {
            base[i] = 0;
            isFunc[i] = false;
        }

        drawFunctionPatterns(base, isFunc, size, VER_ALIGN[verIdx]);
        placeDataBits(base, isFunc, size, allCw);

        // 5. Evaluate all 8 masks and pick lowest penalty
        var bestPenalty = 0x7FFFFFFF;
        var bestMatrix = null as Array<Number>?;

        for (var mask = 0; mask < 8; mask++) {
            var candidate = applyMask(base, isFunc, size, mask);
            drawFormatInfo(candidate, size, FORMAT_INFO_L[mask]);
            var penalty = computePenalty(candidate, size);
            if (penalty < bestPenalty) {
                bestPenalty = penalty;
                bestMatrix = candidate;
            }
        }

        if (bestMatrix == null) {
            return null;
        }
        return new QrMatrix(size, bestMatrix);
    }

    function stringToBytes(text as String) as Array<Number> {
        var utf8 = text.toUtf8Array();
        var len = utf8.size();
        var result = new Array<Number>[len];
        for (var i = 0; i < len; i++) {
            result[i] = utf8[i] & 0xFF;
        }
        return result;
    }

    function buildDataCodewords(bytes as Array<Number>, dataCw as Number) as Array<Number> {
        var bits = [] as Array<Number>;
        // Mode indicator: Byte = 0100
        appendBits(bits, 0x4, 4);
        // Character count (8 bits for V1..V9)
        appendBits(bits, bytes.size(), 8);
        // Payload bytes
        for (var i = 0; i < bytes.size(); i++) {
            appendBits(bits, bytes[i], 8);
        }
        // Terminator (up to 4 zero bits)
        var maxBits = dataCw * 8;
        var termBits = maxBits - bits.size();
        if (termBits > 4) {
            termBits = 4;
        }
        appendBits(bits, 0, termBits);
        // Pad to byte boundary
        while ((bits.size() % 8) != 0) {
            bits.add(0);
        }

        var cw = new Array<Number>[dataCw];
        var cwCount = bits.size() / 8;
        for (var i = 0; i < cwCount; i++) {
            var val = 0;
            for (var b = 0; b < 8; b++) {
                val = (val << 1) | bits[i * 8 + b];
            }
            cw[i] = val;
        }

        var padToggle = 0;
        for (var i = cwCount; i < dataCw; i++) {
            cw[i] = (padToggle == 0) ? 0xEC : 0x11;
            padToggle = 1 - padToggle;
        }
        return cw;
    }

    function appendBits(bits as Array<Number>, value as Number, count as Number) as Void {
        for (var i = count - 1; i >= 0; i--) {
            bits.add((value >> i) & 1);
        }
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

    function computeReedSolomon(data as Array<Number>, eccLen as Number) as Array<Number> {
        // Build generator polynomial of degree eccLen (coefficients without leading 1)
        var gen = new Array<Number>[eccLen];
        for (var i = 0; i < eccLen; i++) {
            gen[i] = 0;
        }
        gen[eccLen - 1] = 1;

        var root = 1;
        for (var i = 0; i < eccLen; i++) {
            for (var j = 0; j < eccLen; j++) {
                gen[j] = gfMul(gen[j], root);
                if (j + 1 < eccLen) {
                    gen[j] = gen[j] ^ gen[j + 1];
                }
            }
            root = gfMul(root, 2);
        }

        var rem = new Array<Number>[eccLen];
        for (var i = 0; i < eccLen; i++) {
            rem[i] = 0;
        }

        for (var i = 0; i < data.size(); i++) {
            var factor = data[i] ^ rem[0];
            for (var j = 0; j < eccLen - 1; j++) {
                rem[j] = rem[j + 1];
            }
            rem[eccLen - 1] = 0;
            if (factor != 0) {
                for (var j = 0; j < eccLen; j++) {
                    rem[j] = rem[j] ^ gfMul(gen[j], factor);
                }
            }
        }
        return rem;
    }

    function setFunc(mat as Array<Number>, isFunc as Array<Boolean>, size as Number, x as Number, y as Number, dark as Number) as Void {
        if (x >= 0 && x < size && y >= 0 && y < size) {
            var idx = y * size + x;
            mat[idx] = dark;
            isFunc[idx] = true;
        }
    }

    function drawFinder(mat as Array<Number>, isFunc as Array<Boolean>, size as Number, cx as Number, cy as Number) as Void {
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

    function drawAlignment(mat as Array<Number>, isFunc as Array<Boolean>, size as Number, cx as Number, cy as Number) as Void {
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

    function drawFunctionPatterns(mat as Array<Number>, isFunc as Array<Boolean>, size as Number, alignCenter as Number) as Void {
        // Timing patterns
        for (var i = 0; i < size; i++) {
            var dark = ((i % 2) == 0) ? 1 : 0;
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

        // Reserve format info areas (actual bits written after masking)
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

    function placeDataBits(mat as Array<Number>, isFunc as Array<Boolean>, size as Number, cw as Array<Number>) as Void {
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
                for (var j = 0; j < 2; j++) {
                    var x = right - j;
                    var idx = y * size + x;
                    if (!isFunc[idx]) {
                        var dark = 0;
                        if (bitIdx < totalBits) {
                            dark = (cw[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1;
                            bitIdx++;
                        }
                        mat[idx] = dark;
                    }
                }
            }
            upward = !upward;
            right -= 2;
        }
    }

    function applyMask(base as Array<Number>, isFunc as Array<Boolean>, size as Number, mask as Number) as Array<Number> {
        var out = new Array<Number>[size * size];
        for (var y = 0; y < size; y++) {
            for (var x = 0; x < size; x++) {
                var idx = y * size + x;
                var val = base[idx];
                if (!isFunc[idx]) {
                    var invert = false;
                    if (mask == 0) {
                        invert = ((x + y) % 2) == 0;
                    } else if (mask == 1) {
                        invert = (y % 2) == 0;
                    } else if (mask == 2) {
                        invert = (x % 3) == 0;
                    } else if (mask == 3) {
                        invert = ((x + y) % 3) == 0;
                    } else if (mask == 4) {
                        invert = (((y / 2) + (x / 3)) % 2) == 0;
                    } else if (mask == 5) {
                        invert = (((x * y) % 2) + ((x * y) % 3)) == 0;
                    } else if (mask == 6) {
                        invert = ((((x * y) % 2) + ((x * y) % 3)) % 2) == 0;
                    } else {
                        invert = ((((x + y) % 2) + ((x * y) % 3)) % 2) == 0;
                    }
                    if (invert) {
                        val = 1 - val;
                    }
                }
                out[idx] = val;
            }
        }
        return out;
    }

    function drawFormatInfo(mat as Array<Number>, size as Number, bits as Number) as Void {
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

    function computePenalty(mat as Array<Number>, size as Number) as Number {
        var penalty = 0;

        // Rule 1: adjacent modules in row/col of same color
        for (var y = 0; y < size; y++) {
            var runColor = mat[y * size];
            var runLen = 1;
            for (var x = 1; x < size; x++) {
                var c = mat[y * size + x];
                if (c == runColor) {
                    runLen++;
                    if (runLen == 5) {
                        penalty += 3;
                    } else if (runLen > 5) {
                        penalty += 1;
                    }
                } else {
                    runColor = c;
                    runLen = 1;
                }
            }
        }
        for (var x = 0; x < size; x++) {
            var runColor = mat[x];
            var runLen = 1;
            for (var y = 1; y < size; y++) {
                var c = mat[y * size + x];
                if (c == runColor) {
                    runLen++;
                    if (runLen == 5) {
                        penalty += 3;
                    } else if (runLen > 5) {
                        penalty += 1;
                    }
                } else {
                    runColor = c;
                    runLen = 1;
                }
            }
        }

        // Rule 2: 2x2 blocks of same color
        for (var y = 0; y < size - 1; y++) {
            for (var x = 0; x < size - 1; x++) {
                var c = mat[y * size + x];
                if (c == mat[y * size + x + 1] &&
                    c == mat[(y + 1) * size + x] &&
                    c == mat[(y + 1) * size + x + 1]) {
                    penalty += 3;
                }
            }
        }

        // Rule 4: dark module ratio balance
        var darkCount = 0;
        var total = size * size;
        for (var i = 0; i < total; i++) {
            darkCount += mat[i];
        }
        var diff = darkCount * 20 - total * 10;
        if (diff < 0) {
            diff = -diff;
        }
        penalty += (diff / total) * 10;

        return penalty;
    }
}
