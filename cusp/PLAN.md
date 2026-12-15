# cusp: the plan

Written 2026-12-15. This replaces `old/cusp-plan.md`. Your live theme has not changed.

## The idea

**Treat colours like paint.** Start with a few tubes of pure colour, and make every other colour by
stirring one paint into another. There is only one instruction in the whole scheme:

> mix X% of this paint into that paint

That is the "SVG" of cusp: the recipe is the theme, and the hex codes are only what comes out of it.

## What was wrong before

The colours were fine, the explanation was not. To follow the old rules you had to know about OKLCH,
gamuts, cusps, clipping and weighted averages. The doc was 426 lines long. It made 32 colours, and
many of them (all 8 dim ones, for example) were never used. Neovim had its own older copy, typed in by hand.

## The recipe

### The tubes

The 8 pure colours every screen has. Nobody picked them, and they are also the 8 ANSI colour names.

| black | red | green | yellow | blue | magenta | cyan | white |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `#000000` | `#ff0000` | `#00ff00` | `#ffff00` | `#0000ff` | `#ff00ff` | `#00ffff` | `#ffffff` |

Two more tubes are mixed half and half, the way you would at school:

- orange = red + yellow
- violet = blue + magenta

### Rule 1: greys are cream stirred into ink

First mix the two base paints:

- **ink** (the background) = black + 17.5% white
- **cream** = white + 15% yellow-orange (yellow-orange is half orange, half yellow)

Then stir cream into ink:

| Cream | Name | Job |
| --- | --- | --- |
| 0% | ink | background |
| 10% | surface | cursor line, status bar |
| 25% | black | selection, borders |
| 60% | grey | comments, hints |
| 90% | white | quieter text |
| 95% | text | normal text |
| 100% | cream | strongest text |

### Rule 2: colours are half tube, half white

- **normal** = half tube + half `white` (the 90% one above)
- **bright** = the normal colour + 40% cream

The same two lines apply to every colour, with no exceptions.

### Rule 3: tinted backgrounds are ink with a little tube

- **a line** = ink + 15% tube (added, removed or changed line)
- **a word** = ink + 25% tube (the exact word that changed)

That is the complete scheme.

### Make one yourself

Red is the red tube stirred half and half into white:

```css
color-mix(in oklab, #ff0000 50%, #e3decd)   /* = #fb9179 */
```

Every browser can do this. "oklab" only names the way of mixing: it blends the way your eye expects,
so the mixes do not turn muddy. You don't need to know more than that. Firefox gives exactly the same hex
as `recipe.py` for all 29 mixes I compared.

## What the theme contains

25 colours instead of 32. A colour only gets in if it has a job.

**Part 1: the 16 ANSI colours.** This part works alone, for any terminal.

| # | Name | Today | New | | # | Name | Today | New |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | black | `#444444` | `#42413d` | | 8 | grey | `#7f7f7f` | `#959287` |
| 1 | red | `#fa9b8d` | `#fb9179` | | 9 | bright red | `#febcb1` | `#ffbca4` |
| 2 | green | `#9be695` | `#a1f18c` | | 10 | bright green | `#acffa5` | `#c9f5b1` |
| 3 | yellow | `#dddf95` | `#f0f091` | | 11 | bright yellow | `#f4f7a3` | `#f6f4b5` |
| 4 | blue | `#7ca5fe` | `#6794f0` | | 12 | bright blue | `#9ebefe` | `#a2beef` |
| 5 | magenta | `#f29cee` | `#f797ea` | | 13 | bright magenta | `#ffbcfb` | `#fcc0e9` |
| 6 | cyan | `#9ce2e1` | `#a4f0e6` | | 14 | bright cyan | `#acfbfa` | `#cbf4e6` |
| 7 | white | `#d9d2c0` | `#e3decd` | | 15 | cream | `#fffaec` | `#fff9e5` |

"Today" is the `cusp-preview` theme you are running, with the lighter ANSI black.

**Part 2: the extra 9**, for Neovim and other apps. The terminal only borrows `ink` and `text`.

| Name | Today | New | Job |
| --- | --- | --- | --- |
| ink | `#101010` | `#101010` | background |
| surface | `#202020` | `#232221` | cursor line, status bar |
| text | `#f4ecd9` | `#f1ecd9` | normal text |
| orange | `#e9bf91` | `#f3c184` | parameters |
| violet | `#b89efa` | `#b598ed` | the pull colour: focus, constants, numbers |
| tint_red | `#301c1e` | `#301815` | removed line |
| tint_green | `#1c2a19` | `#1b2e19` | added line |
| tint_yellow | `#2a2819` | `#2d2d1b` | changed line |
| tint_yellow_strong | `#46421f` | `#424320` | changed word |

The four tints were typed in by hand until now. Rule 3 lands almost exactly on them.

## How it meets your goals

| Goal | How |
| --- | --- |
| 1. Simple, minimal, vintage | One instruction, three rules, 25 colours. The bright colours turn creamy instead of neon. |
| 2. Accessible | Coloured text is at least 6.4:1 on the background, and comments are at least 5:1, even on the cursor line (4.5 is the minimum). The closest two main colours are further apart than today. |
| 3. Creamy, like paint | Cream is stirred into everything except the background and the tints. |
| 4. Analog | Mixing paint *is* the method. |
| 5. ANSI plus an extra part | Part 1 and part 2 above. |
| 6. Rules, not picked colours | The only inputs are the 8 pure screen colours and 9 different percentages. |
| 7. Easy to understand | No colour theory needed. |

## What you give up

- **Violet and blue glow a little less.** Violet loses about 7% of its colour strength. Blue keeps its strength but gets darker. Red, orange, yellow, green, cyan and magenta get stronger.
- **Bright green, yellow and cyan are paler.** Less neon, more pastel.
- **Bright yellow and bright cyan sit closer to their normal versions** than today. Don't use normal against bright as the only signal.
- **Some pairs stay hard to tell apart for colour-blind people:** yellow and green, orange and green. Red and green improve clearly, but always add a sign as well, like the `+` and `-` in a diff.

## How it is built

```
cusp/
  README.md     the rules above, about one page       (step 4)
  recipe.py     the recipe, and the only place colours are defined
    ├─ writes → ghostty/.config/ghostty/themes/cusp   (step 2)
    └─ writes → nvim/.config/nvim/lua/cusp.lua        (step 3)
```

- The generated files stay where Ghostty and Neovim look for them. Nobody edits those by hand.
- `recipe.py` stops with an error if a change makes text too hard to read.
- Don't run `stow` on the `cusp` folder. It is a workshop, not a config.

## Steps

- [x] **0. Folder and recipe.** Old files are in `cusp/old/`, and `recipe.py` works.
- [ ] **1. You look at it.** Nothing else happens before you say yes.
  - `compare.png` shows today and new side by side.
  - `python3 cusp/recipe.py` shows every colour in your terminal.
  - `python3 cusp/recipe.py --preview` prints the command that opens a Ghostty window with the new theme.
- [ ] **2. Ghostty.** `recipe.py` writes the real theme, `config.ghostty` goes back to `theme = cusp`, and both preview files go.
- [ ] **3. Neovim, only when you say so.** `recipe.py` writes `lua/cusp.lua`, and `themes.lua` reads it instead of its 46 typed-in colours. Catppuccin stays as the engine, and keywords, strings and so on keep their colours. The catppuccin names map like this:

  | cusp | replaces |
  | --- | --- |
  | ink | base, crust |
  | surface | mantle, surface0 |
  | black | surface1, surface2, overlay0 |
  | grey | overlay1, overlay2 |
  | white | subtext0, subtext1 |
  | orange | peach, rosewater, flamingo |
  | cyan / bright cyan | teal, sapphire / sky |
  | violet | mauve, lavender |
  | magenta | pink |
  | bright red | maroon |
  | same name | text, red, yellow, green, blue |

- [ ] **4. Clean up.** Turn this plan into a one-page `README.md`, then delete `old/`, `PLAN.md` and `compare.png`.

## If you don't like the preview

Change one number in `recipe.py` and look again. Never change a single colour by hand.

| You think | Change |
| --- | --- |
| colours too strong or too pale | the 50 in rule 2 (more = stronger) |
| bright colours too pale | the 40 in rule 2 (less = stronger) |
| whites too yellow | the 15 in cream (less = whiter) |
| background too dark | the 17.5 in ink (more = lighter) |

## Not planned

A light version, themes for other apps, our own Neovim engine, and dim colours. Any of them can be added later with the same three rules.
