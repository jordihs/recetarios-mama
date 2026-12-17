# Design

## Context

`RecipeListSection` builds its header as a `Row`: the "Recetas" title, an `ActionChip` "Añadir receta", a `Spacer`, then (when there are recipes) a `Switch` and the "Solo títulos" label. A `Row` can't shrink its children, so on a narrow screen (the CI emulator, and the owner's phone) it overflows by 63 px.

## Goals / Non-Goals

- Goal: no overflow at phone widths (360 logical px and below, down to 320).
- Non-goal: changing the controls themselves (no menu, no shorter labels).

## Decisions

### 1. A `Wrap` of two groups
The header becomes a `Wrap` with `alignment: WrapAlignment.spaceBetween`, `crossAxisAlignment: WrapCrossAlignment.center`, and two children:
- the title and the chip, themselves in a `Wrap`, so they also move apart rather than overflow if even they don't fit (the widget-test font is wide enough for that at 360 px);
- the switch and its label in a `Row(mainAxisSize: MainAxisSize.min)` (only when there are recipes).

On a wide screen both groups share one line and `spaceBetween` pushes the switch to the right, as the `Spacer` did. When they don't fit, the switch group moves to a second line, at its start.

*Alternatives:*
- Shrink the label with `Flexible` and an ellipsis: "Solo títulos" would become unreadable on small phones.
- Move the switch into a menu: more change than the bug needs.

## Risks / Trade-offs

- [On a very narrow screen even the first group could be too wide] → The title and chip together are about 200 px, well under 320 px.
