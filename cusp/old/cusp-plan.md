# cusp: goals and improvement plan

Written 2026-12-14. Nothing here has been applied yet. **Neovim is not regenerated until you say so.**

## Status (2026-12-14)

- **Done:** Phase 0 tidy; hues derived from the RGB cube; neutrals tied to the accent rule (`TEXT_C`, `SAT_STEP`, `BLACK_STEP` and `white_dim` are derived); `cusp.md` states three rules and seven numbers; Ghostty uses `cusp`.
- **Dropped:** widening `MIX`, the mirrored neutral ramp (whites looked grey and dead), and tying `BASE_L` to the ANSI white.
- **Open:** ANSI black visibility, a violet cursor, and Neovim (do not regenerate until asked).

## Goals

| # | Goal | Where it stands |
| --- | --- | --- |
| 1 | Simple and minimalistic | 12 constants plus two step patterns. Acceptable, but see Phase 3. |
| 2 | Recreatable from one input per colour | Already true for accents (one hue angle each). Neutrals need `BLACK_L` and `TEXT_HUE`. |
| 3 | Accessible | Every accent is at least 6.5:1. Two close colour pairs and ANSI black are weak (see Tips). |
| 4 | Legible and glanceable | Text is excellent. Accent hues are separated mostly by hue alone, so they are harder to tell apart at a glance. |
| 5 | ANSI parity plus an extension | Met. 16 ANSI colours form the theme, and 16 more are optional. |
| 6 | Lively | Met. Keep the cusp-relative chroma rule `C = SAT x cusp_C`. |
| 7 | Works in OKLCH | Met. |
| 8 | Contrast stays where it is | Treat as a guard: no accent below today's 6.5:1 (dim violet). |
| 9 | Violet is the primary "pull" colour | Not yet. Violet is only an extension colour. |

## Decisions already made

- **Pull colour means usage.** UI chrome leans on violet: cursor, borders and keywords. Violet's own values stay the same.
- **Violet stays out of the ANSI 16.** ANSI keeps the standard six hues, and violet lives in the extension.
- **Neutrals stay cream-on-grey.** They do not get a violet tint.
- **Any change to colour values is previewed in the real Ghostty first.** Every colour step below follows that rule, because of the earlier "dead and trashy" result.

## Plan

### Phase 0: tidy, no visual change
1. Make `cusp` the only theme file. Use the generated output and delete `cusp-preview` and `cusp-step2` once their preview is finished.
2. Set `theme = cusp` in `config.ghostty` again.
3. Make Neovim opt-in in the generator. At the moment `python3 cusp_gen.py` always writes Neovim, so it needs a `--nvim` flag and a Ghostty-only default.
4. Delete `colors.txt`. It is a stale scratch file that now disagrees with `cusp.md`.

### Phase 1: colour changes, one at a time, each previewed in Ghostty
1. **Separate yellow from white.** Move `yellow` from 100° towards 105 to 110°, or `TEXT_HUE` from 85° towards 75°. Add a `--report` flag to the generator that prints the smallest OKLab distance between any two neighbouring colours and each colour's contrast. That way the fix can be measured.
2. **Widen the lightness spread.** Raise `MIX` from 0.30 towards 0.40, so violet, blue and red sit darker and yellow, green and cyan sit lighter. The aim is that you can tell hues apart by lightness as well as hue. Guard: nothing may drop below 6.5:1.
3. **Make ANSI black visible.** `#1e1e1e` on `#101010` is 1.1:1. Use `black_mid` (1.7:1) for ANSI 0. At the same time, move `selection-background` to `black_mid`, as `cusp.md` already specifies.
4. **Put violet to work.** Try `cursor-color = violet` in Ghostty. Violet is also the colour for borders and keywords once Neovim is regenerated.

Each step is a throwaway preview theme. Only the ones you approve go into the generator.

### Phase 2: docs
1. Add this goals table to `cusp.md`.
2. Add a "primary colour" row to "Using the colours".
3. Add a short "Recreate from hues" quick-start.
4. Update every number that changed, then run `python3 cusp_gen.py --check`.

### Phase 3: simplicity pass, optional
Look for constants that can be merged, and cut any that don't earn their place. Candidates are `L_STEP` with `SAT_STEP`, and the separate step patterns for the two neutral ramps. This is the last step, and nothing is cut without your approval.

## Tips to reach 9+

1. **Widen the lightness spread globally, not per hue.** A per-hue MIX would break goal 2 (one input per colour).
2. **Pull yellow and white apart.** They share lightness (0.867 and 0.865) and sit only 15° apart in hue, so only chroma separates them.
3. **Keep one canonical theme file.** Regenerate everything else from `cusp_gen.py` so nothing drifts.
4. **Fix the weak neutrals.** Make ANSI black visible and make the selection background clearly visible.
5. **Report separation numerically.** A `--report` in the generator turns "looks close" into a number.

## Not in scope
- Regenerating or editing the Neovim theme. Its palette and the generator will diverge until you ask for that.
- Changing the cusp-relative chroma rule.
