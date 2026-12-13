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
        target_h = 214
        target_w = int(round(logo.width * target_h / logo.height))
        logo = logo.resize((target_w, target_h), Image.Resampling.LANCZOS)
        logo_x = 87
        logo_y = 253
        bg.paste(logo, (logo_x, logo_y), logo)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Vertical red divider line (exact pixel match with SN Minimal / SN Carbon)
    draw.rounded_rectangle([324, 252, 333, 468], radius=5, fill=SN_RED)

    # Brand text: exact pixel match for white "SN" (x=366, y=277..348, h=72) + smaller single-line red "LOYALTY CARDS"
    font_sn = ImageFont.truetype(FONT_BOLD, 98)
    sn_bbox = draw.textbbox((0, 0), "SN", font=font_sn)
    draw.text((366 - sn_bbox[0], 277 - sn_bbox[1]), "SN", font=font_sn, fill=(255, 255, 255))

    font_sub = ImageFont.truetype(FONT_BOLD, 48)
    sub_bbox = draw.textbbox((0, 0), "LOYALTY CARDS", font=font_sub)
    draw.text((366 - sub_bbox[0], 392 - sub_bbox[1]), "LOYALTY CARDS", font=font_sub, fill=SN_RED)

    # Watch mockup on the right
    watch = make_round_watch(barcode_screen, 510)
    wx = W - watch.width - 78
    wy = (H - watch.height) // 2
    bg.paste(watch, (wx, wy), watch)

    return bg.convert("RGB")


def render_launcher_icon() -> Image.Image:
    """Render 65x65 minimalist premium watch launcher icon: dark VIP card with SN logo on top and crisp white barcode strip on bottom."""
    ss = 8
    S = 65 * ss
    bg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw = ImageDraw.Draw(bg)

    # Sleek rounded dark metal card
    px = int(S * 0.05)
    py = int(S * 0.11)
    cx0, cy0, cx1, cy1 = px, py, S - px, S - py
    cw = cx1 - cx0
    ch = cy1 - cy0
    rad = int(S * 0.13)

    # Card base with subtle vertical metallic gradient
    card = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cdraw = ImageDraw.Draw(card)
    for y in range(cy0, cy1):
        t = (y - cy0) / float(max(1, ch - 1))
        v = int(34 - 16 * t)
        cdraw.line([(cx0, y), (cx1, y)], fill=(v, v + 2, v + 5, 255))

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([cx0, cy0, cx1, cy1], radius=rad, fill=255)
    bg.paste(card, (0, 0), mask)

    # Crisp thin metallic border
    draw.rounded_rectangle([cx0, cy0, cx1, cy1], radius=rad, outline=(195, 200, 210, 255), width=int(S * 0.032))

    # Top zone: crisp SN logo on clean dark background
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_logo = tf.name
    try:
        subprocess.run(["rsvg-convert", "-w", "512", "-h", "512", SN_LOGO_SVG, "-o", tmp_logo], check=True)
        logo = Image.open(tmp_logo).convert("RGBA")
        bbox = logo.getbbox()
        if bbox:
            logo = logo.crop(bbox)
        lh = int(ch * 0.34)
        lw = int(logo.width * lh / logo.height)
        logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)
        lx = cx0 + (cw - lw) // 2
        ly = cy0 + int(ch * 0.10)
        bg.paste(logo, (lx, ly), logo)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Bold SN red separator between logo and barcode strip
    div_w = int(cw * 0.34)
    div_y = cy0 + int(ch * 0.50)
    div_h = max(2 * ss, int(S * 0.032))
    draw.rounded_rectangle(
        [cx0 + (cw - div_w) // 2, div_y, cx0 + (cw + div_w) // 2, div_y + div_h],
        radius=div_h // 2,
        fill=(230, 36, 41, 255),
    )

    # Bottom zone: clean white barcode strip (zero overlap with logo)
    strip_mx = int(cw * 0.10)
    sx0 = cx0 + strip_mx
    sx1 = cx1 - strip_mx
    sy0 = cy0 + int(ch * 0.60)
    sy1 = cy1 - int(ch * 0.10)
    sw = sx1 - sx0
    sh = sy1 - sy0
    draw.rounded_rectangle([sx0, sy0, sx1, sy1], radius=int(S * 0.05), fill=(255, 255, 255, 255))

    # Bold high-contrast black barcode bars inside white strip
    by0 = sy0 + int(sh * 0.18)
    by1 = sy1 - int(sh * 0.18)
    bars = [
        (0.09, 0.08),
        (0.22, 0.05),
        (0.32, 0.10),
        (0.47, 0.05),
        (0.57, 0.09),
        (0.71, 0.05),
        (0.81, 0.10),
    ]
    for xf, wf in bars:
        x0 = sx0 + int(sw * xf)
        x1 = sx0 + int(sw * (xf + wf))
        draw.rectangle([x0, by0, x1, by1], fill=(12, 13, 16, 255))

    return bg.resize((65, 65), Image.Resampling.LANCZOS)


def render_store_icon_500() -> Image.Image:
    """Render 500x500 full-bleed square Connect IQ Store cover image: dark titanium background + SN logo + bold red separator + white barcode strip."""
    ss = 2
    S = 500 * ss
    bg = Image.new("RGBA", (S, S), (12, 13, 16, 255))

    # Full-bleed sleek matte dark-titanium vertical gradient
    bdraw = ImageDraw.Draw(bg)
    for y in range(S):
        t = y / float(S - 1)
        r = int(30 - 17 * t)
        g = int(33 - 19 * t)
        b = int(40 - 23 * t)
        bdraw.line([(0, y), (S, y)], fill=(r, g, b, 255))

    # Subtle radial SN red ambient glow behind the logo/separator
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gpx = glow.load()
    gcx, gcy = S // 2, int(S * 0.42)
    for y in range(0, S, 2):
        for x in range(0, S, 2):
            d = math.hypot((x - gcx) / (S * 0.52), (y - gcy) / (S * 0.48))
            if d < 1.0:
                a = int(36 * ((1.0 - d) ** 2.3))
                for dy in range(2):
                    for dx in range(2):
                        if x + dx < S and y + dy < S:
                            gpx[x + dx, y + dy] = (230, 36, 41, a)
    bg = Image.alpha_composite(bg, glow)
    draw = ImageDraw.Draw(bg)

    # Top zone: large, bold, crisp SN logo
    with tempfile.NamedTemporaryFile(suffix=".png", delete=False) as tf:
        tmp_logo = tf.name
    try:
        subprocess.run(["rsvg-convert", "-w", "800", "-h", "800", SN_LOGO_SVG, "-o", tmp_logo], check=True)
        logo = Image.open(tmp_logo).convert("RGBA")
        bbox = logo.getbbox()
        if bbox:
            logo = logo.crop(bbox)
        lh = int(S * 0.36)
        lw = int(logo.width * lh / logo.height)
        logo = logo.resize((lw, lh), Image.Resampling.LANCZOS)
        lx = (S - lw) // 2
        ly = int(S * 0.11)
        bg.paste(logo, (lx, ly), logo)
    finally:
        if os.path.exists(tmp_logo):
            os.remove(tmp_logo)

    # Middle: bold SN red horizontal separator
    div_w = int(S * 0.34)
    div_h = 10 * ss
    div_y = int(S * 0.54)
    draw.rounded_rectangle(
        [(S - div_w) // 2, div_y, (S + div_w) // 2, div_y + div_h],
        radius=div_h // 2,
        fill=(230, 36, 41, 255),
    )

    # Bottom zone: crisp pure white rounded barcode strip spanning cleanly across the square
    mx = int(S * 0.10)
    sx0 = mx
    sx1 = S - mx
    sy0 = int(S * 0.64)
    sy1 = int(S * 0.89)
    sw = sx1 - sx0
    sh = sy1 - sy0
    draw.rounded_rectangle([sx0, sy0, sx1, sy1], radius=20 * ss, fill=(255, 255, 255, 255))

    # Crisp black barcode bars inside the white strip
    by0 = sy0 + int(sh * 0.18)
    by1 = sy1 - int(sh * 0.18)
    bars = [
        (0.06, 0.036),
        (0.115, 0.018),
        (0.152, 0.048),
        (0.220, 0.022),
        (0.262, 0.040),
        (0.322, 0.018),
        (0.360, 0.052),
        (0.432, 0.020),
        (0.472, 0.042),
        (0.534, 0.018),
        (0.572, 0.050),
        (0.642, 0.022),
        (0.684, 0.038),
        (0.742, 0.018),
        (0.780, 0.048),
        (0.848, 0.022),
        (0.890, 0.046),
    ]
    for xf, wf in bars:
        x0 = sx0 + int(sw * xf)
        x1 = sx0 + int(sw * (xf + wf))
        draw.rectangle([x0, by0, x1, by1], fill=(14, 15, 19, 255))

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
