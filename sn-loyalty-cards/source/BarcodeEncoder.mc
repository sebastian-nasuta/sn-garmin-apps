import Toybox.Lang;

module BarcodeEncoder {
    // EAN-13 7-bit digit encodings (MSB first)
    const EAN_L = [0x0D, 0x19, 0x13, 0x3D, 0x23, 0x31, 0x2F, 0x3B, 0x37, 0x0B];
    const EAN_G = [0x27, 0x33, 0x1B, 0x21, 0x1D, 0x39, 0x05, 0x11, 0x09, 0x17];
    const EAN_R = [0x72, 0x66, 0x6C, 0x42, 0x5C, 0x4E, 0x50, 0x44, 0x48, 0x74];
    // 6-bit parity mask for left 6 digits (0 = L, 1 = G, MSB first)
    const EAN_PARITY = [0x00, 0x0B, 0x0D, 0x0E, 0x13, 0x19, 0x1C, 0x15, 0x16, 0x1A];

    // Code 128 patterns for values 0..105 (11 bits each, MSB first)
    const C128_PATTERNS = [
        0x6CC, 0x66C, 0x666, 0x498, 0x48C, 0x44C, 0x4C8, 0x4C4, 0x464, 0x648,
        0x644, 0x624, 0x59C, 0x4DC, 0x4CE, 0x5CC, 0x4EC, 0x4E6, 0x672, 0x65C,
        0x64E, 0x6E4, 0x674, 0x76E, 0x74C, 0x72C, 0x726, 0x764, 0x734, 0x732,
        0x6D8, 0x6C6, 0x636, 0x518, 0x458, 0x446, 0x588, 0x468, 0x462, 0x688,
        0x628, 0x622, 0x5B8, 0x58E, 0x46E, 0x5D8, 0x5C6, 0x476, 0x776, 0x68E,
        0x62E, 0x6E8, 0x6E2, 0x6EE, 0x758, 0x746, 0x716, 0x768, 0x762, 0x71A,
        0x77A, 0x642, 0x78A, 0x530, 0x50C, 0x4B0, 0x486, 0x42C, 0x426, 0x590,
        0x584, 0x4D0, 0x4C2, 0x434, 0x432, 0x612, 0x650, 0x7BA, 0x614, 0x47A,
        0x53C, 0x4BC, 0x49E, 0x5E4, 0x4F4, 0x4F2, 0x7A4, 0x794, 0x792, 0x6DE,
        0x6F6, 0x7B6, 0x578, 0x51E, 0x45E, 0x5E8, 0x5E2, 0x7A8, 0x7A2, 0x5DE,
        0x5EE, 0x75E, 0x7AE, 0x684, 0x690, 0x69C
    ];
    // Code 128 Stop pattern (13 bits: 1100011101011)
    const C128_STOP = 0x18EB;

    // Encode EAN-13 from 12 or 13 ASCII digits. Returns 95-element array of 0/1, or null.
    function encodeEan13(code as String) as Array<Number>? {
        var len = code.length();
        if (len != 12 && len != 13) {
            return null;
        }

        var chars = code.toCharArray();
        var digits = new Array<Number>[13];
        for (var i = 0; i < len; i++) {
            var d = chars[i].toNumber() - 48;
            if (d < 0 || d > 9) {
                return null;
            }
            digits[i] = d;
        }

        if (len == 12) {
            var sum = 0;
            for (var i = 0; i < 12; i++) {
                sum += ((i % 2) == 0) ? digits[i] : (digits[i] * 3);
            }
            digits[12] = (10 - (sum % 10)) % 10;
        }

        var modules = new Array<Number>[95];
        var pos = 0;

        // Start guard: 101
        modules[pos] = 1; pos++;
        modules[pos] = 0; pos++;
        modules[pos] = 1; pos++;

        // Left 6 digits (digits[1..6]) using parity from digits[0]
        var parity = EAN_PARITY[digits[0]];
        for (var i = 0; i < 6; i++) {
            var useG = ((parity >> (5 - i)) & 1) == 1;
            var pat = useG ? EAN_G[digits[i + 1]] : EAN_L[digits[i + 1]];
            for (var b = 6; b >= 0; b--) {
                modules[pos] = (pat >> b) & 1;
                pos++;
            }
        }

        // Center guard: 01010
        modules[pos] = 0; pos++;
        modules[pos] = 1; pos++;
        modules[pos] = 0; pos++;
        modules[pos] = 1; pos++;
        modules[pos] = 0; pos++;

        // Right 6 digits (digits[7..12])
        for (var i = 7; i < 13; i++) {
            var pat = EAN_R[digits[i]];
            for (var b = 6; b >= 0; b--) {
                modules[pos] = (pat >> b) & 1;
                pos++;
            }
        }

        // End guard: 101
        modules[pos] = 1; pos++;
        modules[pos] = 0; pos++;
        modules[pos] = 1; pos++;

        return modules;
    }

    // Encode Code 128 (uses compact Code C for all-numeric >= 4 digits, Code B otherwise).
    function encodeCode128(code as String) as Array<Number>? {
        var len = code.length();
        if (len == 0) {
            return null;
        }

        var chars = code.toCharArray();
        var allDigits = true;
        for (var i = 0; i < len; i++) {
            var v = chars[i].toNumber();
            if (v < 32 || v > 126) {
                return null;
            }
            if (v < 48 || v > 57) {
                allDigits = false;
            }
        }

        var values = [] as Array<Number>;
        if (allDigits && len >= 4) {
            // Start Code C (105)
            values.add(105);
            var i = 0;
            while (i + 1 < len) {
                var pair = (chars[i].toNumber() - 48) * 10 + (chars[i + 1].toNumber() - 48);
                values.add(pair);
                i += 2;
            }
            if (i < len) {
                // Switch to Code B (100) for trailing single digit
                values.add(100);
                values.add(chars[i].toNumber() - 32);
            }
        } else {
            // Start Code B (104)
            values.add(104);
            for (var i = 0; i < len; i++) {
                values.add(chars[i].toNumber() - 32);
            }
        }

        // Compute modulo-103 checksum
        var checksum = values[0];
        for (var i = 1; i < values.size(); i++) {
            checksum += i * values[i];
        }
        values.add(checksum % 103);

        var totalModules = values.size() * 11 + 13;
        var modules = new Array<Number>[totalModules];
        var pos = 0;

        for (var i = 0; i < values.size(); i++) {
            var pat = C128_PATTERNS[values[i]];
            for (var b = 10; b >= 0; b--) {
                modules[pos] = (pat >> b) & 1;
                pos++;
            }
        }

        // Append 13-bit stop pattern
        for (var b = 12; b >= 0; b--) {
            modules[pos] = (C128_STOP >> b) & 1;
            pos++;
        }

        return modules;
    }
}
