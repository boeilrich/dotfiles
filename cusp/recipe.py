"""The cusp colour scheme as a paint recipe. See PLAN.md.

python3 cusp/recipe.py             show the colours, today's next to the new ones
python3 cusp/recipe.py --preview   also write cusp/preview, a Ghostty theme to try out
"""
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent


def to_oklab(hex_):
    r, g, b = (x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
               for x in (int(hex_[i:i + 2], 16) / 255 for i in (1, 3, 5)))
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def to_hex(L, a, b):
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    rgb = (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
           -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
           -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
    rgb = (12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055 for x in rgb)
    return "#" + "".join(f"{round(min(max(x, 0), 1) * 255):02x}" for x in rgb)


def mix(base, paint, percent):
    """Stir `percent` of `paint` into `base`. Same as CSS color-mix(in oklab, paint percent%, base)."""
    return to_hex(*(x + (y - x) * percent / 100 for x, y in zip(to_oklab(base), to_oklab(paint))))


# ---- the recipe: everything below is the whole colour scheme ----

# the tubes: the 8 pure colours every screen has
BLACK, WHITE = "#000000", "#ffffff"
TUBES = {"red": "#ff0000", "green": "#00ff00", "yellow": "#ffff00",
         "blue": "#0000ff", "magenta": "#ff00ff", "cyan": "#00ffff"}
TUBES["orange"] = mix(TUBES["red"], TUBES["yellow"], 50)
TUBES["violet"] = mix(TUBES["blue"], TUBES["magenta"], 50)

# rule 1: two base paints, and every grey is cream stirred into ink
ink = mix(BLACK, WHITE, 17.5)
cream = mix(WHITE, mix(TUBES["orange"], TUBES["yellow"], 50), 15)
surface, black, grey, white, text = (mix(ink, cream, p) for p in (10, 25, 60, 90, 95))

# rule 2: a colour is half tube, half white; its bright version gets 40% cream on top
colour = {name: mix(white, tube, 50) for name, tube in TUBES.items()}
bright = {name: mix(c, cream, 40) for name, c in colour.items()}

# rule 3: a tinted background is ink with a little tube: 15% for a line, 25% for a word
tint = {name: mix(ink, TUBES[name], 15) for name in ("red", "green", "yellow")}
tint["yellow_strong"] = mix(ink, TUBES["yellow"], 25)

SIX = ("red", "green", "yellow", "blue", "magenta", "cyan")
ansi = [black, *(colour[n] for n in SIX), white, grey, *(bright[n] for n in SIX), cream]
extra = {"ink": ink, "surface": surface, "text": text,
         "orange": colour["orange"], "violet": colour["violet"],
         **{f"tint_{n}": c for n, c in tint.items()}}

# ---- end of the recipe ----


def contrast(a, b):
    def light(h):
        r, g, b = (x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
                   for x in (int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)))
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    hi, lo = sorted((light(a), light(b)), reverse=True)
    return (hi + 0.05) / (lo + 0.05)


def check():
    for c in (*colour.values(), *bright.values(), white, text, cream):
        assert contrast(c, ink) >= 6, f"{c} is too dark to read"
    assert contrast(grey, surface) >= 4.5, "grey is too dark to read"
    for c in (surface, black, *tint.values()):
        assert contrast(text, c) >= 7, f"text is hard to read on {c}"


def ghostty():
    return "\n".join([f"background = {ink}", f"foreground = {text}",
                      f"cursor-color = {text}", f"cursor-text = {ink}",
                      f"selection-background = {black}", f"selection-foreground = {text}", "",
                      *(f"palette = {i}={c}" for i, c in enumerate(ansi))]) + "\n"


def show():
    sys.path.insert(0, str(HERE / "old"))
    sys.dont_write_bytecode = True
    import cusp_gen
    p = cusp_gen.palette()
    today = [p["black_mid"], *cusp_gen.ansi(p)[1:]]    # ANSI black as in the cusp-preview theme
    today += [p["black_dim"], p["black"], p["white_mid"], p["orange"], p["violet"]]
    today += ["#301c1e", "#1c2a19", "#2a2819", "#46421f"]    # diff colours typed into themes.lua

    def ansi_code(h, layer):
        return f"\033[{layer};2;" + ";".join(str(int(h[i:i + 2], 16)) for i in (1, 3, 5)) + "m"

    names = ["black", *SIX, "white", "grey", *(n + " bright" for n in SIX), "cream", *extra]
    print(f"{'#':>2} {"name":19} {'today':23} {'new':23} contrast")
    for i, (name, old, new) in enumerate(zip(names, today, [*ansi, *extra.values()], strict=True)):
        cells = "".join(f"{ansi_code(c, 48)}      \033[0m {ansi_code(c, 38)}{c} text\033[0m   "
                        for c in (old, new))
        print(f"{i if i < 16 else '':>2} {name:19} {cells}{contrast(new, ink):5.1f}")


if __name__ == "__main__":
    check()
    show()
    if "--preview" in sys.argv[1:]:
        (HERE / "preview").write_text(ghostty())
        print(f"\ntry it: ghostty --theme={HERE / 'preview'}")
