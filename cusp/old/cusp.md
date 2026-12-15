# cusp

A dark colour scheme: cream on a neutral near-black. All 32 colours follow from a few formulas, and no hex value or hue is picked by hand.

## Goals

1. Simple and minimal: three rules and seven numbers.
2. Recreatable: one hue angle per colour, derived from the RGB cube, and the generator derives the rest. Any hue can be overridden.
3. Accessible: every accent passes 4.5:1 on the background, and no accent is below 6:1.
4. Legible and glanceable: text is highest contrast, and accents differ by hue, tone and lightness.
5. ANSI parity: the 16 ANSI colours are the theme, and a further 16 are an optional extension.
6. Lively: chroma is a share of what each hue can reach, never a flat value.
7. Defined in OKLCH.
8. Violet is the primary colour. It is in the extension, not the ANSI 16, and UI chrome leans on it.

## Design ideas

1. **Compute, don't pick.** A colour is the output of a rule. To change the scheme, change a number and regenerate.
2. **Measure in perceptual units.** Equal numeric steps should look like roughly equal steps.
3. **Hues are related, not picked.** They come from the RGB cube, and the in-between colours are midpoints.
4. **Treat hues alike, but not identically.** Every hue goes through the same formula. The formula's input, the cusp, is what differs.
5. **Colour belongs to content.** Backgrounds are pure grey, so any colour you see on them carries information.
6. **Warm text.** Light neutrals lean slightly yellow: cream instead of blue-white.
7. **Few levels, used consistently.** Three tones per hue and four steps per neutral ramp.
8. **A small core.** The 16 ANSI colours are the theme. Everything else is optional.

## The three rules

1. **Hues come from the RGB cube.** Red, yellow, green, cyan, blue and magenta take the hue of the cube's corners. Orange is halfway between red and yellow, and violet halfway between blue and magenta. Cream, the hue of the text, is halfway between orange and yellow.
2. **Accents sit relative to their own cusp.** Every hue gets 45% of the chroma its cusp reaches, and a lightness that is 70% shared by all hues and 30% pulled towards its own cusp. Dim, normal and bright are one step apart.
3. **Neutrals step in from both ends.** Blacks rise from the background in steps of 0, 1, 3 and 6, and the whites fall from white in steps of 0, 1 and 3. The ramps meet at `black_br`/`white_dim`. The whites are the cream hue at a third of the accent saturation.

```
accents   L = MIX × cusp_L + (1 − MIX) × (BASE_L + L_STEP × t)      MIX = 0.30, BASE_L = 0.85, L_STEP = 0.10
          C = (SAT + L_STEP/2 × t) × cusp_C                         SAT = 0.45
          t = −1 dim, 0 normal, +1 bright
blacks    L = BLACK_L + (1 − MIX) × L_STEP × k      k = 0, 1, 3, 6      C = 0
whites    L = WHITE_L − WHITE_STEP × k              k = 0, 1, 3         C = SAT/3 × cusp_C(cream)
white_dim L = black_br
```

The theme is the 16 ANSI colours. A further 16 are an optional extension built from the same rules.

## The colour model

cusp works in **OKLCH**, which describes a colour with three independent numbers:

| Symbol | Name | Range here | Meaning |
| --- | --- | --- | --- |
| L | lightness | 0 to 1 | how light it looks |
| C | chroma | 0 to about 0.3 | how far it is from grey |
| h | hue | 0° to 360° | which colour |

Hex and RGB mix these together: changing one channel shifts lightness, vividness and hue at once. In OKLCH you can change one and keep the others, and equal L looks about equally light across hues.

**Gamut.** A screen can't show every (L, C, h). The set it can show with sRGB is its gamut, and its shape differs from hue to hue.

## The cusp

Fix a hue and plot every displayable colour by lightness and chroma. You get a rough triangle: black at the bottom, white at the top, and one point that sticks out furthest. That point is the **cusp**, the most vivid colour of that hue.

```
L
1 ┤● white
  │  ╲
  │    ╲
  │      ● cusp (most chroma)
  │    ╱
  │  ╱
0 ┤● black
  └────────── C
```

| Hue | h | cusp L | cusp C |
| --- | --- | --- | --- |
| red | 29.2° | 0.628 | 0.258 |
| orange | 69.5° | 0.789 | 0.171 |
| yellow | 109.8° | 0.968 | 0.211 |
| green | 142.5° | 0.866 | 0.295 |
| cyan | 194.8° | 0.905 | 0.155 |
| blue | 264.1° | 0.452 | 0.313 |
| violet | 296.2° | 0.538 | 0.294 |
| magenta | 328.4° | 0.702 | 0.322 |

Two facts drive the whole design:

- **Cusps sit at very different lightness.** Yellow's is nearly white, violet's is in the middle.
- **Cusps reach very different chroma.** The same C can be mild for one hue and impossible for another.

So giving every hue the same L and C is the wrong kind of equality. cusp measures each colour **relative to its own cusp** instead.

## Accents

### Lightness: a weighted average

```
L = 0.30 × cusp_L + 0.70 × BASE_L
```

This blends two goals. `BASE_L` pulls all hues to a common level, so they feel like one family. `cusp_L` pulls each hue to where it is most itself. The weight, called `MIX`, is 0.30.

| MIX | yellow L | yellow contrast | violet L | violet contrast |
| --- | --- | --- | --- | --- |
| 0.00 | 0.850 | 12.2 | 0.850 | 11.8 |
| 0.30 | 0.885 | 13.6 | 0.756 | 8.4 |
| 1.00 | 0.968 | 17.6 | 0.538 | 3.5 |

At 0 both have the same lightness, far from yellow's cusp. At 1 each sits on its cusp, and violet becomes much darker than yellow. 0.30 keeps them close while letting each lean its own way. The value was chosen by eye.

### Chroma: a share of the maximum

```
C = SAT × cusp_C
```

`SAT` = 0.45 means "45% of the most this hue can ever do". Hues end up with different C but the same relative intensity.

### Worked examples

**Yellow** (h = 109.8°). Its cusp is L = 0.968, C = 0.211.

```
L = 0.30 × 0.968 + 0.70 × 0.85 = 0.885
C = 0.45 × 0.211               = 0.095
OKLCH(0.885, 0.095, 109.8°)  →  #dddf95
```

**Violet** (h = 296.2°). Its cusp is L = 0.538, C = 0.294.

```
L = 0.30 × 0.538 + 0.70 × 0.85 = 0.756
C = 0.45 × 0.294               = 0.132
OKLCH(0.756, 0.132, 296.2°)  →  #b89efa
```

### Tones

Let t be −1 (dim), 0 (normal) or +1 (bright):

```
BASE_L = 0.85 + 0.10 × t
SAT    = 0.45 + 0.05 × t
```

Substituting into the formulas gives the whole accent system in two lines:

```
L(hue, t) = 0.30 × cusp_L + 0.595 + 0.07 × t
C(hue, t) = (0.45 + 0.05 × t) × cusp_C
```

What follows from this:

- **Tone steps are equal for every hue.** Dim to normal and normal to bright are each exactly 0.07 in L, before rounding to hex.
- **Hue differences are preserved.** The lightest and darkest hue of a tone are always 0.155 apart in L.
- **Lighter also means more of the maximum.** Bright asks for more chroma, dim for less.

### Clipping

If the requested colour is outside the gamut, C is lowered until it fits. L and h never change, so the colour keeps its brightness and identity. Among the accents this only happens in the bright tone: very light colours have little room for chroma. Red, orange, blue, violet and magenta are clipped to 61%–84% of the requested chroma; the other hues keep at least 98% of it.

### Hues

Hues come from the RGB cube, so no angle is picked by eye.

- **Six corners.** Red, yellow, green, cyan, blue and magenta take the OKLCH hue of the sRGB corners `#f00`, `#ff0`, `#0f0`, `#0ff`, `#00f` and `#f0f`. These are the colours the ANSI names mean.
- **Two midpoints.** Orange sits halfway between red and yellow. Violet sits halfway between blue and magenta, so the primary colour lies between ANSI blue and magenta.
- **Cream.** The text hue is halfway between orange and yellow.

| Hue | h |
| --- | --- |
| red | 29.2° |
| orange | 69.5° |
| yellow | 109.8° |
| green | 142.5° |
| cyan | 194.8° |
| blue | 264.1° |
| violet | 296.2° |
| magenta | 328.4° |
| text | 89.6° |

## Neutrals

Blacks have no chroma. Whites are tinted cream by the accent rule at a third of its saturation, so there is no separate number for it. Only `white_br` is clipped, to about 0.017, because it is so close to pure white. Each ramp is an anchor plus a number of steps.

```
black = 0.175 + 0.070 × k      k = 0, 1, 3, 6      C = 0
white = 0.985 − 0.040 × k      k = 0, 1, 3         C = SAT/3 × cusp_C = 0.026, h = 89.6°
white_dim = black_br lightness, with the same cream tint
```

| Name | Step | L | C | Colour |
| --- | --- | --- | --- | --- |
| `black_dim` | 0 | 0.175 | 0 | `#101010` |
| `black` | 1 | 0.245 | 0 | `#202020` |
| `black_mid` | 3 | 0.385 | 0 | `#444444` |
| `black_br` | 6 | 0.595 | 0 | `#7f7f7f` |
| `white_dim` | meets `black_br` | 0.595 | 0.026 | `#857e6d` |
| `white` | 3 | 0.865 | 0.026 | `#d9d2c0` |
| `white_mid` | 1 | 0.945 | 0.026 | `#f4ecd9` |
| `white_br` | 0 | 0.985 | 0.026 | `#fffaec` |

- **Why uneven steps:** surfaces and text tones need fine differences near their ends. Nothing needs many shades in the middle.
- **Blacks:** the gaps grow by one step each time (1, 2, 3). The step is the same 0.07 that separates the accent tones.
- **Whites:** the three text whites stay close together (gaps 1 and 2). The last step is not counted, it is wherever the white ramp meets the black one. `white_dim` and `black_br` do the same job, secondary text and hints, so they share a lightness and differ only in tint.
- **Why the whites are warm:** a hue of 89.6° lies halfway between orange and yellow, and a chroma of 0.026 is enough to read as paper rather than as a colour.

## Resulting properties

| Tone | L across hues | Contrast on background |
| --- | --- | --- |
| dim | 0.66–0.82 | 6.1–10.9 |
| normal | 0.73–0.89 | 7.9–13.6 |
| bright | 0.80–0.96 | 10.2–16.9 |

- Every accent in every tone passes 4.5:1 on the background.
- Body text (`white_mid`) is 16.2:1.
- `black_br` and `white_dim` are close on purpose (they differ only in tint). The other closest pairs are `white_mid` and `white_br`, `orange` and `red_br`, `orange` and `yellow_dim`, `blue_br` and `violet_br`, `orange_br` and `white`. Never rely on such a pair to tell two things apart: don't give `orange` and `red_br`, `orange` and `yellow_dim`, or `blue_br` and `violet_br` different meanings in the same view, and keep orange to the normal tone next to the whites. `python3 cusp_gen.py --report` lists them.

## The theme: 16 ANSI colours

Contrast is the WCAG ratio against the background, `#101010`.

| # | ANSI name | Name | Hex | Contrast |
| --- | --- | --- | --- | --- |
| 0 | black | `black` | `#202020` | 1.2 |
| 1 | red | `red` | `#fa9b8d` | 9.2 |
| 2 | green | `green` | `#9be695` | 12.8 |
| 3 | yellow | `yellow` | `#dddf95` | 13.6 |
| 4 | blue | `blue` | `#7ca5fe` | 7.9 |
| 5 | magenta | `magenta` | `#f29cee` | 9.8 |
| 6 | cyan | `cyan` | `#9ce2e1` | 13.0 |
| 7 | white | `white` | `#d9d2c0` | 12.6 |
| 8 | bright black | `black_br` | `#7f7f7f` | 4.8 |
| 9 | bright red | `red_br` | `#febcb1` | 11.8 |
| 10 | bright green | `green_br` | `#acffa5` | 15.9 |
| 11 | bright yellow | `yellow_br` | `#f4f7a3` | 16.9 |
| 12 | bright blue | `blue_br` | `#9ebefe` | 10.2 |
| 13 | bright magenta | `magenta_br` | `#ffbcfb` | 12.5 |
| 14 | bright cyan | `cyan_br` | `#acfbfa` | 16.2 |
| 15 | bright white | `white_br` | `#fffaec` | 18.2 |

| Terminal setting | Colour |
| --- | --- |
| background, cursor text | `black_dim` |
| foreground, cursor, selection text | `white_mid` |
| selection background | `black_mid` |

These three come from the extension, so a terminal theme needs them on top of the 16.

## The optional extension: 16 colours

It adds range, not special-purpose colours: a dim tone for the six ANSI hues, orange and violet in all three tones, and two more blacks and whites.

| # | Name | Hex | Contrast |
| --- | --- | --- | --- |
| 16 | `black_dim` | `#101010` | 1.0 |
| 17 | `red_dim` | `#db897d` | 7.1 |
| 18 | `green_dim` | `#8ccc86` | 10.1 |
| 19 | `yellow_dim` | `#c6c888` | 10.9 |
| 20 | `blue_dim` | `#6b90df` | 6.1 |
| 21 | `magenta_dim` | `#d58bd2` | 7.7 |
| 22 | `cyan_dim` | `#8dcac9` | 10.4 |
| 23 | `white_dim` | `#857e6d` | 4.7 |
| 24 | `black_mid` | `#444444` | 2.0 |
| 25 | `orange_dim` | `#ceaa82` | 8.8 |
| 26 | `orange` | `#e9bf91` | 11.2 |
| 27 | `orange_br` | `#fed7ab` | 14.1 |
| 28 | `violet_dim` | `#a18ada` | 6.5 |
| 29 | `violet` | `#b89efa` | 8.4 |
| 30 | `violet_br` | `#ccbafe` | 10.9 |
| 31 | `white_mid` | `#f4ecd9` | 16.2 |

The numbers are this document's own. In a terminal, 256-colour indices 16-31 belong to the standard colour cube, so don't overwrite them blindly.

## All accents

| Hue | h | dim | normal | bright |
| --- | --- | --- | --- | --- |
| red | 29.2° | `#db897d` | `#fa9b8d` | `#febcb1` |
| orange | 69.5° | `#ceaa82` | `#e9bf91` | `#fed7ab` |
| yellow | 109.8° | `#c6c888` | `#dddf95` | `#f4f7a3` |
| green | 142.5° | `#8ccc86` | `#9be695` | `#acffa5` |
| cyan | 194.8° | `#8dcac9` | `#9ce2e1` | `#acfbfa` |
| blue | 264.1° | `#6b90df` | `#7ca5fe` | `#9ebefe` |
| violet | 296.2° | `#a18ada` | `#b89efa` | `#ccbafe` |
| magenta | 328.4° | `#d58bd2` | `#f29cee` | `#ffbcfb` |

## Using the colours

| Need | Colour |
| --- | --- |
| background | `black_dim` |
| raised surface | `black` |
| selection, borders | `black_mid` |
| disabled, hints | `black_br` |
| secondary text | `white_dim` |
| body text | `white_mid` |
| strongest text | `white_br` |
| primary / pull colour | `violet`: cursor, borders, keywords, focus |
| accent | normal tone |
| emphasis | bright tone |
| de-emphasis | dim tone |

## Every number in the scheme

| Constant | Value | Raising it |
| --- | --- | --- |
| `MIX` | 0.30 | hues differ more in lightness |
| `BASE_L` | 0.85 | all accents get lighter |
| `L_STEP` | 0.10 | tones separate more in lightness (and vividness, by half as much, and the blacks too) |
| `SAT` | 0.45 | all accents get more vivid |
| `HUES` | derived | turns that colour round the wheel (override one entry to change it) |
| `BLACK_L` | 0.175 | lighter background |
| `WHITE_L` | 0.985 | lighter text |
| `WHITE_STEP` | 0.040 | text tones separate more |
| `TEXT_HUE` | derived, 89.6° | shifts the warmth from orange towards yellow |

The step pattern `STEPS` = 0, 1, 3, 6 completes the list. `SAT_STEP`, `BLACK_STEP`, the text chroma and `white_dim`'s lightness are derived from the numbers above.

## Recreating from hues

The only per-colour input is a hue angle, and by default it is derived (see Hues). To rebuild the scheme:

1. Change nothing, or override an entry of `HUES` (and `TEXT_HUE` for the whites) in `cusp_gen.py`.
2. Run `python3 cusp_gen.py --report` to see contrast and the closest colour pairs.
3. Run `python3 cusp_gen.py` to write the Ghostty theme. Add `--nvim` only when you want `cusp.lua` rewritten too.
4. Run `python3 cusp_gen.py --check` to see which hex values in this document went stale.

## Extending

- **New hue:** add its angle; it gets all three tones.
- **New neutral:** use another whole step on either ramp.
- Never hand-pick a hex value.

## Recreating it exactly

`cusp_gen.py` is the reference. These are the details needed to reproduce it without the script.

1. **sRGB transfer.** Decode a channel `v` (0 to 1) as `v/12.92` if `v ≤ 0.04045`, else `((v+0.055)/1.055)^2.4`. Encode a linear value `x` as `12.92x` if `x ≤ 0.0031308`, else `1.055x^(1/2.4) − 0.055`.
2. **Linear sRGB to OKLCH** (needed for the cusp):

   ```
   l = ∛(0.4122214708R + 0.5363325363G + 0.0514459929B)
   m = ∛(0.2119034982R + 0.6806995451G + 0.1073969566B)
   s = ∛(0.0883024619R + 0.2817188376G + 0.6299787005B)

   L = 0.2104542553l + 0.7936177850m − 0.0040720468s
   a = 1.9779984951l − 2.4285922050m + 0.4505937099s
   b = 0.0259040371l + 0.7827717662m − 0.8086757660s
   C = √(a² + b²)      h = atan2(b, a)
   ```

2a. **Derive the hues.** Take the OKLCH hue of the six sRGB corners (`#f00`, `#ff0`, `#0f0`, `#0ff`, `#00f`, `#f0f`). Orange is halfway between red and yellow, violet halfway between blue and magenta, and the text hue halfway between orange and yellow. A midpoint of angles `a` and `b` is `a + ((b − a + 180) mod 360 − 180) / 2`.
3. **Find the cusp.** Among colours with one channel at 1, one at 0 and the third free, take the one whose hue is `h`. Bisect the free channel.
4. **Apply the rule** to get L and C. For the whites, C is `SAT/3 × cusp_C` at the cream hue, and `white_dim` takes the lightness of `black_br`.
5. **OKLCH to linear sRGB.** With `a = C·cos h` and `b = C·sin h`:

   ```
   l = (L + 0.3963377774a + 0.2158037573b)³
   m = (L − 0.1055613458a − 0.0638541728b)³
   s = (L − 0.0894841775a − 1.2914855480b)³

   R =  4.0767416621l − 3.3077115913m + 0.2309699292s
   G = −1.2684380046l + 2.6097574011m − 0.3413193965s
   B = −0.0041960863l − 0.7034186147m + 1.7076147010s
   ```

6. **Clip.** While any of R, G, B falls outside [−0.000001, 1.000001], subtract 0.002 from C and convert again.
7. **Write the hex.** Encode, clamp to [0, 1], multiply by 255 and round.

Run `python3 cusp_gen.py --check` to verify the hex values in this document.

## Appendix

### Cusps and formula values

Before clipping.

| Hue | cusp L | cusp C | dim L / C | normal L / C | bright L / C |
| --- | --- | --- | --- | --- | --- |
| red | 0.628 | 0.258 | 0.713 / 0.103 | 0.783 / 0.116 | 0.853 / 0.129 |
| orange | 0.789 | 0.171 | 0.762 / 0.069 | 0.832 / 0.077 | 0.902 / 0.086 |
| yellow | 0.968 | 0.211 | 0.815 / 0.084 | 0.885 / 0.095 | 0.955 / 0.106 |
| green | 0.866 | 0.295 | 0.785 / 0.118 | 0.855 / 0.133 | 0.925 / 0.147 |
| cyan | 0.905 | 0.155 | 0.797 / 0.062 | 0.867 / 0.070 | 0.937 / 0.077 |
| blue | 0.452 | 0.313 | 0.661 / 0.125 | 0.731 / 0.141 | 0.801 / 0.157 |
| violet | 0.538 | 0.294 | 0.686 / 0.117 | 0.756 / 0.132 | 0.826 / 0.147 |
| magenta | 0.702 | 0.322 | 0.736 / 0.129 | 0.806 / 0.145 | 0.876 / 0.161 |

### Measured from the final hex

| Name | L | C |
| --- | --- | --- |
| `black` | 0.244 | 0.000 |
| `red` | 0.783 | 0.116 |
| `green` | 0.856 | 0.133 |
| `yellow` | 0.885 | 0.095 |
| `blue` | 0.730 | 0.137 |
| `magenta` | 0.805 | 0.145 |
| `cyan` | 0.866 | 0.070 |
| `white` | 0.864 | 0.026 |
| `black_br` | 0.596 | 0.000 |
| `red_br` | 0.853 | 0.078 |
| `green_br` | 0.925 | 0.144 |
| `yellow_br` | 0.955 | 0.105 |
| `blue_br` | 0.802 | 0.098 |
| `magenta_br` | 0.876 | 0.111 |
| `cyan_br` | 0.937 | 0.077 |
| `white_br` | 0.985 | 0.019 |
| `black_dim` | 0.173 | 0.000 |
| `red_dim` | 0.712 | 0.103 |
| `green_dim` | 0.784 | 0.117 |
| `yellow_dim` | 0.816 | 0.084 |
| `blue_dim` | 0.660 | 0.125 |
| `magenta_dim` | 0.735 | 0.129 |
| `cyan_dim` | 0.797 | 0.062 |
| `white_dim` | 0.594 | 0.026 |
| `black_mid` | 0.387 | 0.000 |
| `orange_dim` | 0.760 | 0.068 |
| `orange` | 0.831 | 0.077 |
| `orange_br` | 0.902 | 0.072 |
| `violet_dim` | 0.685 | 0.117 |
| `violet` | 0.757 | 0.132 |
| `violet_br` | 0.827 | 0.096 |
| `white_mid` | 0.944 | 0.027 |
