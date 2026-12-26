#!/usr/bin/env python3
"""Appends 20 brand-new complex CHROMA FLOW v3.0 levels (Lv 31-50) to
assets/levels/levels.json featuring:
  - World 7 (31-35): Fragile Glass (one-use tiles) & Golden Key Valves
  - World 8 (36-40): Color Filter Gates & Swapper Auto-Flip Triggers
  - World 9 (41-45): Complex Multi-Mechanic Labyrinths (Paint+Portal+Key+Glass)
  - World 10 (46-50): Endgame Mastery (All mechanics combined!)
"""

import json
import os


def cell(x, y, ctype, d="right", allowed=None, cid=None, paint=None,
         portal=None, portal_out=False, alt=None):
    obj = {"x": x, "y": y, "type": ctype, "dir": d}
    if allowed:
        obj["allowedDirs"] = allowed
    if cid:
        obj["containerId"] = cid
    if paint:
        obj["paintColor"] = paint
    if portal:
        obj["portalId"] = portal
    if portal_out:
        obj["isPortalOut"] = True
    if alt:
        obj["altDir"] = alt
    return obj


def ball(bid, color, x, y, frozen_by=None):
    obj = {"id": bid, "color": color, "x": x, "y": y}
    if frozen_by:
        obj["frozenByColor"] = frozen_by
    return obj


def bin_(cid, color, cap, locked_by=None):
    obj = {"id": cid, "color": color, "capacity": cap}
    if locked_by:
        obj["lockedByColor"] = locked_by
    return obj


def make_level(lvl_id, title, diff, cols, rows, cells, balls, containers,
               target=7, margin=2, tutorial=None, badge=None):
    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": cols,
        "rows": rows,
        "targetMoves": target,
        "twoStarMargin": margin,
        "cells": cells,
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def arch_key_glass(lvl_id, title, diff, ball_colors, bins,
                   use_fragile=True, init_sw=("right", "down"),
                   paint_left=None, badge="Key & Glass", tutorial=None):
    """5x6 Golden Key + Fragile Glass puzzle!
    Top feed enters SW1 (2,1):
      - LEFT -> Key Tile (1,1) [unlocks ALL locked bins!] -> (0,1) -> (0,2)
                (optional painter) -> (0,3) -> (1,3) -> (2,3)
      - RIGHT -> (3,1) FRAGILE GLASS (breaks after 1 ball!) -> (4,1) -> bin_0 (4,2)
      - DOWN -> (2,2) BUFFER -> (2,3) SW2 -> LEFT bin_1 / DOWN bin_2 / RIGHT bin_3
    """
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(3, 0, "conveyor", "left"),
        cell(4, 0, "spawn", "left"),
        cell(2, 1, "switch", init_sw[0], ["left", "down", "right"]),
        # Left Key detour
        cell(1, 1, "keyTile", "left"),
        cell(0, 1, "painter" if paint_left else "conveyor", "down", paint=paint_left),
        cell(0, 2, "conveyor", "down"),
        cell(0, 3, "conveyor", "right"),
        cell(1, 3, "conveyor", "right"),
        # Right Fragile shortcut -> bin_0
        cell(3, 1, "fragile" if use_fragile else "conveyor", "right"),
        cell(4, 1, "conveyor", "down"),
        cell(4, 2, "exit", "down", cid=bins[0][0]),
        # Center Buffer -> SW2
        cell(2, 2, "buffer", "down"),
        cell(2, 3, "switch", init_sw[1],
             ["down", "right"] if len(bins) == 3 else ["down", "right"]),
        cell(2, 4, "conveyor", "down"),
        cell(2, 5, "exit", "down", cid=bins[1][0]),
        cell(3, 3, "conveyor", "right"),
        cell(4, 3, "exit", "right", cid=bins[2][0]),
    ]
    if len(bins) >= 4:
        cells = [c for c in cells if not (c["x"] == 3 and c["y"] == 3)]
        cells.append(cell(3, 3, "switch", "right", ["right", "down"]))
        cells.append(cell(3, 4, "exit", "down", cid=bins[3][0]))

    slots = [(2, 0), (1, 0), (0, 0), (3, 0), (4, 0)]
    balls = [ball(i + 1, c, slots[i][0], slots[i][1]) for i, c in enumerate(ball_colors)]
    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 6, cells, balls, containers,
                      target=8, tutorial=tutorial, badge=badge)


def arch_filter_swapper(lvl_id, title, diff, ball_colors, filter_color, bins,
                        use_swapper=False, init_sw=("left", "right"),
                        paint_alt=None, badge="Color Filter", tutorial=None):
    """5x6 Color Filter + Swapper Chain-Reaction puzzle!
    Top feed drops onto FILTER GATE (2,1):
      - Matches `filter_color` (or rainbow) -> goes STRAIGHT DOWN -> (2,2) -> SW2!
      - Other colors -> AUTOMATICALLY divert LEFT to (1,1) -> (optional swapper!)
                        -> (0,1) -> (0,2) -> (1,2) -> (2,2) OR bin_0!
    """
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(3, 0, "conveyor", "left"),
        cell(4, 0, "spawn", "left"),
        # Automatic Color Filter Gate at (2,1)
        cell(2, 1, "filter", "down", paint=filter_color, alt="left"),
        # Side detour for NON-matching colors
        cell(1, 1, "swapper" if use_swapper else "conveyor", "left"),
        cell(0, 1, "painter" if paint_alt else "conveyor", "down", paint=paint_alt),
        cell(0, 2, "buffer", "down"),
        cell(0, 3, "switch", init_sw[0], ["down", "right"]),
        cell(0, 4, "exit", "down", cid=bins[0][0]),
        cell(1, 3, "conveyor", "right"),
        # Center matching stream
        cell(2, 2, "conveyor", "down"),
        cell(2, 3, "switch", init_sw[1], ["down", "right"]),
        cell(2, 4, "conveyor", "down"),
        cell(2, 5, "exit", "down", cid=bins[1][0]),
        cell(3, 3, "switch", "right", ["right", "down"]) if len(bins) >= 4 else cell(3, 3, "conveyor", "right"),
        cell(4, 3, "exit", "right", cid=bins[2][0]),
    ]
    if len(bins) >= 4:
        cells.append(cell(3, 4, "exit", "down", cid=bins[3][0]))

    slots = [(2, 0), (1, 0), (0, 0), (3, 0), (4, 0)]
    balls = [ball(i + 1, c, slots[i][0], slots[i][1]) for i, c in enumerate(ball_colors)]
    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 6, cells, balls, containers,
                      target=8, tutorial=tutorial, badge=badge)


def arch_labyrinth_5x7(lvl_id, title, diff, ball_colors, bins,
                       filter_color, paint_left, paint_right,
                       freeze_pair=None, rainbow_idx=None,
                       use_key=True, use_fragile=True, use_swapper=False,
                       badge="Labyrinth", tutorial=None):
    """5x7 FULL-SCALE LABYRINTH combining almost every mechanic in CHROMA FLOW!"""
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(3, 0, "conveyor", "left"),
        cell(4, 0, "spawn", "left"),
        # Upper filter splits matching straight down vs others left
        cell(2, 1, "filter", "down", paint=filter_color, alt="left"),
        # Left wing: Key -> Buffer -> SW_L (down paints left into bin_0; right joins center!)
        cell(1, 1, "keyTile" if use_key else "conveyor", "left"),
        cell(0, 1, "buffer", "down"),
        cell(0, 2, "switch", "down", ["down", "right"]),
        cell(0, 3, "painter", "down", paint=paint_left),
        cell(0, 4, "exit", "down", cid=bins[0][0]),
        cell(1, 2, "conveyor", "right"),
        # Center spine: Conv -> SW_C -> Portal IN / Right / Down
        cell(2, 2, "conveyor", "down"),
        cell(2, 3, "switch", "down", ["down", "right"]),
        # Right wing: Paint Right -> Portal IN -> warps to (4,4)
        cell(3, 3, "painter", "right", paint=paint_right),
        cell(4, 3, "portal", "down", portal="Z"),
        # Lower portal island
        cell(4, 4, "portal", "down", portal="Z", portal_out=True),
        cell(4, 5, "switch", "left", ["left", "down"]),
        cell(4, 6, "exit", "down", cid=bins[1][0]),
        cell(3, 5, "exit", "left", cid=bins[2][0]),
        # Center lower exit (single-ball fragile glass shortcut!)
        cell(2, 4, "swapper" if use_swapper else "conveyor", "down"),
        cell(2, 5, "fragile" if use_fragile else "conveyor", "down"),
        cell(2, 6, "exit", "down", cid=bins[3][0]),
    ]
    slots = [(2, 0), (1, 0), (0, 0), (3, 0), (4, 0)]
    balls = []
    for i, c in enumerate(ball_colors):
        bcol = "rainbow" if (rainbow_idx is not None and i == rainbow_idx) else c
        fb = freeze_pair[1] if (freeze_pair is not None and i == freeze_pair[0]) else None
        balls.append(ball(i + 1, bcol, slots[i][0], slots[i][1], frozen_by=fb))
    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 7, cells, balls, containers,
                      target=10, tutorial=tutorial, badge=badge)


def main():
    path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "assets", "levels", "levels.json"
    )
    data = json.load(open(path, "r", encoding="utf-8"))
    base_30 = [l for l in data["levels"] if l["id"] <= 30]
    new_levels = []

    # ===== WORLD 7: GLASS & KEYS (Lv 31-35) =====
    new_levels.append(arch_key_glass(
        31, "Golden Key", "hard",
        ["coral", "blue", "yellow"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, "coral"), ("bin_2", "yellow", 1, "coral")],
        use_fragile=False,
        badge="Golden Key",
        tutorial="Send a ball left through the Golden Key to unlock ALL locked bins!",
    ))
    new_levels.append(arch_key_glass(
        32, "Cracked Glass", "hard",
        ["coral", "blue", "yellow"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None), ("bin_2", "yellow", 1, "blue")],
        use_fragile=True,
        badge="Fragile Tile",
        tutorial="Cracked Glass breaks after 1 ball crosses it — use it wisely!",
    ))
    new_levels.append(arch_key_glass(
        33, "One-Shot Key", "hard",
        ["mint", "coral", "purple", "yellow"],
        [("bin_0", "mint", 1, None), ("bin_1", "coral", 1, "mint"),
         ("bin_2", "purple", 1, "coral"), ("bin_3", "yellow", 1, None)],
        use_fragile=True,
        badge="Key + Glass",
    ))
    new_levels.append(arch_key_glass(
        34, "Painted Key", "expert",
        ["coral", "coral", "blue", "yellow"],
        [("bin_0", "coral", 1, None), ("bin_1", "mint", 1, "coral"),
         ("bin_2", "blue", 1, "mint"), ("bin_3", "yellow", 1, None)],
        use_fragile=True,
        paint_left="mint",
        badge="Key + Paint",
    ))
    new_levels.append(arch_key_glass(
        35, "Vault Breaker", "expert",
        ["blue", "blue", "blue", "coral", "coral"],
        [("bin_0", "coral", 1, None), ("bin_1", "purple", 2, "coral"),
         ("bin_2", "blue", 1, "purple"), ("bin_3", "coral", 1, None)],
        use_fragile=True,
        paint_left="purple",
        badge="Milestone",
    ))

    # ===== WORLD 8: FILTER & SWAPPER (Lv 36-40) =====
    new_levels.append(arch_filter_swapper(
        36, "Auto Filter", "hard",
        ["coral", "blue", "yellow"],
        "blue",
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None), ("bin_2", "yellow", 1, None)],
        use_swapper=False,
        badge="Color Filter",
        tutorial="Filter Gate sends Blue straight down and diverts all others left!",
    ))
    new_levels.append(arch_filter_swapper(
        37, "Chain Flip", "hard",
        ["coral", "blue", "mint", "yellow"],
        "mint",
        [("bin_0", "coral", 1, None), ("bin_1", "mint", 1, None),
         ("bin_2", "blue", 1, None), ("bin_3", "yellow", 1, None)],
        use_swapper=True,
        badge="Swapper!",
        tutorial="Swapper Gate flips EVERY switch on the board when crossed!",
    ))
    new_levels.append(arch_filter_swapper(
        38, "Filter Dip", "expert",
        ["coral", "coral", "blue", "blue"],
        "blue",
        [("bin_0", "purple", 2, None), ("bin_1", "blue", 1, None), ("bin_2", "blue", 1, None)],
        use_swapper=True,
        paint_alt="purple",
        badge="Filter + Paint",
    ))
    new_levels.append(arch_filter_swapper(
        39, "Flip Vault", "expert",
        ["yellow", "mint", "yellow", "coral", "blue"],
        "yellow",
        [("bin_0", "coral", 1, "yellow"), ("bin_1", "yellow", 2, None),
         ("bin_2", "mint", 1, None), ("bin_3", "blue", 1, "mint")],
        use_swapper=True,
        badge="Swap + Lock",
    ))
    new_levels.append(arch_filter_swapper(
        40, "Prism Flip", "expert",
        ["coral", "coral", "mint", "coral", "coral"],
        "mint",
        [("bin_0", "purple", 2, None), ("bin_1", "mint", 1, None),
         ("bin_2", "purple", 1, "mint"), ("bin_3", "purple", 1, None)],
        use_swapper=True,
        paint_alt="purple",
        badge="Milestone",
    ))

    # ===== WORLD 9: LABYRINTH 5x7 (Lv 41-45) =====
    new_levels.append(arch_labyrinth_5x7(
        41, "Twin Wing", "expert",
        ["coral", "blue", "yellow", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "purple", 1, None), ("bin_3", "blue", 1, None)],
        filter_color="blue", paint_left="coral", paint_right="purple",
        use_key=True, use_fragile=False, use_swapper=False,
        badge="Labyrinth",
        tutorial="5×7 Labyrinth! Use the Filter, Key, Paint Gates, and Portal together!",
    ))
    new_levels.append(arch_labyrinth_5x7(
        42, "Glass Maze", "expert",
        ["yellow", "blue", "coral", "blue"],
        [("bin_0", "mint", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "purple", 1, "mint"), ("bin_3", "blue", 1, None)],
        filter_color="blue", paint_left="mint", paint_right="purple",
        use_key=True, use_fragile=True, use_swapper=False,
        badge="Labyrinth",
    ))
    new_levels.append(arch_labyrinth_5x7(
        43, "Flip Maze", "expert",
        ["coral", "coral", "blue", "coral"],
        [("bin_0", "yellow", 1, None), ("bin_1", "mint", 1, None),
         ("bin_2", "mint", 1, "yellow"), ("bin_3", "blue", 1, None)],
        filter_color="blue", paint_left="yellow", paint_right="mint",
        use_key=True, use_fragile=True, use_swapper=True,
        badge="Labyrinth",
    ))
    new_levels.append(arch_labyrinth_5x7(
        44, "Frost Core", "expert",
        ["mint", "blue", "yellow", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "purple", 1, "coral"), ("bin_3", "mint", 1, None)],
        filter_color="mint", paint_left="coral", paint_right="purple",
        rainbow_idx=3,
        use_key=True, use_fragile=True, use_swapper=True,
        badge="Frozen Maze",
    ))
    new_levels.append(arch_labyrinth_5x7(
        45, "Chroma Tower", "expert",
        ["yellow", "yellow", "blue", "yellow", "blue"],
        [("bin_0", "coral", 2, None), ("bin_1", "mint", 1, "coral"),
         ("bin_2", "mint", 1, None), ("bin_3", "blue", 1, "mint")],
        filter_color="blue", paint_left="coral", paint_right="mint",
        rainbow_idx=4,
        use_key=True, use_fragile=True, use_swapper=True,
        badge="Milestone",
    ))

    # ===== WORLD 10: IMPOSSIBLE CHROMA (Lv 46-50) =====
    new_levels.append(arch_labyrinth_5x7(
        46, "Chaos Gate", "expert",
        ["coral", "mint", "coral", "mint", "coral"],
        [("bin_0", "blue", 2, None), ("bin_1", "yellow", 1, "blue"),
         ("bin_2", "yellow", 1, None), ("bin_3", "mint", 1, "yellow")],
        filter_color="mint", paint_left="blue", paint_right="yellow",
        use_key=True, use_fragile=True, use_swapper=True,
        badge="IMPOSSIBLE",
    ))
    new_levels.append(arch_labyrinth_5x7(
        47, "Deep Frost", "expert",
        ["blue", "yellow", "blue", "yellow", "blue"],
        [("bin_0", "purple", 2, None), ("bin_1", "coral", 1, "purple"),
         ("bin_2", "coral", 1, None), ("bin_3", "yellow", 1, "coral")],
        filter_color="yellow", paint_left="purple", paint_right="coral",
        freeze_pair=(2, "purple"),
        use_key=True, use_fragile=True, use_swapper=True,
        badge="IMPOSSIBLE",
    ))
    new_levels.append(arch_labyrinth_5x7(
        48, "Prism Storm", "expert",
        ["coral", "purple", "coral", "purple", "coral"],
        [("bin_0", "mint", 2, None), ("bin_1", "yellow", 1, "mint"),
         ("bin_2", "yellow", 1, None), ("bin_3", "purple", 1, "yellow")],
        filter_color="purple", paint_left="mint", paint_right="yellow",
        rainbow_idx=4,
        use_key=True, use_fragile=True, use_swapper=True,
        badge="IMPOSSIBLE",
    ))
    new_levels.append(arch_labyrinth_5x7(
        49, "Omega Lock", "expert",
        ["yellow", "coral", "yellow", "coral", "yellow"],
        [("bin_0", "blue", 2, None), ("bin_1", "mint", 1, "blue"),
         ("bin_2", "mint", 1, None), ("bin_3", "coral", 1, "mint")],
        filter_color="coral", paint_left="blue", paint_right="mint",
        freeze_pair=(3, "blue"), rainbow_idx=4,
        use_key=True, use_fragile=True, use_swapper=True,
        badge="IMPOSSIBLE",
    ))
    new_levels.append(arch_labyrinth_5x7(
        50, "Crown Finale", "expert",
        ["coral", "blue", "coral", "blue", "coral"],
        [("bin_0", "purple", 2, None), ("bin_1", "mint", 1, "purple"),
         ("bin_2", "mint", 1, None), ("bin_3", "blue", 1, "mint")],
        filter_color="blue", paint_left="purple", paint_right="mint",
        freeze_pair=(3, "purple"), rainbow_idx=4,
        use_key=True, use_fragile=True, use_swapper=True,
        badge="FINAL BOSS",
        tutorial="Every mechanic at once. Good luck, Master!",
    ))

    all_levels = base_30 + new_levels
    with open(path, "w", encoding="utf-8") as f:
        json.dump({"version": 3, "levels": all_levels}, f, indent=2)
    print(f"Wrote {len(all_levels)} total levels ({len(new_levels)} new v3.0 levels) to {path}")


if __name__ == "__main__":
    main()
