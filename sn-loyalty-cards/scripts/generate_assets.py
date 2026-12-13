#!/usr/bin/env python3
"""Generate SN Loyalty Cards previews and 1440x720 Connect IQ Store hero banner."""

import math
import os
import subprocess
import tempfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS_DIR = os.path.join(ROOT_DIR, "assets")
DRAWABLES_DIR = os.path.join(ROOT_DIR, "resources", "drawables")
SN_LOGO_SVG = "/home/cbt/Work/GitHub/sn-logo/svg/sn-logo-white-on-transparent.svg"
FONT_BOLD = "/usr/share/fonts/noto/NotoSans-Bold.ttf"
FONT_REG = "/usr/share/fonts/noto/NotoSans-Regular.ttf"

SN_RED = (230, 36, 41)
TEXT_MUTED = (154, 154, 154)
DOT_INACTIVE = (58, 58, 58)

# Exact EAN-13 tables matching BarcodeEncoder.mc
EAN_L = [0x0D, 0x19, 0x13, 0x3D, 0x23, 0x31, 0x2F, 0x3B, 0x37, 0x0B]
EAN_G = [0x27, 0x33, 0x1B, 0x21, 0x1D, 0x39, 0x05, 0x11, 0x09, 0x17]
EAN_R = [0x72, 0x66, 0x6C, 0x42, 0x5C, 0x4E, 0x50, 0x44, 0x48, 0x74]
EAN_PARITY = [0x00, 0x0B, 0x0D, 0x0E, 0x13, 0x19, 0x1C, 0x15, 0x16, 0x1A]


def encode_ean13(code: str) -> list[int]:
    digits = [int(c) for c in code]
    mods = [1, 0, 1]
    parity = EAN_PARITY[digits[0]]
    for i in range(6):
        use_g = ((parity >> (5 - i)) & 1) == 1
        pat = EAN_G[digits[i + 1]] if use_g else EAN_L[digits[i + 1]]
        for b in range(6, -1, -1):
            mods.append((pat >> b) & 1)
    mods.extend([0, 1, 0, 1, 0])
    for i in range(7, 13):
        pat = EAN_R[digits[i]]
        for b in range(6, -1, -1):
            mods.append((pat >> b) & 1)
    mods.extend([1, 0, 1])
    return mods


def draw_pagination(draw: ImageDraw.ImageDraw, w: int, y: int, count: int, active: int):
    dot_r = 4
    active_w = 18
    spacing = 12
    total_w = (count - 1) * (dot_r * 2) + active_w + (count - 1) * spacing
    x = (w - total_w) // 2
    for i in range(count):
        if i == active:
            draw.rounded_rectangle([x, y - dot_r, x + active_w, y + dot_r], radius=dot_r, fill=SN_RED)
            x += active_w + spacing
        else:
            draw.ellipse([x, y - dot_r, x + dot_r * 2, y + dot_r], fill=DOT_INACTIVE)
            x += dot_r * 2 + spacing


def render_barcode_screen(label: str, code: str, idx: int, total: int) -> Image.Image:
    size = 454
    img = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    draw = ImageDraw.Draw(img)

    if total > 1:
        draw_pagination(draw, size, int(size * 0.095), total, idx)

    font_label = ImageFont.truetype(FONT_BOLD, 32)
    font_code = ImageFont.truetype(FONT_REG, 22)
    font_counter = ImageFont.truetype(FONT_BOLD, 18)

    label_y = int(size * 0.18)
    draw.text((size // 2, label_y), label, font=font_label, fill=(255, 255, 255), anchor="mm")

    accent_w = int(size * 0.14)
    draw.rounded_rectangle(
        [(size - accent_w) // 2, label_y + 22, (size + accent_w) // 2, label_y + 26],
        radius=2,
        fill=SN_RED,
    )

    card_w = int(size * 0.84)
    card_h = int(size * 0.40)
    card_x = (size - card_w) // 2
    card_y = (size - card_h) // 2
    draw.rounded_rectangle([card_x, card_y, card_x + card_w, card_y + card_h], radius=18, fill=(255, 255, 255))

    mods = encode_ean13(code)
    bar_w = 3
    total_bw = len(mods) * bar_w
    start_x = (size - total_bw) // 2
    pad_y = int(card_h * 0.12)
    bar_top = card_y + pad_y
    full_h = card_h - pad_y * 2
    norm_h = int(full_h * 0.90)

    for i, m in enumerate(mods):
        if m == 1:
            is_guard = (i <= 2) or (45 <= i <= 49) or (i >= 92)
            bh = full_h if is_guard else norm_h
            x0 = start_x + i * bar_w
            draw.rectangle([x0, bar_top, x0 + bar_w - 1, bar_top + bh], fill=(0, 0, 0))

    draw.text((size // 2, int(size * 0.815)), code, font=font_code, fill=TEXT_MUTED, anchor="mm")
    if total > 1:
        draw.text((size // 2, int(size * 0.895)), f"{idx + 1} / {total}", font=font_counter, fill=(90, 90, 90), anchor="mm")

    return img


def render_qr_screen(label: str, code: str, idx: int, total: int) -> Image.Image:
    size = 454
    img = Image.new("RGBA", (size, size), (0, 0, 0, 255))
    draw = ImageDraw.Draw(img)

    if total > 1:
        draw_pagination(draw, size, int(size * 0.095), total, idx)

    font_label = ImageFont.truetype(FONT_BOLD, 32)
    font_code = ImageFont.truetype(FONT_REG, 22)
    font_counter = ImageFont.truetype(FONT_BOLD, 18)

    label_y = int(size * 0.175)
    draw.text((size // 2, label_y), label, font=font_label, fill=(255, 255, 255), anchor="mm")

    accent_w = int(size * 0.14)
    draw.rounded_rectangle(
        [(size - accent_w) // 2, label_y + 22, (size + accent_w) // 2, label_y + 26],
        radius=2,
        fill=SN_RED,
    )

    card_side = int(size * 0.54)
    card_x = (size - card_side) // 2
    card_y = (size - card_side) // 2 + int(size * 0.02)
    draw.rounded_rectangle([card_x, card_y, card_x + card_side, card_y + card_side], radius=16, fill=(255, 255, 255))

    # Render deterministic 21x21 QR-like finder + data pattern for preview
    qr_n = 21
    cell = 9
    qr_px = qr_n * cell
    ox = card_x + (card_side - qr_px) // 2
    oy = card_y + (card_side - qr_px) // 2

    def draw_finder(cx, cy):
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                dist = max(abs(dx), abs(dy))
                if dist != 2:
                    x0 = ox + (cx + dx) * cell
                    y0 = oy + (cy + dy) * cell
                    draw.rectangle([x0, y0, x0 + cell - 1, y0 + cell - 1], fill=(0, 0, 0))

    draw_finder(3, 3)
    draw_finder(qr_n - 4, 3)
    draw_finder(3, qr_n - 4)

    # Timing patterns & deterministic interior pattern
    for i in range(8, qr_n - 8):
        if i % 2 == 0:
            draw.rectangle([ox + i * cell, oy + 6 * cell, ox + (i + 1) * cell - 1, oy + 7 * cell - 1], fill=(0, 0, 0))
            draw.rectangle([ox + 6 * cell, oy + i * cell, ox + 7 * cell - 1, oy + (i + 1) * cell - 1], fill=(0, 0, 0))

    seed = 0x5A3C
    for y in range(qr_n):
        for x in range(qr_n):
            in_tl = x < 9 and y < 9
            in_tr = x >= qr_n - 8 and y < 9
            in_bl = x < 9 and y >= qr_n - 8
            if in_tl or in_tr or in_bl or x == 6 or y == 6:
                continue
            seed = (seed * 1103515245 + 12345) & 0x7FFFFFFF
            if (seed >> 16) & 1:
                draw.rectangle([ox + x * cell, oy + y * cell, ox + (x + 1) * cell - 1, oy + (y + 1) * cell - 1], fill=(0, 0, 0))

    draw.text((size // 2, int(size * 0.825)), code, font=font_code, fill=TEXT_MUTED, anchor="mm")
    if total > 1:
        draw.text((size // 2, int(size * 0.90)), f"{idx + 1} / {total}", font=font_counter, fill=(90, 90, 90), anchor="mm")

    return img


def make_round_watch(screen_img: Image.Image, target_d: int) -> Image.Image:
    pad = 24
    canvas = Image.new("RGBA", (target_d + pad * 2, target_d + pad * 2), (0, 0, 0, 0))
    cx = cy = canvas.width // 2
    r_outer = target_d // 2 + 12
    r_inner = target_d // 2

    draw = ImageDraw.Draw(canvas)
    # Metallic bezel ring matching SN Minimal / SN Carbon hero banners
    draw.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], fill=(70, 76, 86, 255))
    draw.ellipse([cx - r_outer + 3, cy - r_outer + 3, cx + r_outer - 3, cy + r_outer - 3], fill=(28, 31, 36, 255))
    draw.ellipse([cx - r_inner - 2, cy - r_inner - 2, cx + r_inner + 2, cy + r_inner + 2], fill=(10, 10, 12, 255))

    resized = screen_img.resize((target_d, target_d), Image.Resampling.LANCZOS)
    mask = Image.new("L", (target_d, target_d), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, target_d - 1, target_d - 1], fill=255)
    canvas.paste(resized, (cx - r_inner, cy - r_inner), mask)
    return canvas


def render_hero(barcode_screen: Image.Image) -> Image.Image:
    W, H = 1440, 720
    bg = Image.new("RGBA", (W, H), (0, 0, 0, 255))

    # Subtle radial red glow behind the watch on the right
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    gpx = glow.load()
    gx, gy = int(W * 0.72), H // 2
    for y in range(0, H, 2):
        for x in range(int(W * 0.35), W, 2):
            d = math.hypot((x - gx) / 480.0, (y - gy) / 420.0)
            if d < 1.0:
                a = int(38 * ((1.0 - d) ** 2))
                for dy in range(2):
                    for dx in range(2):
                        if x + dx < W and y + dy < H:
                            gpx[x + dx, y + dy] = (180, 20, 25, a)
    bg = Image.alpha_composite(bg, glow)
    draw = ImageDraw.Draw(bg)

    # Rasterize SN logo on the left
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_logo = tf.name
    try:
        subprocess.run(["rsvg-convert", "-w", "360", "-h", "360", SN_LOGO_SVG, "-o", tmp_logo], check=True)
        logo = Image.open(tmp_logo).convert("RGBA")
        bbox = logo.getbbox()
        if bbox:
            logo = logo.crop(bbox)
        target_h = 220
        target_w = int(logo.width * target_h / logo.height)
        logo = logo.resize((target_w, target_h), Image.Resampling.LANCZOS)
        logo_x = 80
        logo_y = (H - target_h) // 2
        bg.paste(logo, (logo_x, logo_y), logo)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Vertical red divider line
    div_x = logo_x + target_w + 38
    draw.rounded_rectangle([div_x, logo_y + 4, div_x + 10, logo_y + target_h - 4], radius=5, fill=SN_RED)

    # Brand text: SN (white) + LOYALTY / CARDS (red)
    text_x = div_x + 36
    font_sn = ImageFont.truetype(FONT_BOLD, 92)
    font_sub = ImageFont.truetype(FONT_BOLD, 74)
    draw.text((text_x, logo_y - 10), "SN", font=font_sn, fill=(255, 255, 255))
    draw.text((text_x, logo_y + 82), "LOYALTY", font=font_sub, fill=SN_RED)
    draw.text((text_x, logo_y + 154), "CARDS", font=font_sub, fill=SN_RED)

    # Watch mockup on the right
    watch = make_round_watch(barcode_screen, 510)
    wx = W - watch.width - 78
    wy = (H - watch.height) // 2
    bg.paste(watch, (wx, wy), watch)

    return bg.convert("RGB")


def render_launcher_icon() -> Image.Image:
    """Render 65x65 watch launcher icon matching the 500x500 Store icon (transparent outer corners)."""
    ss = 8
    S = 65 * ss
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bg)

    # Layer 1: Pure white rounded card with crisp black barcode bars
    pad_x = int(S * 0.05)
    pad_y = int(S * 0.13)
    draw.rounded_rectangle(
        [pad_x, pad_y, S - pad_x, S - pad_y],
        radius=int(S * 0.12),
        fill=(255, 255, 255, 255),
    )

    bar_top = pad_y + int(S * 0.09)
    bar_bot = S - pad_y - int(S * 0.09)
    bars = [
        (0.13, 0.055),
        (0.215, 0.032),
        (0.275, 0.068),
        (0.375, 0.035),
        (0.440, 0.060),
        (0.530, 0.032),
        (0.592, 0.068),
        (0.692, 0.035),
        (0.758, 0.055),
        (0.840, 0.038),
    ]
    for xf, wf in bars:
        x0 = int(S * xf)
        x1 = int(S * (xf + wf))
        draw.rectangle([x0, bar_top, x1, bar_bot], fill=(14, 15, 19, 255))

    # Layer 2: SN logo with crisp solid dark contour
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_logo = tf.name
    try:
        subprocess.run(["rsvg-convert", "-w", "512", "-h", "512", SN_LOGO_SVG, "-o", tmp_logo], check=True)
        logo = Image.open(tmp_logo).convert("RGBA")
        bbox = logo.getbbox()
        if bbox:
            logo = logo.crop(bbox)
        lh = int(S * 0.48)
        lw = int(logo.width * lh / logo.height)
        logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)

        lx = (S - lw) // 2
        ly = (S - lh) // 2

        alpha_canvas = Image.new("L", (S, S), 0)
        alpha_canvas.paste(logo.split()[3], (lx, ly))
        contour_mask = alpha_canvas.point(lambda p: 255 if p > 80 else 0)
        for _ in range(3):
            contour_mask = contour_mask.filter(ImageFilter.MaxFilter(7))

        contour_layer = Image.new("RGBA", (S, S), (12, 13, 16, 255))
        bg = Image.composite(contour_layer, bg, contour_mask)

        logo_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        logo_layer.paste(logo, (lx, ly), logo)
        bg = Image.alpha_composite(bg, logo_layer)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Layer 3: Crisp SN red horizontal scan line
    laser_y = S // 2
    lx0 = int(S * 0.02)
    lx1 = S - int(S * 0.02)
    beam_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(beam_layer)
    bdraw.rounded_rectangle(
        [lx0, laser_y - int(S * 0.032), lx1, laser_y + int(S * 0.032)],
        radius=int(S * 0.032),
        fill=(230, 36, 41, 255),
    )
    bdraw.rounded_rectangle(
        [lx0 + int(S * 0.03), laser_y - int(S * 0.01), lx1 - int(S * 0.03), laser_y + int(S * 0.01)],
        radius=int(S * 0.01),
        fill=(255, 195, 195, 210),
    )
    bg = Image.alpha_composite(bg, beam_layer)

    return bg.resize((65, 65), Image.Resampling.LANCZOS)


def render_store_icon_500() -> Image.Image:
    """Render 500x500 Connect IQ Store icon: black barcode on white card -> SN logo with crisp dark contour -> red scan line."""
    ss = 4
    S = 500 * ss
    bg = Image.new("RGBA", (S, S), (12, 13, 16, 255))
    draw = ImageDraw.Draw(bg)

    # Layer 1: Pure white rounded card with crisp black barcode bars
    pad_x = int(S * 0.08)
    pad_y = int(S * 0.16)
    draw.rounded_rectangle(
        [pad_x, pad_y, S - pad_x, S - pad_y],
        radius=int(S * 0.10),
        fill=(255, 255, 255, 255),
    )

    bar_top = pad_y + int(S * 0.085)
    bar_bot = S - pad_y - int(S * 0.085)
    bars = [
        (0.145, 0.036),
        (0.200, 0.018),
        (0.236, 0.048),
        (0.304, 0.022),
        (0.346, 0.040),
        (0.406, 0.018),
        (0.444, 0.050),
        (0.514, 0.020),
        (0.554, 0.042),
        (0.616, 0.018),
        (0.654, 0.048),
        (0.722, 0.022),
        (0.764, 0.038),
        (0.822, 0.034),
    ]
    for xf, wf in bars:
        x0 = int(S * xf)
        x1 = int(S * (xf + wf))
        draw.rectangle([x0, bar_top, x1, bar_bot], fill=(14, 15, 19, 255))

    # Layer 2 (between barcode and red laser line): SN logo with razor-sharp solid dark contour (no blur)
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_logo = tf.name
    try:
        subprocess.run(["rsvg-convert", "-w", "1000", "-h", "1000", SN_LOGO_SVG, "-o", tmp_logo], check=True)
        logo = Image.open(tmp_logo).convert("RGBA")
        bbox = logo.getbbox()
        if bbox:
            logo = logo.crop(bbox)
        lh = int(S * 0.44)
        lw = int(logo.width * lh / logo.height)
        logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)

        lx = (S - lw) // 2
        ly = (S - lh) // 2

        # Build crisp, uniform circular-dilated contour around the logo silhouette
        alpha_canvas = Image.new("L", (S, S), 0)
        alpha_canvas.paste(logo.split()[3], (lx, ly))
        # Binarize alpha then apply clean morphological dilation (circular-ish via repeated small MaxFilter)
        contour_mask = alpha_canvas.point(lambda p: 255 if p > 80 else 0)
        for _ in range(5):
            contour_mask = contour_mask.filter(ImageFilter.MaxFilter(9))

        contour_layer = Image.new("RGBA", (S, S), (12, 13, 16, 255))
        bg = Image.composite(contour_layer, bg, contour_mask)

        # Crisp SN logo centered cleanly inside the dark contour
        logo_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        logo_layer.paste(logo, (lx, ly), logo)
        bg = Image.alpha_composite(bg, logo_layer)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Layer 3 (topmost): Crisp SN red horizontal laser scan line across both barcode and SN logo
    laser_y = S // 2
    lx0 = pad_x - int(S * 0.025)
    lx1 = S - pad_x + int(S * 0.025)

    glow_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(glow_layer)
    gdraw.rounded_rectangle(
        [lx0, laser_y - 10 * ss, lx1, laser_y + 10 * ss],
        radius=10 * ss,
        fill=(230, 36, 41, 135),
    )
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(radius=6 * ss))
    bg = Image.alpha_composite(bg, glow_layer)

    beam_layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(beam_layer)
    bdraw.rounded_rectangle(
        [lx0, laser_y - 6 * ss, lx1, laser_y + 6 * ss],
        radius=6 * ss,
        fill=(230, 36, 41, 255),
    )
    bdraw.rounded_rectangle(
        [lx0 + 10 * ss, laser_y - 2 * ss, lx1 - 10 * ss, laser_y + 2 * ss],
        radius=2 * ss,
        fill=(255, 190, 190, 210),
    )
    bg = Image.alpha_composite(bg, beam_layer)

    return bg.resize((500, 500), Image.Resampling.LANCZOS).convert("RGB")


def main():
    os.makedirs(ASSETS_DIR, exist_ok=True)
    os.makedirs(DRAWABLES_DIR, exist_ok=True)

    icon = render_launcher_icon()
    icon.save(os.path.join(DRAWABLES_DIR, "launcher_icon.png"))

    store_icon = render_store_icon_500()
    store_icon.save(os.path.join(ASSETS_DIR, "sn-loyalty-cards-icon-500x500.png"))

    p_bar = render_barcode_screen("BIEDRONKA", "5901234123457", 0, 2)
    p_qr = render_qr_screen("LIDL PLUS", "LIDL-987654321", 1, 2)

    p_bar.save(os.path.join(ASSETS_DIR, "preview-barcode.png"))
    p_qr.save(os.path.join(ASSETS_DIR, "preview-qr.png"))

    hero = render_hero(p_bar)
    hero.save(os.path.join(ASSETS_DIR, "sn-loyalty-cards-hero-1440x720.png"))
    print("Generated launcher icon, 500x500 store icon, previews, and hero banner.")


if __name__ == "__main__":
    main()
