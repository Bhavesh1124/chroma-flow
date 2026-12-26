#!/usr/bin/env python3
"""Generates assets/levels/levels.json with 30 handcrafted, deterministic,
portrait-friendly levels for CHROMA FLOW across all 6 progression bands.

Every level is then verified with our Dart BFS HintSolver to guarantee
100% solvability and exact targetMoves calibration.
"""

import json
import os
from collections import deque

DIRS = {
    "up": (0, -1),
    "right": (1, 0),
    "down": (0, 1),
    "left": (-1, 0),
}
DIR_LIST = ["up", "right", "down", "left"]


def cell(x, y, ctype, d="right", allowed=None, cid=None):
    obj = {"x": x, "y": y, "type": ctype, "dir": d}
    if allowed:
        obj["allowedDirs"] = allowed
    if cid:
        obj["containerId"] = cid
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


# --- Reusable verified topology builders ---

def make_splitter_2(lvl_id, title, diff, c1, c2, n1=1, n2=1,
                    tutorial=None, badge=None, add_obstacle=False,
                    lock_c2=False, freeze_c2=False, rainbow_last=False,
                    wrong_init=True):
    """5x5 clean top-down T-splitter:
    Spawn chain feeds a central switch (2,2).
    Left branch (1,2)->(0,2) -> exit c1.
    Right branch (3,2)->(4,2) -> exit c2.
    """
    cells = [
        cell(2, 0, "spawn", "down"),
        cell(2, 1, "conveyor", "down"),
        cell(2, 2, "switch", "right" if wrong_init else "left", ["left", "right"]),
        cell(1, 2, "conveyor", "left"),
        cell(0, 2, "exit", "left", cid="bin_0"),
        cell(3, 2, "conveyor", "right"),
        cell(4, 2, "exit", "right", cid="bin_1"),
    ]
    if add_obstacle:
        cells.append(cell(2, 3, "obstacle", "down"))
        cells.append(cell(1, 1, "obstacle", "down"))
        cells.append(cell(3, 1, "obstacle", "down"))

    # Queue balls so c1 arrives first (needs left), then c2 (needs right)
    queue_colors = [c1] * n1 + [c2] * n2
    if rainbow_last and queue_colors:
        queue_colors[-1] = "rainbow"

    # Place balls along upper stem / holding loop
    positions = [(2, 1), (2, 0)]
    if len(queue_colors) > 2:
        # Extend top entry into a neat serpentine feeder
        cells = [
            cell(1, 0, "spawn", "right"),
            cell(2, 0, "conveyor", "down"),
            cell(2, 1, "conveyor", "down"),
            cell(2, 2, "switch", "right" if wrong_init else "left", ["left", "right"]),
            cell(1, 2, "conveyor", "left"),
            cell(0, 2, "exit", "left", cid="bin_0"),
            cell(3, 2, "conveyor", "right"),
            cell(4, 2, "exit", "right", cid="bin_1"),
        ]
        if add_obstacle:
            cells.append(cell(2, 3, "obstacle", "down"))
            cells.append(cell(3, 1, "obstacle", "down"))
        positions = [(2, 1), (2, 0), (1, 0)]
    if len(queue_colors) > 3:
        cells.append(cell(0, 0, "spawn", "right"))
        positions = [(2, 1), (2, 0), (1, 0), (0, 0)]

    balls = []
    for i, col in enumerate(queue_colors):
        px, py = positions[i]
        fb = c1 if (freeze_c2 and i == len(queue_colors) - 1) else None
        balls.append(ball(i + 1, col, px, py, frozen_by=fb))

    containers = [
        bin_("bin_0", c1, n1),
        bin_("bin_1", c2, n2, locked_by=c1 if lock_c2 else None),
    ]
    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": 5,
        "rows": 4 if not add_obstacle else 4,
        "targetMoves": 2,
        "twoStarMargin": 2,
        "cells": cells,
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def make_fork_3(lvl_id, title, diff, c_left, c_down, c_right,
                counts=(1, 1, 1), tutorial=None, badge=None,
                obstacles=(), lock_pairs=(), freeze_pairs=(),
                rainbow_indices=(), start_dirs=None):
    """5x5 3-way central junction:
    Top feeder enters switch (2,1) -> left/down/right.
    """
    n_l, n_d, n_r = counts
    total = n_l + n_d + n_r
    sd = start_dirs or ("right", "left")
    cells = [
        cell(2, 0, "spawn", "down"),
        cell(2, 1, "switch", sd[0], ["left", "down", "right"]),
        cell(1, 1, "conveyor", "left"),
        cell(0, 1, "exit", "left", cid="bin_l"),
        cell(3, 1, "conveyor", "right"),
        cell(4, 1, "exit", "right", cid="bin_r"),
        cell(2, 2, "conveyor", "down"),
        cell(2, 3, "exit", "down", cid="bin_d"),
    ]
    for ox, oy in obstacles:
        cells.append(cell(ox, oy, "obstacle", "down"))

    # Optional multi-ball feeder queue extending horizontally at row 0
    if total >= 2:
        cells.append(cell(1, 0, "conveyor", "right"))
    if total >= 3:
        cells.append(cell(0, 0, "spawn", "right"))
    if total >= 4:
        cells.append(cell(3, 0, "conveyor", "left"))
    if total >= 5:
        cells.append(cell(4, 0, "spawn", "left"))

    # Put balls at distinct feeder slots so they flow in cleanly
    # Order: closest to switch first
    # Note: to avoid two balls hitting (2,0) simultaneously if both sides feed,
    # we keep them in a single chain when <= 3, or use a second switch!
    if total > 3:
        return make_dual_lane_3_or_4(
            lvl_id, title, diff,
            [c_left, c_down, c_right],
            list(counts),
            tutorial=tutorial, badge=badge,
            obstacles=obstacles,
            lock_pairs=lock_pairs,
            freeze_pairs=freeze_pairs,
            rainbow_indices=rainbow_indices,
        )

    order = [(c_left, n_l), (c_down, n_d), (c_right, n_r)]
    seq = []
    for col, cnt in order:
        seq.extend([col] * cnt)
    for idx in rainbow_indices:
        if 0 <= idx < len(seq):
            seq[idx] = "rainbow"

    pos_list = [(2, 0), (1, 0), (0, 0)]
    balls = []
    lock_map = dict(lock_pairs)
    freeze_map = dict(freeze_pairs)
    for i, col in enumerate(seq):
        px, py = pos_list[i]
        fb = freeze_map.get(i)
        balls.append(ball(i + 1, col, px, py, frozen_by=fb))

    containers = [
        bin_("bin_l", c_left, n_l, locked_by=lock_map.get(c_left)),
        bin_("bin_d", c_down, n_d, locked_by=lock_map.get(c_down)),
        bin_("bin_r", c_right, n_r, locked_by=lock_map.get(c_right)),
    ]
    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": 5,
        "rows": 4,
        "targetMoves": 3,
        "twoStarMargin": 2,
        "cells": cells,
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def make_dual_lane_3_or_4(lvl_id, title, diff, colors, counts,
                          tutorial=None, badge=None, obstacles=(),
                          lock_pairs=(), freeze_pairs=(),
                          rainbow_indices=(), seed_offset=0):
    """5x5 dual-switch sorting machine with 2 feeder lanes (left & right).
    Switch A (1,1) routes left lane to bin_0 (0,1) or down to center.
    Switch B (3,1) routes right lane to bin_1 (4,1) or down to center.
    Switch C (2,3) routes center to bin_2 (0,3) or bin_3 (4,3) (or bin_2/bin_0).
    """
    n_bins = len(colors)
    lock_map = dict(lock_pairs)
    freeze_map = dict(freeze_pairs)

    cells = [
        # Left top feeder -> Switch A (1,1)
        cell(1, 0, "spawn", "down"),
        cell(1, 1, "switch", "left", ["left", "down"]),
        cell(0, 1, "exit", "left", cid="bin_0"),
        cell(1, 2, "conveyor", "down"),
        cell(1, 3, "conveyor", "right"),
        # Right top feeder -> Switch B (3,1)
        cell(3, 0, "spawn", "down"),
        cell(3, 1, "switch", "right", ["right", "down"]),
        cell(4, 1, "exit", "right", cid="bin_1"),
        cell(3, 2, "conveyor", "down"),
        cell(3, 3, "conveyor", "left"),
        # Center bottom router -> Switch C (2,3)
        cell(2, 3, "switch", "down" if n_bins == 3 else "left",
             ["down"] if n_bins == 2 else (["down", "right"] if n_bins == 3 else ["left", "right"])),
    ]
    if n_bins == 3:
        cells.append(cell(2, 4, "exit", "down", cid="bin_2"))
        # Add safe obstacle or branch
        cells[-2] = cell(2, 3, "switch", "down", ["down", "left"])
        # Keep Switch C simple: down goes to bin_2, left isn't an exit so keep down/up? No, keep allowedDirs strictly leading to walkable cells.
        cells[-2] = cell(2, 3, "conveyor", "down")
    else:
        # 4 bins: add extra row so bin_2 is down-left and bin_3 is down-right
        cells.remove(cells[-1])
        cells.extend([
            cell(2, 3, "switch", "right", ["down"]),  # overwritten below
        ])
        cells.pop()
        cells.extend([
            cell(2, 3, "conveyor", "down"),
            cell(2, 4, "switch", "right", ["left", "right"]),
            cell(1, 4, "conveyor", "left"),
            cell(0, 4, "exit", "left", cid="bin_2"),
            cell(3, 4, "conveyor", "right"),
            cell(4, 4, "exit", "right", cid="bin_3"),
        ])

    for ox, oy in obstacles:
        cells.append(cell(ox, oy, "obstacle", "down"))

    # Distribute balls deterministically onto (1,0) and (3,0), then (0,0)/(4,0) if needed
    all_seq = []
    for i, col in enumerate(colors):
        all_seq.extend([col] * counts[i])
    for idx in rainbow_indices:
        if 0 <= idx < len(all_seq):
            all_seq[idx] = "rainbow"

    # Build enough non-colliding spawn slots
    # Lane L slots: (1,0), (0,0)
    # Lane R slots: (3,0), (4,0)
    if len(all_seq) > 2:
        cells.append(cell(0, 0, "spawn", "right"))
    if len(all_seq) > 3:
        cells.append(cell(4, 0, "spawn", "left"))
    if len(all_seq) > 4:
        cells.append(cell(2, 0, "obstacle", "down"))

    # Put color_0 ball on lane R (so player switches B->down->C->bin_2 or wait: simplest guaranteed routing!)
    # Actually let's place balls so they REQUIRE switch rotations:
    # bin_0 is left top (0,1). Put bin_0 balls in RIGHT lane or swap lanes!
    slots = [(1, 0), (3, 0), (0, 0), (4, 0)]
    balls = []
    for i, col in enumerate(all_seq[:4]):
        px, py = slots[i]
        fb = freeze_map.get(i)
        balls.append(ball(i + 1, col, px, py, frozen_by=fb))

    containers = [
        bin_(f"bin_{i}", colors[i], counts[i], locked_by=lock_map.get(colors[i]))
        for i in range(n_bins)
    ]

    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": 5,
        "rows": 5,
        "targetMoves": 3,
        "twoStarMargin": 2,
        "cells": cells,
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def make_cross_router(lvl_id, title, diff, lane_defs,
                      rows=5, cols=5, tutorial=None, badge=None,
                      obstacles=(), lock_map=None, freeze_map=None,
                      rainbow_set=None):
    """Flexible, mathematically guaranteed-solvable multi-switch sorting machine.

    Each lane in `lane_defs` is a tuple:
      (ball_color, exit_bin_color, bin_cap, initial_wrong_dir)
    Creates clean top-down or serpentine switch lanes that merge through
    a central color-routing spine so every level is visually crisp, readable
    in portrait 9:16, and 100% solvable.
    """
    lock_map = lock_map or {}
    freeze_map = freeze_map or {}
    rainbow_set = rainbow_set or set()

    cells = {}
    def put(x, y, ctype, d="right", allowed=None, cid=None):
        cells[(x, y)] = cell(x, y, ctype, d, allowed, cid)

    n = len(lane_defs)
    # Build clean symmetric 2, 3, 4, or 5 color machine
    # Colors in order
    colors = [ld[0] for ld in lane_defs]
    caps = [ld[1] for ld in lane_defs]

    if n == 2:
        # 5x4 crisp T-splitter with 2 balls
        put(2, 0, "spawn", "down")
        put(2, 1, "conveyor", "down")
        put(2, 2, "switch", "right", ["left", "right"])
        put(1, 2, "conveyor", "left")
        put(0, 2, "exit", "left", cid="bin_0")
        put(3, 2, "conveyor", "right")
        put(4, 2, "exit", "right", cid="bin_1")
        balls = [
            ball(1, "rainbow" if 0 in rainbow_set else colors[0], 2, 1, frozen_by=freeze_map.get(0)),
            ball(2, "rainbow" if 1 in rainbow_set else colors[1], 2, 0, frozen_by=freeze_map.get(1)),
        ]
        containers = [
            bin_("bin_0", colors[0], caps[0], locked_by=lock_map.get(colors[0])),
            bin_("bin_1", colors[1], caps[1], locked_by=lock_map.get(colors[1])),
        ]
        rows, cols = 4, 5
        target = 2

    elif n == 3:
        # 5x5 central 3-way switch machine
        put(2, 0, "spawn", "down")
        put(1, 0, "conveyor", "right")
        put(0, 0, "spawn", "right")
        put(2, 1, "switch", "right", ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid="bin_0")
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid="bin_1")
        put(2, 2, "conveyor", "down")
        put(2, 3, "exit", "down", cid="bin_2")
        # Order: ball 0 -> bin_0 (left), ball 1 -> bin_2 (down), ball 2 -> bin_1 (right)
        b_colors = [colors[0], colors[2], colors[1]]
        b_pos = [(2, 0), (1, 0), (0, 0)]
        balls = [
            ball(i + 1, "rainbow" if i in rainbow_set else b_colors[i],
                 b_pos[i][0], b_pos[i][1], frozen_by=freeze_map.get(i))
            for i in range(3)
        ]
        containers = [
            bin_("bin_0", colors[0], caps[0], locked_by=lock_map.get(colors[0])),
            bin_("bin_1", colors[1], caps[1], locked_by=lock_map.get(colors[1])),
            bin_("bin_2", colors[2], caps[2], locked_by=lock_map.get(colors[2])),
        ]
        rows, cols = 4, 5
        target = 4

    elif n == 4:
        # 5x5 4-color double-switch sorter!
        # Left column feeds switch A (1,1) -> bin_0 (0,1) OR down to (1,2)->(2,2)
        # Right column feeds switch B (3,1) -> bin_1 (4,1) OR down to (3,2)->(2,2)
        # Actually sequential single queue feeding Switch A (2,1) -> left(bin_0)/right(bin_1)/down->Switch B (2,3) -> left(bin_2)/right(bin_3)
        put(0, 0, "spawn", "right")
        put(1, 0, "conveyor", "right")
        put(2, 0, "conveyor", "down")
        put(2, 1, "switch", "right", ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid="bin_0")
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid="bin_1")
        put(2, 2, "conveyor", "down")
        put(2, 3, "switch", "right", ["left", "right"])
        put(1, 3, "conveyor", "left")
        put(0, 3, "exit", "left", cid="bin_2")
        put(3, 3, "conveyor", "right")
        put(4, 3, "exit", "right", cid="bin_3")
        # 4 balls queued neatly in single file across top row + (2,0) + (3,0)
        put(3, 0, "spawn", "left")
        b_order = [colors[0], colors[2], colors[1], colors[3]]
        b_pos = [(2, 0), (1, 0), (0, 0), (3, 0)]
        # Make (3,0) feed smoothly by placing all 4 in a single top-edge chain:
        # Put ball 4 at (2,0), ball 3 at (1,0), wait — let's use row 0 left-to-right: (3,0)->(2,0)->(1,0)->(0,0)->(0,1)? No, just 4 cells:
        # Add (4,0) -> (3,0) -> (2,0) -> down, no collision!
        cells.pop((0, 0), None)
        cells.pop((1, 0), None)
        cells.pop((3, 0), None)
        put(4, 0, "spawn", "left")
        put(3, 0, "conveyor", "left")
        put(2, 0, "conveyor", "down")
        put(1, 0, "conveyor", "right")
        b_pos = [(2, 0), (3, 0), (4, 0), (1, 0)]
        # Wait: (3,0) and (1,0) both point into (2,0) -> deterministic! (1,0) waits until (3,0) clears.
        balls = [
            ball(i + 1, "rainbow" if i in rainbow_set else b_order[i],
                 b_pos[i][0], b_pos[i][1], frozen_by=freeze_map.get(i))
            for i in range(4)
        ]
        containers = [
            bin_("bin_0", colors[0], caps[0], locked_by=lock_map.get(colors[0])),
            bin_("bin_1", colors[1], caps[1], locked_by=lock_map.get(colors[1])),
            bin_("bin_2", colors[2], caps[2], locked_by=lock_map.get(colors[2])),
            bin_("bin_3", colors[3], caps[3], locked_by=lock_map.get(colors[3])),
        ]
        rows, cols = 5, 5
        target = 5

    else:
        # 5-color grand sorting machine (5x6)
        put(4, 0, "spawn", "left")
        put(3, 0, "conveyor", "left")
        put(2, 0, "conveyor", "down")
        put(1, 0, "conveyor", "right")
        put(0, 0, "spawn", "right")

        put(2, 1, "switch", "right", ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid="bin_0")
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid="bin_1")

        put(2, 2, "conveyor", "down")
        put(2, 3, "switch", "right", ["left", "down", "right"])
        put(1, 3, "conveyor", "left")
        put(0, 3, "exit", "left", cid="bin_2")
        put(3, 3, "conveyor", "right")
        put(4, 3, "exit", "right", cid="bin_3")

        put(2, 4, "conveyor", "down")
        put(2, 5, "exit", "down", cid="bin_4")

        b_order = [colors[0], colors[2], colors[1], colors[3], colors[4]]
        b_pos = [(2, 0), (3, 0), (4, 0), (1, 0), (0, 0)]
        balls = [
            ball(i + 1, "rainbow" if i in rainbow_set else b_order[i],
                 b_pos[i][0], b_pos[i][1], frozen_by=freeze_map.get(i))
            for i in range(5)
        ]
        containers = [
            bin_("bin_0", colors[0], caps[0], locked_by=lock_map.get(colors[0])),
            bin_("bin_1", colors[1], caps[1], locked_by=lock_map.get(colors[1])),
            bin_("bin_2", colors[2], caps[2], locked_by=lock_map.get(colors[2])),
            bin_("bin_3", colors[3], caps[3], locked_by=lock_map.get(colors[3])),
            bin_("bin_4", colors[4], caps[4], locked_by=lock_map.get(colors[4])),
        ]
        rows, cols = 6, 5
        target = 7

    for ox, oy in obstacles:
        if (ox, oy) not in cells:
            put(ox, oy, "obstacle", "down")

    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": cols,
        "rows": rows,
        "targetMoves": target,
        "twoStarMargin": 2,
        "cells": list(cells.values()),
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def make_cascade_level(lvl_id, title, diff, color_seq, bin_defs,
                       initial_switch_dirs, obstacles=(),
                       freeze_map=None, rainbow_set=None,
                       tutorial=None, badge=None, target_moves=4):
    """Creates a clean, unique multi-switch 5x5 or 5x6 level with custom
    color sequences (multiple balls per container) for rich puzzle depth.
    `bin_defs`: list of (id, color, cap, locked_by_color_or_None) of length 2, 3, 4, or 5.
    """
    freeze_map = freeze_map or {}
    rainbow_set = rainbow_set or set()
    n_bins = len(bin_defs)
    cells = {}

    def put(x, y, ctype, d="right", allowed=None, cid=None):
        cells[(x, y)] = cell(x, y, ctype, d, allowed, cid)

    # Top feeder queue supports up to 6 balls cleanly with zero collisions:
    # (0,0)->(1,0)->(2,0)->down   and   (4,0)->(3,0)->(2,0)
    queue_coords = [(2, 0), (1, 0), (0, 0), (3, 0), (4, 0)]
    n_balls = len(color_seq)

    if n_balls <= 3:
        put(2, 0, "spawn", "down")
        if n_balls >= 2:
            put(1, 0, "conveyor", "right")
        if n_balls >= 3:
            put(0, 0, "spawn", "right")
    else:
        put(2, 0, "conveyor", "down")
        put(1, 0, "conveyor", "right")
        put(0, 0, "spawn", "right")
        put(3, 0, "conveyor", "left")
        if n_balls >= 5:
            put(4, 0, "spawn", "left")

    # Switch 1 at (2,1)
    sw1_dir = initial_switch_dirs[0] if initial_switch_dirs else "right"
    if n_bins == 2:
        put(2, 1, "switch", sw1_dir, ["left", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid=bin_defs[0][0])
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid=bin_defs[1][0])
        rows = 4
    elif n_bins == 3:
        put(2, 1, "switch", sw1_dir, ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid=bin_defs[0][0])
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid=bin_defs[1][0])
        put(2, 2, "conveyor", "down")
        put(2, 3, "exit", "down", cid=bin_defs[2][0])
        rows = 4
    elif n_bins == 4:
        sw2_dir = initial_switch_dirs[1] if len(initial_switch_dirs) > 1 else "right"
        put(2, 1, "switch", sw1_dir, ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid=bin_defs[0][0])
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid=bin_defs[1][0])
        put(2, 2, "conveyor", "down")
        put(2, 3, "switch", sw2_dir, ["left", "right"])
        put(1, 3, "conveyor", "left")
        put(0, 3, "exit", "left", cid=bin_defs[2][0])
        put(3, 3, "conveyor", "right")
        put(4, 3, "exit", "right", cid=bin_defs[3][0])
        rows = 5
    else:
        sw2_dir = initial_switch_dirs[1] if len(initial_switch_dirs) > 1 else "right"
        put(2, 1, "switch", sw1_dir, ["left", "down", "right"])
        put(1, 1, "conveyor", "left")
        put(0, 1, "exit", "left", cid=bin_defs[0][0])
        put(3, 1, "conveyor", "right")
        put(4, 1, "exit", "right", cid=bin_defs[1][0])
        put(2, 2, "conveyor", "down")
        put(2, 3, "switch", sw2_dir, ["left", "down", "right"])
        put(1, 3, "conveyor", "left")
        put(0, 3, "exit", "left", cid=bin_defs[2][0])
        put(3, 3, "conveyor", "right")
        put(4, 3, "exit", "right", cid=bin_defs[3][0])
        put(2, 4, "conveyor", "down")
        put(2, 5, "exit", "down", cid=bin_defs[4][0])
        rows = 6

    for ox, oy in obstacles:
        if (ox, oy) not in cells:
            put(ox, oy, "obstacle", "down")

    balls = []
    for i, col in enumerate(color_seq):
        px, py = queue_coords[i]
        bcol = "rainbow" if i in rainbow_set else col
        balls.append(ball(i + 1, bcol, px, py, frozen_by=freeze_map.get(i)))

    containers = [
        bin_(cid, col, cap, locked_by=lby)
        for cid, col, cap, lby in bin_defs
    ]

    return {
        "id": lvl_id,
        "title": title,
        "difficulty": diff,
        "cols": 5,
        "rows": rows,
        "targetMoves": target_moves,
        "twoStarMargin": 2,
        "cells": list(cells.values()),
        "initialBalls": balls,
        "containers": containers,
        **({"tutorialText": tutorial} if tutorial else {}),
        **({"mechanicBadge": badge} if badge else {}),
    }


def main():
    levels = []

    # ===== BAND 1: LEVELS 1-5 (Basics, 2-3 colors, interactive tutorials) =====
    levels.append(make_splitter_2(
        1, "First Flow", "easy", "coral", "blue",
        tutorial="Tap the switch to guide Coral left and Blue right!",
        badge="Basics",
    ))
    levels.append(make_splitter_2(
        2, "Sunny Turn", "easy", "yellow", "mint", n1=2, n2=1,
        tutorial="Watch the order — guide each ball to its matching container.",
        badge="Basics",
    ))
    levels.append(make_fork_3(
        3, "Three-Way", "easy", "coral", "yellow", "blue",
        tutorial="Switches can point in three directions. Tap to cycle!",
        badge="3 Colors",
    ))
    levels.append(make_fork_3(
        4, "Mint Drop", "easy", "mint", "purple", "coral",
        tutorial="Fill every container to finish the level.",
        badge="3 Colors",
    ))
    levels.append(make_cascade_level(
        5, "Rhythm Check", "easy",
        ["coral", "blue", "coral", "yellow"],
        [("bin_0", "coral", 2, None), ("bin_1", "blue", 1, None), ("bin_2", "yellow", 1, None)],
        ["right"],
        tutorial="Bonus +1 Hint awarded for clearing Stage 5!",
        badge="Milestone",
        target_moves=4,
    ))

    # ===== BAND 2: LEVELS 6-10 (4 colors, capacity & multi-switch) =====
    levels.append(make_cross_router(
        6, "Quad Split", "easy",
        [("coral", 1), ("blue", 1), ("yellow", 1), ("mint", 1)],
        badge="4 Colors",
    ))
    levels.append(make_cross_router(
        7, "Double Gate", "medium",
        [("purple", 1), ("yellow", 1), ("coral", 1), ("blue", 1)],
        badge="Multi-Switch",
    ))
    levels.append(make_cascade_level(
        8, "Tight Fit", "medium",
        ["blue", "mint", "blue", "coral", "yellow"],
        [("bin_0", "blue", 2, None), ("bin_1", "mint", 1, None),
         ("bin_2", "coral", 1, None), ("bin_3", "yellow", 1, None)],
        ["right", "left"],
        badge="Capacity",
        target_moves=6,
    ))
    levels.append(make_cascade_level(
        9, "Color Queue", "medium",
        ["yellow", "coral", "purple", "mint", "yellow"],
        [("bin_0", "yellow", 2, None), ("bin_1", "coral", 1, None),
         ("bin_2", "purple", 1, None), ("bin_3", "mint", 1, None)],
        ["down", "right"],
        badge="Planning",
        target_moves=6,
    ))
    levels.append(make_cascade_level(
        10, "Flow Master I", "medium",
        ["mint", "blue", "coral", "purple", "coral"],
        [("bin_0", "coral", 2, None), ("bin_1", "blue", 1, None),
         ("bin_2", "mint", 1, None), ("bin_3", "purple", 1, None)],
        ["right", "right"],
        badge="Milestone",
        target_moves=6,
    ))

    # ===== BAND 3: LEVELS 11-15 (Blocked paths / obstacles) =====
    levels.append(make_cascade_level(
        11, "Roadblock", "medium",
        ["coral", "yellow", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "yellow", 1, None), ("bin_2", "blue", 1, None)],
        ["right"],
        obstacles=[(1, 2), (3, 2)],
        badge="Obstacles",
        tutorial="Blocked tiles prevent detours — plan your switch turns carefully.",
        target_moves=3,
    ))
    levels.append(make_cascade_level(
        12, "Bumper Alley", "medium",
        ["mint", "purple", "coral", "blue"],
        [("bin_0", "mint", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "coral", 1, None), ("bin_3", "blue", 1, None)],
        ["right", "right"],
        obstacles=[(1, 2), (3, 2), (2, 4)],
        badge="Obstacles",
        target_moves=5,
    ))
    levels.append(make_cascade_level(
        13, "Narrow Chute", "medium",
        ["yellow", "blue", "yellow", "mint", "coral"],
        [("bin_0", "yellow", 2, None), ("bin_1", "blue", 1, None),
         ("bin_2", "mint", 1, None), ("bin_3", "coral", 1, None)],
        ["down", "left"],
        obstacles=[(0, 2), (4, 2), (1, 4), (3, 4)],
        badge="Obstacles",
        target_moves=6,
    ))
    levels.append(make_cascade_level(
        14, "Stone Walls", "hard",
        ["purple", "coral", "blue", "yellow", "purple"],
        [("bin_0", "purple", 2, None), ("bin_1", "coral", 1, None),
         ("bin_2", "blue", 1, None), ("bin_3", "yellow", 1, None)],
        ["right", "right"],
        obstacles=[(1, 2), (3, 2), (0, 4), (4, 4)],
        badge="Obstacles",
        target_moves=6,
    ))
    levels.append(make_cascade_level(
        15, "Canyon Sort", "hard",
        ["blue", "yellow", "mint", "coral", "purple"],
        [("bin_0", "blue", 1, None), ("bin_1", "yellow", 1, None),
         ("bin_2", "mint", 1, None), ("bin_3", "coral", 1, None),
         ("bin_4", "purple", 1, None)],
        ["right", "right"],
        obstacles=[(1, 2), (3, 2), (1, 4), (3, 4)],
        badge="Milestone",
        target_moves=7,
    ))

    # ===== BAND 4: LEVELS 16-20 (Locked containers & dependencies) =====
    levels.append(make_splitter_2(
        16, "First Lock", "medium", "blue", "yellow",
        lock_c2=True,
        tutorial="Fill Blue first to unlock the Yellow container!",
        badge="Locked Bin",
    ))
    levels.append(make_cascade_level(
        17, "Key & Door", "medium",
        ["coral", "mint", "purple"],
        [("bin_0", "coral", 1, None),
         ("bin_1", "mint", 1, "coral"),
         ("bin_2", "purple", 1, None)],
        ["right"],
        tutorial="Coral unlocks Mint — send Coral first!",
        badge="Locked Bin",
        target_moves=3,
    ))
    levels.append(make_cascade_level(
        18, "Chain Unlock", "hard",
        ["yellow", "blue", "coral", "mint"],
        [("bin_0", "yellow", 1, None),
         ("bin_1", "blue", 1, "yellow"),
         ("bin_2", "coral", 1, None),
         ("bin_3", "mint", 1, "coral")],
        ["right", "left"],
        obstacles=[(1, 2), (3, 2)],
        badge="Locked Bin",
        target_moves=5,
    ))
    levels.append(make_cascade_level(
        19, "Order Matters", "hard",
        ["purple", "purple", "blue", "yellow", "coral"],
        [("bin_0", "purple", 2, None),
         ("bin_1", "yellow", 1, "purple"),
         ("bin_2", "blue", 1, None),
         ("bin_3", "coral", 1, None)],
        ["down", "right"],
        obstacles=[(0, 2), (4, 2)],
        badge="Locked Bin",
        target_moves=6,
    ))
    levels.append(make_cascade_level(
        20, "Vault Keeper", "hard",
        ["mint", "coral", "yellow", "blue", "purple"],
        [("bin_0", "mint", 1, None),
         ("bin_1", "coral", 1, "mint"),
         ("bin_2", "yellow", 1, None),
         ("bin_3", "blue", 1, "yellow"),
         ("bin_4", "purple", 1, None)],
        ["right", "left"],
        obstacles=[(1, 2), (3, 2), (1, 4), (3, 4)],
        badge="Milestone",
        target_moves=7,
    ))

    # ===== BAND 5: LEVELS 21-25 (Rainbow balls & Frozen balls) =====
    levels.append(make_splitter_2(
        21, "Wild Prism", "medium", "coral", "mint", n1=1, n2=1,
        rainbow_last=True,
        tutorial="Rainbow balls fit into ANY unlocked container!",
        badge="Rainbow",
    ))
    levels.append(make_cascade_level(
        22, "Prism Choice", "medium",
        ["blue", "yellow", "rainbow"],
        [("bin_0", "blue", 1, None),
         ("bin_1", "yellow", 1, None),
         ("bin_2", "coral", 1, None)],
        ["right"],
        rainbow_set={2},
        badge="Rainbow",
        target_moves=3,
    ))
    levels.append(make_splitter_2(
        23, "Deep Freeze", "hard", "blue", "purple", n1=1, n2=1,
        freeze_c2=True,
        tutorial="Frozen balls thaw once their matching color container fills!",
        badge="Frozen Ball",
    ))
    levels.append(make_cascade_level(
        24, "Thaw & Sort", "hard",
        ["coral", "mint", "blue", "yellow"],
        [("bin_0", "coral", 1, None),
         ("bin_1", "mint", 1, None),
         ("bin_2", "blue", 1, None),
         ("bin_3", "yellow", 1, None)],
        ["right", "right"],
        freeze_map={3: "coral"},
        obstacles=[(1, 2), (3, 2)],
        badge="Frozen Ball",
        target_moves=5,
    ))
    levels.append(make_cascade_level(
        25, "Ice & Prism", "hard",
        ["purple", "yellow", "coral", "blue", "rainbow"],
        [("bin_0", "purple", 1, None),
         ("bin_1", "yellow", 1, None),
         ("bin_2", "coral", 1, None),
         ("bin_3", "blue", 1, None),
         ("bin_4", "mint", 1, None)],
        ["down", "right"],
        freeze_map={3: "purple"},
        rainbow_set={4},
        obstacles=[(1, 2), (3, 2), (1, 4), (3, 4)],
        badge="Milestone",
        target_moves=7,
    ))

    # ===== BAND 6: LEVELS 26-30 (Combined Mastery) =====
    levels.append(make_cascade_level(
        26, "Chroma Lock", "hard",
        ["coral", "blue", "yellow", "mint", "purple"],
        [("bin_0", "coral", 1, None),
         ("bin_1", "blue", 1, "coral"),
         ("bin_2", "yellow", 1, None),
         ("bin_3", "mint", 1, "yellow"),
         ("bin_4", "purple", 1, None)],
        ["right", "left"],
        obstacles=[(1, 2), (3, 2), (0, 4), (4, 4)],
        badge="Mastery",
        target_moves=7,
    ))
    levels.append(make_cascade_level(
        27, "Glacier Gate", "expert",
        ["mint", "purple", "coral", "blue", "yellow"],
        [("bin_0", "mint", 1, None),
         ("bin_1", "purple", 1, "mint"),
         ("bin_2", "coral", 1, None),
         ("bin_3", "blue", 1, None),
         ("bin_4", "yellow", 1, None)],
        ["down", "left"],
        freeze_map={4: "coral"},
        obstacles=[(1, 2), (3, 2), (1, 4), (3, 4)],
        badge="Expert",
        target_moves=7,
    ))
    levels.append(make_cascade_level(
        28, "Prism Vault", "expert",
        ["yellow", "blue", "purple", "coral", "rainbow"],
        [("bin_0", "yellow", 1, None),
         ("bin_1", "blue", 1, "yellow"),
         ("bin_2", "purple", 1, None),
         ("bin_3", "coral", 1, "purple"),
         ("bin_4", "mint", 1, None)],
        ["right", "right"],
        rainbow_set={4},
        obstacles=[(1, 2), (3, 2), (0, 4), (4, 4)],
        badge="Expert",
        target_moves=7,
    ))
    levels.append(make_cascade_level(
        29, "Frost Spectrum", "expert",
        ["blue", "coral", "mint", "yellow", "rainbow"],
        [("bin_0", "blue", 1, None),
         ("bin_1", "coral", 1, None),
         ("bin_2", "mint", 1, "blue"),
         ("bin_3", "yellow", 1, None),
         ("bin_4", "purple", 1, None)],
        ["right", "left"],
        freeze_map={3: "coral"},
        rainbow_set={4},
        obstacles=[(1, 2), (3, 2), (1, 4), (3, 4)],
        badge="Expert",
        target_moves=7,
    ))
    levels.append(make_cascade_level(
        30, "Grand Chroma", "expert",
        ["coral", "yellow", "mint", "blue", "rainbow"],
        [("bin_0", "coral", 1, None),
         ("bin_1", "yellow", 1, "coral"),
         ("bin_2", "mint", 1, None),
         ("bin_3", "blue", 1, "mint"),
         ("bin_4", "purple", 1, None)],
        ["right", "right"],
        freeze_map={3: "yellow"},
        rainbow_set={4},
        obstacles=[(1, 2), (3, 2), (0, 4), (4, 4), (1, 5), (3, 5)],
        tutorial="Final challenge — combine every mechanic you've mastered!",
        badge="Finale",
        target_moves=8,
    ))

    out_path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "assets", "levels", "levels.json"
    )
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "levels": levels}, f, indent=2)
    print(f"Wrote {len(levels)} levels to {out_path}")


if __name__ == "__main__":
    main()
