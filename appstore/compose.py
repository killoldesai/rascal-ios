"""Builds the App Store screenshots (1290 x 2796, iPhone 6.9") from the raw simulator screenshots.

Each image: a brand-colour background, a headline in Fredoka and a line of Nunito, and the real screen in a
phone frame that bleeds off the bottom edge.

Usage:  python appstore/compose.py RAW_DIR OUT_DIR
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "Rascal" / "Resources" / "Fonts"
W, H = 1290, 2796

INK = (0x1E, 0x24, 0x33)
WHITE = (255, 255, 255)

# (raw file, headline, subline, background, text colour)
SHOTS = [
    ("03-plan.png", "Cheap dinners that don't taste cheap", "A week of dinners that fits your budget.", (0x5A, 0xA9, 0xF5), INK),
    ("05-grocery.png", "Priced like you actually shop", "Real pack sizes. No $0.30 onions.", (0x3C, 0xC7, 0x9A), INK),
    ("13-cook.png", "Cook it, step by step", "Big text, timers, and the screen stays on.", (0xFF, 0x8A, 0x65), INK),
    ("15-stash.png", "Watch your Stash grow", "Every dinner you cook fills Rascal up.", (0xFF, 0xC8, 0x45), INK),
    ("23-receipt-reveal.png", "Scan your receipt, see what you saved", "Rascal compares it with the plan.", (0xFF, 0xC8, 0x45), INK),
    ("02b-rules.png", "Never ignores your no-go foods", "No oven? No problem.", (0x6C, 0x5C, 0xE7), WHITE),
    ("17-pantry-ticked.png", "Raid your own pantry", "Tick what you have. It comes off the bill.", (0x2B, 0xB8, 0xCC), INK),
    ("11-paywall.png", "Free week, clear trial, cancel anytime", "The price and trial are always in plain sight.", (0xB9, 0xA7, 0xF7), INK),
]


def font(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), size)
    axes = f.get_variation_axes()
    values = []
    for a in axes:
        label = a.get("name", b"")
        label = label.decode() if isinstance(label, bytes) else str(label)
        values.append(weight if "eight" in label else max(a["minimum"], min(a["maximum"], a["default"] if "idth" not in label else 100)))
    f.set_variation_by_axes(values)
    return f


def wrap(draw, text, fnt, width):
    lines, line = [], ""
    for word in text.split():
        trial = (line + " " + word).strip()
        if draw.textlength(trial, font=fnt) <= width or not line:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def compose(raw: Path, headline: str, sub: str, bg, fg, out: Path) -> None:
    canvas = Image.new("RGB", (W, H), bg)
    # a soft lighter disc behind the phone
    glow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(glow).ellipse((-200, 900, W + 200, 2700), fill=60)
    canvas.paste(Image.new("RGB", (W, H), WHITE), (0, 0), glow.filter(ImageFilter.GaussianBlur(120)))
    d = ImageDraw.Draw(canvas)

    head_font = font("Fredoka-Variable.ttf", 112, 700)
    sub_font = font("Nunito-Variable.ttf", 54, 800)
    y = 150
    for line in wrap(d, headline, head_font, W - 200):
        d.text((W / 2, y), line, font=head_font, fill=fg, anchor="ma")
        y += 128
    d.text((W / 2, y + 22), sub, font=sub_font, fill=fg, anchor="ma")

    shot = Image.open(raw).convert("RGB")
    inner_w = 1060
    inner_h = round(shot.height * inner_w / shot.width)
    shot = shot.resize((inner_w, inner_h), Image.LANCZOS)
    radius = 96
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, shot.width, shot.height), radius=radius, fill=255)

    bezel = 22
    frame_w, frame_h = inner_w + 2 * bezel, inner_h + 2 * bezel
    fx, fy = (W - frame_w) // 2, 640
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((fx, fy + 30, fx + frame_w, fy + frame_h + 30), radius=radius + bezel,
                                             fill=(0, 0, 0, 90))
    canvas.paste(shadow.filter(ImageFilter.GaussianBlur(40)).convert("RGB"), (0, 0), shadow.filter(ImageFilter.GaussianBlur(40)).split()[3])
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle((fx, fy, fx + frame_w, fy + frame_h), radius=radius + bezel, fill=(0x12, 0x14, 0x1C))
    canvas.paste(shot, (fx + bezel, fy + bezel), mask)
    canvas.save(out, optimize=True)


def main() -> None:
    raw_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    for i, (raw, head, sub, bg, fg) in enumerate(SHOTS, 1):
        src = raw_dir / raw
        if not src.exists():
            print("missing", raw)
            continue
        out = out_dir / f"{i:02d}-{Path(raw).stem}.png"
        compose(src, head, sub, bg, fg, out)
        print("wrote", out.name)


if __name__ == "__main__":
    main()
