"""Generate the cusp palette and write it into the Ghostty and Neovim themes.

Usage: python3 cusp_gen.py           (writes the Ghostty theme)
       python3 cusp_gen.py --nvim    (also rewrites `cusp.lua` in the current directory)
       python3 cusp_gen.py --check   (verify the hex values in cusp.md)
       python3 cusp_gen.py --report  (contrast and closest colour pairs)

32 colours, defined in OKLCH: 8 hues x 3 tones, plus 8 neutrals. See cusp.md.

Three rules:
1. Hues: the six RGB-cube corners; orange and violet are midpoints, cream is
   the midpoint of orange and yellow.
2. Accents: relative to each hue's gamut cusp (the most saturated colour sRGB
   can show at that hue), in three tones t = -1, 0, 1:

       L = MIX * cusp_L + (1 - MIX) * (BASE_L + L_STEP * t)
       C = (SAT + L_STEP / 2 * t) * cusp_C

3. Neutrals: step in from the two ends. Blacks use 0, 1, 3, 6 steps; whites use
   0, 1, 3 and then meet the blacks, so white_dim is black_br tinted cream.
   The whites are the cream hue at SAT / 3.
"""
import colorsys
import math
import pathlib
import re
import sys

# accents: dim, normal and bright are one step apart in lightness and saturation
MIX = 0.30
BASE_L, L_STEP = 0.85, 0.10
SAT = 0.45
TONES = {suffix: (BASE_L + t * L_STEP, SAT + t * L_STEP / 2)
         for suffix, t in (("_dim", -1), ("", 0), ("_br", 1))}

# neutrals: each ramp steps inwards from its outer end, in 0, 1, 3, 6 steps
BLACK_L, WHITE_L, WHITE_STEP = 0.175, 0.985, 0.040
BLACK_STEP = L_STEP * (1 - MIX)                    # the same step as between tones
STEPS = (0, 1, 3, 6)

SUFFIXES = ("_dim", "", "_mid", "_br")             # neutral names, dark to light
ANSI = ["black", "red", "green", "yellow", "blue", "magenta", "cyan", "white"]
ANSI += [n + "_br" for n in ANSI]


def oklch_to_linear(L, C, h):
    a, b = C * math.cos(math.radians(h)), C * math.sin(math.radians(h))
    l_ = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m_ = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s_ = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (4.0767416621 * l_ - 3.3077115913 * m_ + 0.2309699292 * s_,
            -1.2684380046 * l_ + 2.6097574011 * m_ - 0.3413193965 * s_,
            -0.0041960863 * l_ - 0.7034186147 * m_ + 1.7076147010 * s_)


def in_gamut(L, C, h):
    return all(-1e-6 <= x <= 1 + 1e-6 for x in oklch_to_linear(L, C, h))


def rgb_to_oklch(rgb):
    r, gr, b = (x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in rgb)
    l = (0.4122214708 * r + 0.5363325363 * gr + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * gr + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * gr + 0.6299787005 * b) ** (1 / 3)
    A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            math.hypot(A, B), math.degrees(math.atan2(B, A)) % 360)


# hues: the six corners of the RGB cube; orange and violet sit midway between neighbours
def mid(a, b):
    return (a + ((b - a + 180) % 360 - 180) / 2) % 360


CORNERS = {"red": (1, 0, 0), "yellow": (1, 1, 0), "green": (0, 1, 0),
           "cyan": (0, 1, 1), "blue": (0, 0, 1), "magenta": (1, 0, 1)}
HUES = {n: rgb_to_oklch(c)[2] for n, c in CORNERS.items()}
HUES["orange"] = mid(HUES["red"], HUES["yellow"])
HUES["violet"] = mid(HUES["blue"], HUES["magenta"])
HUES = dict(sorted(HUES.items(), key=lambda kv: kv[1]))
TEXT_HUE = mid(HUES["orange"], HUES["yellow"])    # cream: between orange and yellow


def cusp(h):
    """(L, C) of the colour at hue h with one RGB channel full and another zero."""
    def edge(t):
        return rgb_to_oklch(colorsys.hsv_to_rgb(t, 1, 1))

    def offset(t):
        return (edge(t)[2] - h + 180) % 360 - 180

    # hue rises along each of the six edges: pick the one containing h, then bisect
    lo, hi = next((i / 6, (i + 1) / 6) for i in range(6)
                  if offset(i / 6) <= 0 < offset((i + 1) / 6))
    for _ in range(40):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if offset(mid) <= 0 else (lo, mid)
    return edge(lo)[:2]


def to_hex(L, C, h):
    """OKLCH -> sRGB hex; chroma is reduced until the colour fits in sRGB."""
    while C > 0 and not in_gamut(L, C, h):
        C -= 0.002
    enc = lambda x: 12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055
    return "#" + "".join(f"{round(min(max(enc(x), 0), 1) * 255):02x}"
                         for x in oklch_to_linear(L, max(C, 0), h))


def palette():
    p = {}
    for name, h in HUES.items():
        cusp_l, cusp_c = cusp(h)
        for suffix, (base_l, sat) in TONES.items():
            p[name + suffix] = to_hex(MIX * cusp_l + (1 - MIX) * base_l, sat * cusp_c, h)
    blacks = [BLACK_L + BLACK_STEP * k for k in STEPS]
    # the whites are the cream hue at a third of the accent saturation; white_dim
    # is where the two ramps meet, the same lightness as black_br
    text_c = SAT / 3 * cusp(TEXT_HUE)[1]
    whites = [blacks[-1]] + [WHITE_L - WHITE_STEP * k for k in (3, 1, 0)]
    for suffix, black, white in zip(SUFFIXES, blacks, whites):
        p["black" + suffix] = to_hex(black, 0, 0)
        p["white" + suffix] = to_hex(white, text_c, TEXT_HUE)
    return p


def ansi(p):
    """The 16 terminal colours: normal 0-7, bright 8-15."""
    return [p[n] for n in ANSI]


def write_ghostty(p, path=pathlib.Path(__file__).resolve().parents[2] / "ghostty/.config/ghostty/themes/cusp"):
    bg, fg = p["black_dim"], p["white_mid"]
    lines = [f"background = {bg}", f"foreground = {fg}",
             f"cursor-color = {fg}", f"cursor-text = {bg}",
             f"selection-background = {p['black_mid']}", f"selection-foreground = {fg}", ""]
    lines += [f"palette = {i}={col}" for i, col in enumerate(ansi(p))]
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")


def write_nvim(p, path="cusp.lua"):
    """Replace the `local c = {...}` and `local term = {...}` tables in place."""
    block = "local c = { -- generated by cusp_gen.py\n" + "".join(
        f'  {k:<11} = "{v}",\n' for k, v in p.items()) + "}"
    term = "local term = {\n  " + ", ".join(f'"{x}"' for x in ansi(p)) + ",\n}"
    with open(path) as f:
        s = f.read()
    s, n1 = re.subn(r"local c = \{.*?\n\}", lambda _: block, s, count=1, flags=re.S)
    s, n2 = re.subn(r"local term = \{.*?\n\}", lambda _: term, s, count=1, flags=re.S)
    if n1 != 1 or n2 != 1:
        raise SystemExit(f"{path}: could not find the colour tables to replace")
    with open(path, "w") as f:
        f.write(s)


def check(p, path=pathlib.Path(__file__).with_name("cusp.md")):
    """Fail if cusp.md lists a colour differently from the generator."""
    doc = path.read_text()
    listed = re.findall(r"\| `(\w+)` \| `(#[0-9a-f]{6})` \|", doc)
    wrong = [(n, h, p.get(n)) for n, h in listed if p.get(n) != h]
    wrong += sorted(set(re.findall(r"#[0-9a-f]{6}", doc)) - set(p.values()))
    missing = set(p) - {n for n, _ in listed}
    if wrong or missing or len(set(p.values())) != 32:
        raise SystemExit(f"{path.name} does not match: wrong={wrong} missing={missing}")
    print(f"{path.name} matches all {len(p)} colours")


def report(p, rows=8):
    """Contrast of every colour on the background, then the closest pairs of different families."""
    lin = lambda x: x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    rgb = lambda h: [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    lum = lambda h: 0.2126 * lin(rgb(h)[0]) + 0.7152 * lin(rgb(h)[1]) + 0.0722 * lin(rgb(h)[2])
    bg = lum(p["black_dim"])
    print("contrast on black_dim")
    for k, v in p.items():
        print(f"  {k:11} {v}  {(lum(v) + .05) / (bg + .05):5.1f}")

    def lab(h):
        L, C, hue = rgb_to_oklch(rgb(h))
        return L, C * math.cos(math.radians(hue)), C * math.sin(math.radians(hue))

    family = lambda k: k.split("_")[0]
    pairs = sorted((math.dist(lab(p[a]), lab(p[b])), a, b)
                   for a in p for b in p if a < b and family(a) != family(b))
    print("\nclosest pairs (OKLab distance; 0.02 is barely visible, 0.1 is clear)")
    for d, a, b in pairs[:rows]:
        print(f"  {d:.3f}  {a} / {b}")


if __name__ == "__main__":
    args = sys.argv[1:]
    p = palette()
    if "--check" in args:
        check(p)
    elif "--report" in args:
        report(p)
    else:
        if "--nvim" in args:
            write_nvim(p)  # first: it fails without writing anything if cusp.lua is missing
        write_ghostty(p)
        for k, v in p.items():
            print(f"{k:11} {v}")
