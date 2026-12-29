"""Render the phosphor Plymouth theme into a theme directory.

Plymouth's script plugin can only place images, and draws text with its own
font stack, so the shell's look (Glass TTY with a phosphor bloom, see Glow.qml)
is baked into a glyph atlas here: one small PNG per character and colour, with
the glow included. The script then spells text out of those glyphs on the
font's 10px grid.

Usage: plymouth.py OUT_DIR FONT TEMPLATE CONFIG_JSON
"""

import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

# Glass TTY VT220 is drawn on a 20px grid: 20px text is 10px wide per character.
SIZES = {
    # size: (advance, pad, glow radius, colours)
    20: (10, 8, 2.5, ["fg", "mid", "hot", "alert", "dim"]),
    40: (20, 14, 4.0, ["fg"]),
}

# Printable ASCII. Lowercase maps onto uppercase, like RText's `caps`.
CODES = [c for c in range(33, 127) if not chr(c).islower()]


def rgb(hex_colour):
    h = hex_colour.lstrip("#")
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def glow(mask, colour, radius, gain=1.6):
    """A crisp mask in `colour` over a blurred copy of itself: Glow.qml's bloom."""
    halo = mask.filter(ImageFilter.GaussianBlur(radius)).point(
        lambda a: min(255, round(a * gain))
    )
    out = Image.new("RGBA", mask.size, colour + (0,))
    out.putalpha(halo)
    core = Image.new("RGBA", mask.size, colour + (0,))
    core.putalpha(mask)
    out.alpha_composite(core)
    return out


def glyphs(out, font_path, palette):
    for size, (advance, pad, radius, colours) in SIZES.items():
        font = ImageFont.truetype(font_path, size)
        ascent, descent = font.getmetrics()
        top = (size - ascent - descent + 1) // 2
        for code in CODES:
            mask = Image.new("L", (advance + 2 * pad, size + 2 * pad), 0)
            ImageDraw.Draw(mask).text((pad, pad + top), chr(code), font=font, fill=255)
            for name in colours:
                glow(mask, rgb(palette[name]), radius).save(out / f"{size}-{name}-{code}.png")


def block(out, name, width, height, colour, pad=8, alpha=255, radius=2.5):
    mask = Image.new("L", (width + 2 * pad, height + 2 * pad), 0)
    ImageDraw.Draw(mask).rectangle((pad, pad, pad + width - 1, pad + height - 1), fill=alpha)
    glow(mask, rgb(colour), radius).save(out / f"{name}.png")


def glyph_table():
    """Plymouth script has no ord(), so the script looks codes up in this table."""
    lines = []
    for code in range(32, 127):
        char = chr(code)
        literal = char.replace("\\", "\\\\").replace('"', '\\"')
        lines.append(f'global.G["{literal}"] = {ord(char.upper())};')
    return "\n".join(lines)


def script_string(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def atlas_table():
    """What the script has to preload: it can't open files once root is switched."""
    lines = [f"global.CODES = [{', '.join(map(str, CODES))}];"]
    for size, (_, _, _, colours) in SIZES.items():
        lines.append(f"global.COLOURS[{size}] = [{', '.join(map(script_string, colours))}];")
    return "\n".join(lines)


def main():
    out, font_path, template, config_path = sys.argv[1:]
    out = Path(out)
    config = json.loads(Path(config_path).read_text())
    palette = config["palette"]

    glyphs(out, font_path, palette)

    # Cursor.qml: a block half a character cell wide and 90% of the line tall.
    block(out, "cursor", 10, 18, palette["fg"])
    # Meter.qml: lit segments glow, unlit ones are dim at 55%.
    block(out, "seg-on", 6, 14, palette["fg"])
    block(out, "seg-off", 6, 14, palette["dim"], alpha=round(255 * 0.55), radius=0.1)

    for name in ("fg", "panel", "bg"):
        Image.new("RGB", (1, 1), rgb(palette[name])).save(out / f"px-{name}.png")

    r, g, b = (c / 255 for c in rgb(palette["bg"]))
    header = "\n".join(
        [
            f"global.host = {script_string(config['host'].upper())};",
            f"global.volume = {script_string(config['volume'].upper())};",
            f"global.bg_r = {r:.4f}; global.bg_g = {g:.4f}; global.bg_b = {b:.4f};",
            glyph_table(),
            atlas_table(),
        ]
    )
    script = Path(template).read_text().replace("@CONFIG@", header)
    (out / "phosphor.script").write_text(script)


if __name__ == "__main__":
    main()
