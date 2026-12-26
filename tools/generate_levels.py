#!/usr/bin/env python3
"""CHROMA FLOW v2.0 Level Generator.

Builds 30 genuinely varied, challenging, multi-mechanic puzzle levels across
6 distinct worlds:
  World 1 (1-5):  Switch Basics & Multi-Switch Sequencing
  World 2 (6-10): Interactive Buffer Bays (Park & Release order puzzles!)
  World 3 (11-15): Paint Gates (Color-changing factory detours!)
  World 4 (16-20): Teleporter Portals & Locked Vaults
  World 5 (21-25): Frozen Balls, Rainbow Wildcards & Paint Combos
  World 6 (26-30): Grand Master (All mechanics combined!)
"""

import json
import os


def cell(x, y, ctype, d="right", allowed=None, cid=None, paint=None, portal=None, portal_out=False):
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
               target=4, margin=2, tutorial=None, badge=None):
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


# ---------------------------------------------------------------------------
# Topology builders (6 distinct playable archetypes!)
# ---------------------------------------------------------------------------

def arch_winding_switch(lvl_id, title, diff, c_seq, bins, init_dirs,
                        obstacles=(), badge="Routing", tutorial=None, freeze_map=None, rainbow_set=None):
    """5x5 horizontal serpentine feed into right-side switch + lower distributor."""
    freeze_map = freeze_map or {}
    rainbow_set = rainbow_set or set()
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "right"),
        cell(3, 0, "conveyor", "down"),
        cell(3, 1, "switch", init_dirs[0], ["left", "down", "right"]),
        cell(4, 1, "exit", "right", cid=bins[0][0]),
        cell(2, 1, "conveyor", "left"),
        cell(1, 1, "conveyor", "down"),
        cell(1, 2, "conveyor", "down"),
        cell(1, 3, "exit", "down", cid=bins[1][0]),
        cell(3, 2, "conveyor", "down"),
        cell(3, 3, "switch", init_dirs[1] if len(init_dirs) > 1 else "right", ["left", "right"]),
        cell(2, 3, "exit", "left", cid=bins[2][0]),
        cell(4, 3, "exit", "right", cid=bins[3][0]),
    ]
    used = {(c["x"], c["y"]) for c in cells}
    for ox, oy in obstacles:
        if (ox, oy) not in used:
            cells.append(cell(ox, oy, "obstacle", "down"))

    # Ball positions along top serpentine: (3,0), (2,0), (1,0), (0,0)
    slots = [(3, 0), (2, 0), (1, 0), (0, 0)]
    balls = [
        ball(i + 1, "rainbow" if i in rainbow_set else c_seq[i], slots[i][0], slots[i][1],
             frozen_by=freeze_map.get(i))
        for i in range(len(c_seq))
    ]
    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 4, cells, balls, containers,
                      target=6, tutorial=tutorial, badge=badge)


def arch_buffer_bay(lvl_id, title, diff, ball_colors, bins,
                    init_sw=("left", "right"), extra_buffer=False,
                    lock_override=None, paint_on_buf=None, freeze_idx=None,
                    rainbow_idx=None, obstacles=(), badge="Buffer Bay", tutorial=None):
    """REAL Buffer Bay parking puzzle!
    Top feed enters Switch A (2,1):
      - LEFT  -> Buffer Bay (1,1) [holds blocking ball until player taps it!]
                 which feeds back into Switch B (1,3) -> LEFT (bin_2) or DOWN (bin_3) or RIGHT->(2,3)
      - RIGHT -> (3,1) -> Switch C (3,2) -> RIGHT (bin_0) or DOWN (bin_1)
    Wait: even cleaner, 100% deterministic loop where Buffer Bay feeds RIGHT into Main Spine!

      Row 0: [spawn 0,0 ->] [1,0 ->] [2,0 v]   [buf?]
      Row 1: [exit bin_0 <-] [sw1 1,1] [conv 2,1 v] [buf 3,1 v]
      Row 2:                 [exit bin_1 v] [sw2 2,2] [conv 3,2 <-]
      Row 3:                                [exit bin_2 v] [4,2?]
    Let's make it crystal clear and super tactile:
      Row 0: (0,0)-> (1,0)-> (2,0)v
      Row 1: (2,1) switch [left, down, right]
             LEFT  -> (1,1) buffer [dir: down] -> (1,2) conv [dir: right] -> rejoins (2,2)!
             RIGHT -> (3,1) conv [dir: right] -> (4,1) exit bin_0
             DOWN  -> (2,2) switch [left, down, right]
      Row 2: LEFT  -> (1,2) <-- wait no collision, route buffer down to (1,3)->(2,3)->(2,2)!
             Actually:
             (1,1) buffer [down] -> (1,2) conv [down] -> (1,3) conv [right] -> (2,3) conv [up] -> NO loop back to switch!
             Even cleaner: buffer at (1,1) [down] -> (1,2) switch2 [left, down, right]!
    """
    # Super crisp 5x5 layout:
    # (0,0) -> (1,0) -> (2,0) v
    # (2,1) SW1 [left, right, down]
    #   LEFT  -> (1,1) BUFFER [down] -> (1,2) conv [down] -> (1,3) conv [right] -> (2,3)
    #   RIGHT -> (3,1) conv [right] -> (4,1) EXIT bin_0
    #   DOWN  -> (2,2) conv [down] -> (2,3)
    # (2,3) SW2 [left, right, down]  (with 1,3 feeding right into 2,3!)
    #   Wait: SW2 shouldn't point left back into 1,3! So SW2 allowed = [down, right].
    #   DOWN  -> (2,4) EXIT bin_1
    #   RIGHT -> (3,3) conv [right] -> (4,3) EXIT bin_2
    # And if 4 bins: (3,3) becomes SW3 [up, right, down] -> bin_3 at (4,4) or (3,4)!
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(2, 1, "switch", init_sw[0], ["left", "down", "right"]),
        # Buffer branch on the left (park blocking ball here, tap to release!)
        cell(1, 1, "painter" if paint_on_buf else "buffer", "down",
             paint=paint_on_buf),
        cell(1, 2, "conveyor", "down"),
        cell(1, 3, "conveyor", "right"),
        # Direct right exit -> bin_0
        cell(3, 1, "conveyor", "right"),
        cell(4, 1, "exit", "right", cid=bins[0][0]),
        # Center spine down -> SW2
        cell(2, 2, "conveyor", "down"),
        cell(2, 3, "switch", init_sw[1], ["down", "right"]),
        cell(2, 4, "exit", "down", cid=bins[1][0]),
    ]
    if len(bins) >= 4:
        cells.extend([
            cell(3, 3, "switch", "right", ["right", "down"]),
            cell(4, 3, "exit", "right", cid=bins[2][0]),
            cell(3, 4, "exit", "down", cid=bins[3][0]),
        ])
    else:
        cells.extend([
            cell(3, 3, "conveyor", "right"),
            cell(4, 3, "exit", "right", cid=bins[2][0]),
        ])

    if extra_buffer:
        # Add a second spawn lane on top-right feeding into (2,0) via (3,0)!
        cells.append(cell(3, 0, "buffer", "left"))
        cells.append(cell(4, 0, "spawn", "left"))

    used = {(c["x"], c["y"]) for c in cells}
    for ox, oy in obstacles:
        if (ox, oy) not in used:
            cells.append(cell(ox, oy, "obstacle", "down"))

    # Queue balls on top feeder (2,0), (1,0), (0,0), plus (4,0) if extra_buffer
    slots = [(2, 0), (1, 0), (0, 0)]
    if extra_buffer:
        slots.append((4, 0))
    if len(ball_colors) > len(slots):
        slots.append((2, 1))  # Start front ball right on SW1!
        # Re-map cleanly so front ball is at SW1
        slots = [(2, 1), (2, 0), (1, 0), (0, 0)] + ([(4, 0)] if extra_buffer else [])

    balls = []
    for i, col in enumerate(ball_colors):
        px, py = slots[i]
        bcol = "rainbow" if (rainbow_idx is not None and i == rainbow_idx) else col
        fb = freeze_idx[1] if (freeze_idx is not None and i == freeze_idx[0]) else None
        balls.append(ball(i + 1, bcol, px, py, frozen_by=fb))

    containers = [
        bin_(cid, col, cap, locked_by=lb)
        for cid, col, cap, lb in bins
    ]
    return make_level(lvl_id, title, diff, 5, 5, cells, balls, containers,
                      target=6, tutorial=tutorial, badge=badge)


def arch_paint_factory(lvl_id, title, diff, ball_colors, paint_left, paint_right,
                       bins, init_sw=("right", "right"), add_buffer=False,
                       freeze_pair=None, rainbow_idx=None, obstacles=(),
                       badge="Paint Gate", tutorial=None):
    """Paint Factory puzzle!
    Balls arrive from top. Player must detour balls through the LEFT or RIGHT
    Paint Gate to TRANSFORM their color before reaching the bottom sorting switch!
      Row 0: (0,0)-> (1,0)-> (2,0)v
      Row 1: (2,1) SW1 [left, right, down]
             LEFT  -> (1,1) PAINTER(paint_left) [down] -> (1,2) conv [down] -> (1,3) conv [right] -> (2,3)
             RIGHT -> (3,1) PAINTER(paint_right)[down] -> (3,2) conv [down] -> (3,3) conv [left]  -> (2,3)
             DOWN  -> (2,2) (buffer or conv) [down]    -> (2,3)
      Row 3: (2,3) SW2 [down] -> (2,4) SW3 [left, right] -> bin_0 (0,4) / bin_1 (4,4)
             Plus if 3 bins: bin_2 straight down at (2,5)!
    """
    cells = [
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(2, 1, "switch", init_sw[0],
             ["left", "right"] if (len(bins) == 2 and not add_buffer) else ["left", "down", "right"]),
        # Left paint lane
        cell(1, 1, "painter", "down", paint=paint_left),
        cell(1, 2, "conveyor", "down"),
        cell(1, 3, "conveyor", "right"),
        # Right paint lane
        cell(3, 1, "painter", "down", paint=paint_right),
        cell(3, 2, "conveyor", "down"),
        cell(3, 3, "conveyor", "left"),
        # Center lane (unpainted passthrough or buffer!)
        cell(2, 2, "buffer" if add_buffer else "conveyor", "down"),
        # Merge into lower sorting switch
        cell(2, 3, "conveyor", "down"),
        cell(2, 4, "switch", init_sw[1],
             ["left", "right"] if len(bins) == 2 else ["left", "down", "right"]),
        cell(1, 4, "conveyor", "left"),
        cell(0, 4, "exit", "left", cid=bins[0][0]),
        cell(3, 4, "conveyor", "right"),
        cell(4, 4, "exit", "right", cid=bins[1][0]),
    ]
    rows = 5
    if len(bins) >= 3:
        cells.append(cell(2, 5, "exit", "down", cid=bins[2][0]))
        rows = 6

    used = {(c["x"], c["y"]) for c in cells}
    for ox, oy in obstacles:
        if (ox, oy) not in used:
            cells.append(cell(ox, oy, "obstacle", "down"))

    # Optional 4th ball slot at (3,0)->(2,0)
    slots = [(2, 0), (1, 0), (0, 0)]
    if len(ball_colors) >= 4:
        cells.append(cell(3, 0, "conveyor", "left"))
        slots.append((3, 0))
    if len(ball_colors) >= 5:
        cells.append(cell(4, 0, "spawn", "left"))
        slots.append((4, 0))

    balls = []
    for i, col in enumerate(ball_colors):
        px, py = slots[i]
        bcol = "rainbow" if (rainbow_idx is not None and i == rainbow_idx) else col
        fb = freeze_pair[1] if (freeze_pair is not None and i == freeze_pair[0]) else None
        balls.append(ball(i + 1, bcol, px, py, frozen_by=fb))

    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, rows, cells, balls, containers,
                      target=7, tutorial=tutorial, badge=badge)


def arch_portal_maze(lvl_id, title, diff, ball_colors, bins,
                     paint_after_portal=None, use_buffer=False,
                     init_sw=("right", "left"), freeze_pair=None,
                     rainbow_idx=None, obstacles=(), badge="Portal", tutorial=None):
    """Teleporter Portal Maze!
    Balls enter Switch A on the upper-left, choose between:
      - Direct lower path (or Buffer Bay)
      - Portal A (blue/violet vortex) -> WARPS across the board to Portal A Out on the right side!
    """
    cells = [
        # Top entry
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "down"),
        cell(1, 1, "switch", init_sw[0], ["left", "right", "down"]),
        # Left short chute -> bin_0
        cell(0, 1, "exit", "left", cid=bins[0][0]),
        # Right -> Portal IN
        cell(2, 1, "portal", "right", portal="A"),
        # Down -> optional buffer or direct conv -> bin_1
        cell(1, 2, "buffer" if use_buffer else "conveyor", "down"),
        cell(1, 3, "conveyor", "down"),
        cell(1, 4, "exit", "down", cid=bins[1][0]),
        # Right island: Portal OUT -> optional painter -> SW2 -> bin_2 / bin_3
        cell(3, 1, "portal", "right", portal="A", portal_out=True),
        cell(4, 1, "painter" if paint_after_portal else "conveyor", "down",
             paint=paint_after_portal),
        cell(4, 2, "conveyor", "down"),
        cell(4, 3, "switch", init_sw[1],
             ["left", "down"] if len(bins) >= 4 else ["down"]),
        cell(4, 4, "exit", "down", cid=bins[2][0]),
    ]
    if len(bins) >= 4:
        cells.extend([
            cell(3, 3, "conveyor", "left"),
            cell(2, 3, "exit", "left", cid=bins[3][0]),
        ])

    # Add extra spawn slot on right/top if needed
    slots = [(1, 0), (0, 0)]
    if len(ball_colors) >= 3:
        cells.append(cell(2, 0, "spawn", "left"))
        slots.append((2, 0))
    if len(ball_colors) >= 4:
        cells.append(cell(3, 0, "spawn", "left"))
        slots.append((3, 0))

    used = {(c["x"], c["y"]) for c in cells}
    for ox, oy in obstacles:
        if (ox, oy) not in used:
            cells.append(cell(ox, oy, "obstacle", "down"))

    balls = []
    for i, col in enumerate(ball_colors):
        px, py = slots[i]
        bcol = "rainbow" if (rainbow_idx is not None and i == rainbow_idx) else col
        fb = freeze_pair[1] if (freeze_pair is not None and i == freeze_pair[0]) else None
        balls.append(ball(i + 1, bcol, px, py, frozen_by=fb))

    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 5, cells, balls, containers,
                      target=7, tutorial=tutorial, badge=badge)


def arch_grand_master(lvl_id, title, diff, ball_colors, bins,
                      paint_left, paint_right, init_sw=("left", "down", "right"),
                      freeze_pair=None, rainbow_idx=None, badge="Mastery", tutorial=None):
    """6x6 GRAND MASTER sorting machine combining:
    Buffer Bays + Paint Gates + Teleporter Portal + Locked Bins + Frozen/Rainbow!
    """
    cells = [
        # Upper feeder
        cell(0, 0, "spawn", "right"),
        cell(1, 0, "conveyor", "right"),
        cell(2, 0, "conveyor", "down"),
        cell(3, 0, "conveyor", "left"),
        cell(4, 0, "spawn", "left"),
        # Top switch
        cell(2, 1, "switch", init_sw[0], ["left", "down", "right"]),
        # Left lane: Paint Gate -> Buffer -> lower left switch
        cell(1, 1, "painter", "left", paint=paint_left),
        cell(0, 1, "conveyor", "down"),
        cell(0, 2, "buffer", "down"),
        cell(0, 3, "conveyor", "right"),
        cell(1, 3, "conveyor", "right"),
        # Right lane: Paint Gate -> Portal IN -> warps to right lower hub!
        cell(3, 1, "painter", "right", paint=paint_right),
        cell(4, 1, "conveyor", "down"),
        cell(4, 2, "portal", "down", portal="P1"),
        # Center direct lane -> merges at (2,3)
        cell(2, 2, "conveyor", "down"),
        cell(2, 3, "switch", init_sw[1], ["down", "right"]),
        cell(2, 4, "conveyor", "down"),
        cell(2, 5, "switch", init_sw[2], ["left", "right"]),
        cell(1, 5, "conveyor", "left"),
        cell(0, 5, "exit", "left", cid=bins[0][0]),
        cell(3, 5, "conveyor", "right"),
        cell(4, 5, "exit", "right", cid=bins[1][0]),
        # Right lower hub (from portal OUT at 4,3)
        cell(4, 3, "portal", "left", portal="P1", portal_out=True),
        cell(3, 3, "switch", "down", ["down", "left"]),
        cell(3, 4, "exit", "down", cid=bins[2][0]),
        # Add center-right bin_3 at (5,3)
        cell(5, 3, "exit", "right", cid=bins[3][0]),
        cell(5, 1, "obstacle", "down"),
        cell(5, 2, "obstacle", "down"),
        cell(1, 2, "obstacle", "down"),
        cell(3, 2, "obstacle", "down"),
    ]
    # Allow SW at (3,3) to also go right? No (4,3) is portal out! Connect bin_3 cleanly at (1,4)!
    cells = [c for c in cells if not (c["x"] == 5 and c["y"] in (1, 2, 3))]
    cells = [c for c in cells if not (c["x"] == 3 and c["y"] == 3)]
    cells.extend([
        cell(3, 3, "switch", "down", ["left", "down"]),
        cell(1, 4, "exit", "left", cid=bins[3][0]),
    ])
    # Route (2,5) down? Keep 4 bins neatly connected:
    # Make (2,5) SW3 -> left(bin_0) / right(bin_1); (3,3) -> down(bin_2) / left(2,3)
    # Connect bin_3 directly off SW1 or (2,3) -> (1,4):
    cells = [c for c in cells if not (c["x"] == 1 and c["y"] == 4)]
    cells = [c for c in cells if not (c["x"] == 2 and c["y"] == 5)]
    cells.extend([
        cell(2, 5, "switch", init_sw[2], ["left", "right"]),
        cell(1, 2, "obstacle", "down"),  # overwritten cleanly by dedupe below
    ])
    # Add 5th/4th bin at (4,4) directly from (4,3) -> keep clean:
    # Let's place bin_3 at (2,5) down -> (2,6)?? Even simpler: 5x6 with 4 reachable bins:
    #   bin_0 (0,5) left of (2,5)
    #   bin_1 (4,5) right of (2,5)
    #   bin_2 (3,4) down from (3,3)
    #   bin_3 (0,4) down from (0,3) via SW!
    cells = [c for c in cells if not (c["x"] == 0 and c["y"] == 3)]
    cells.extend([
        cell(0, 3, "switch", "right", ["right", "down"]),
        cell(0, 4, "exit", "down", cid=bins[3][0]),
    ])

    # Deduplicate by (x,y), last wins
    dedup = {(c["x"], c["y"]): c for c in cells}
    cells = list(dedup.values())

    slots = [(2, 0), (1, 0), (0, 0), (3, 0), (4, 0)]
    balls = []
    for i, col in enumerate(ball_colors):
        px, py = slots[i]
        bcol = "rainbow" if (rainbow_idx is not None and i == rainbow_idx) else col
        fb = freeze_pair[1] if (freeze_pair is not None and i == freeze_pair[0]) else None
        balls.append(ball(i + 1, bcol, px, py, frozen_by=fb))

    containers = [bin_(cid, col, cap, locked_by=lb) for cid, col, cap, lb in bins]
    return make_level(lvl_id, title, diff, 5, 6, cells, balls, containers,
                      target=9, tutorial=tutorial, badge=badge)


def main():
    levels = []

    # ===== WORLD 1: SWITCH BASICS (Lv 1-5) — varied winding layouts! =====
    levels.append(arch_winding_switch(
        1, "First Curve", "easy",
        ["coral", "blue", "yellow", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "yellow", 1, None), ("bin_3", "mint", 1, None)],
        ("down", "right"),
        obstacles=[(0, 2), (4, 2)],
        badge="Basics",
        tutorial="Tap switches to route each ball along the winding track!",
    ))
    levels.append(arch_winding_switch(
        2, "Split Track", "easy",
        ["mint", "coral", "purple", "yellow"],
        [("bin_0", "mint", 1, None), ("bin_1", "coral", 1, None),
         ("bin_2", "purple", 1, None), ("bin_3", "yellow", 1, None)],
        ("down", "left"),
        obstacles=[(0, 2), (4, 2)],
        badge="4 Colors",
        tutorial="Look ahead — plan both switches before balls arrive!",
    ))
    levels.append(arch_winding_switch(
        3, "Crossed Wires", "easy",
        ["blue", "yellow", "coral", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "yellow", 1, None), ("bin_3", "mint", 1, None)],
        ("right", "right"),
        obstacles=[(0, 2), (4, 2)],
        badge="Multi-Switch",
    ))
    levels.append(arch_winding_switch(
        4, "Locked Exit", "medium",
        ["purple", "mint", "coral", "yellow"],
        [("bin_0", "purple", 1, None), ("bin_1", "mint", 1, "purple"),
         ("bin_2", "coral", 1, None), ("bin_3", "yellow", 1, None)],
        ("left", "right"),
        obstacles=[(0, 2), (4, 2)],
        badge="Locked Bin",
        tutorial="Mint is locked until Purple fills! Watch your order.",
    ))
    levels.append(arch_buffer_bay(
        5, "First Buffer", "medium",
        ["coral", "blue", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "mint", 1, None)],
        init_sw=("right", "right"),
        badge="Buffer Bay",
        tutorial="Park balls in the glowing Buffer Bay, then TAP it to release! (+1 Hint Milestone)",
    ))

    # ===== WORLD 2: BUFFER JAM (Lv 6-10) — Park & Release strategy! =====
    levels.append(arch_buffer_bay(
        6, "Hold & Pass", "medium",
        ["blue", "coral", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, "coral"),
         ("bin_2", "mint", 1, None)],
        init_sw=("down", "right"),
        badge="Buffer Bay",
        tutorial="Blue arrives before Coral unlocks it — park Blue in the Buffer Bay!",
    ))
    levels.append(arch_buffer_bay(
        7, "Double Park", "medium",
        ["yellow", "coral", "mint", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "yellow", 1, "coral"),
         ("bin_2", "mint", 1, None), ("bin_3", "blue", 1, None)],
        init_sw=("down", "down"),
        extra_buffer=True,
        badge="2 Buffers",
    ))
    levels.append(arch_buffer_bay(
        8, "Queue Flip", "medium",
        ["purple", "yellow", "blue", "coral"],
        [("bin_0", "yellow", 1, None), ("bin_1", "coral", 1, None),
         ("bin_2", "purple", 1, "yellow"), ("bin_3", "blue", 1, None)],
        init_sw=("right", "right"),
        extra_buffer=True,
        badge="Order Trap",
    ))
    levels.append(arch_buffer_bay(
        9, "Tight Bay", "hard",
        ["mint", "blue", "coral", "mint"],
        [("bin_0", "blue", 1, None), ("bin_1", "mint", 2, "blue"),
         ("bin_2", "coral", 1, None)],
        init_sw=("down", "down"),
        extra_buffer=True,
        obstacles=[(0, 2), (4, 2)],
        badge="Buffer + Lock",
    ))
    levels.append(arch_buffer_bay(
        10, "Bay Master", "hard",
        ["yellow", "mint", "coral", "purple"],
        [("bin_0", "coral", 1, None), ("bin_1", "yellow", 1, "coral"),
         ("bin_2", "mint", 1, None), ("bin_3", "purple", 1, "mint")],
        init_sw=("left", "right"),
        extra_buffer=True,
        badge="Milestone",
    ))

    # ===== WORLD 3: PAINT FACTORY (Lv 11-15) — Color-changing gates! =====
    levels.append(arch_paint_factory(
        11, "Color Dip", "medium",
        ["coral", "coral"],
        "blue", "mint",
        [("bin_0", "blue", 1, None), ("bin_1", "mint", 1, None)],
        init_sw=("left", "right"),
        add_buffer=False,
        badge="Paint Gate",
        tutorial="Only Coral balls spawned! Route them through Paint Gates to change color!",
    ))
    levels.append(arch_paint_factory(
        12, "RGB Studio", "medium",
        ["yellow", "yellow", "yellow"],
        "coral", "blue",
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "yellow", 1, None)],
        init_sw=("left", "right"),
        add_buffer=True,
        badge="Paint Gate",
    ))
    levels.append(arch_paint_factory(
        13, "Mix & Hold", "medium",
        ["coral", "coral", "coral"],
        "mint", "purple",
        [("bin_0", "mint", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "coral", 1, None)],
        init_sw=("right", "down"),
        add_buffer=True,
        badge="Paint + Buffer",
        tutorial="Center lane is a Buffer Bay — hold one unpainted Coral!",
    ))
    levels.append(arch_paint_factory(
        14, "Locked Hue", "hard",
        ["blue", "blue", "blue", "blue"],
        "coral", "yellow",
        [("bin_0", "coral", 1, None), ("bin_1", "yellow", 2, "coral"),
         ("bin_2", "blue", 1, None)],
        init_sw=("right", "left"),
        add_buffer=True,
        badge="Paint + Lock",
    ))
    levels.append(arch_paint_factory(
        15, "Chroma Lab", "hard",
        ["yellow", "yellow", "coral", "yellow"],
        "mint", "purple",
        [("bin_0", "mint", 2, None), ("bin_1", "purple", 1, None),
         ("bin_2", "coral", 1, None)],
        init_sw=("left", "right"),
        add_buffer=True,
        badge="Milestone",
    ))

    # ===== WORLD 4: PORTAL MAZE (Lv 16-20) — Teleporter warps! =====
    levels.append(arch_portal_maze(
        16, "Warp Gate", "medium",
        ["coral", "blue", "yellow"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "yellow", 1, None)],
        init_sw=("down", "down"),
        badge="Portal",
        tutorial="Send Yellow into the glowing Portal to warp across the board!",
    ))
    levels.append(arch_portal_maze(
        17, "Warp Paint", "medium",
        ["blue", "coral", "coral"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "mint", 1, None)],
        paint_after_portal="mint",
        use_buffer=True,
        init_sw=("down", "down"),
        badge="Portal + Paint",
        tutorial="The right island has a Mint Paint Gate right after the Portal!",
    ))
    levels.append(arch_portal_maze(
        18, "Split Warp", "hard",
        ["purple", "yellow", "coral", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "yellow", 1, None),
         ("bin_2", "purple", 1, None), ("bin_3", "blue", 1, None)],
        use_buffer=True,
        init_sw=("left", "down"),
        badge="Portal + Buffer",
    ))
    levels.append(arch_portal_maze(
        19, "Vault Warp", "hard",
        ["mint", "coral", "yellow", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "mint", 1, "coral"),
         ("bin_2", "yellow", 1, None), ("bin_3", "blue", 1, "yellow")],
        use_buffer=True,
        init_sw=("right", "left"),
        badge="Portal + Lock",
    ))
    levels.append(arch_portal_maze(
        20, "Prism Rift", "hard",
        ["coral", "blue", "coral", "blue"],
        [("bin_0", "blue", 1, None), ("bin_1", "coral", 1, "blue"),
         ("bin_2", "purple", 2, None)],
        paint_after_portal="purple",
        use_buffer=True,
        init_sw=("down", "down"),
        badge="Milestone",
    ))

    # ===== WORLD 5: FROST & PRISM (Lv 21-25) — Frozen + Rainbow + Paint! =====
    levels.append(arch_paint_factory(
        21, "Ice Painter", "hard",
        ["coral", "coral", "coral"],
        "blue", "mint",
        [("bin_0", "blue", 1, None), ("bin_1", "mint", 1, None),
         ("bin_2", "coral", 1, None)],
        init_sw=("left", "right"),
        add_buffer=True,
        freeze_pair=(2, "blue"),
        badge="Frozen + Paint",
        tutorial="Paint Coral to Blue to thaw the frozen ball!",
    ))
    levels.append(arch_paint_factory(
        22, "Wild Prism", "hard",
        ["yellow", "yellow", "yellow"],
        "coral", "purple",
        [("bin_0", "coral", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "mint", 1, None)],
        init_sw=("left", "right"),
        add_buffer=False,
        rainbow_idx=2,
        badge="Rainbow + Paint",
        tutorial="Rainbow fits ANY unlocked bin — paint the other two first!",
    ))
    levels.append(arch_buffer_bay(
        23, "Glacier Bay", "hard",
        ["blue", "coral", "yellow", "mint"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "yellow", 1, "blue"), ("bin_3", "mint", 1, None)],
        init_sw=("left", "down"),
        extra_buffer=True,
        freeze_idx=(2, "coral"),
        badge="Frozen + Buffer",
    ))
    levels.append(arch_portal_maze(
        24, "Frozen Rift", "hard",
        ["blue", "coral", "coral", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, None),
         ("bin_2", "mint", 2, None)],
        paint_after_portal="mint",
        use_buffer=True,
        freeze_pair=(3, "coral"),
        init_sw=("down", "down"),
        badge="Frozen + Portal",
    ))
    levels.append(arch_paint_factory(
        25, "Aurora Lab", "expert",
        ["blue", "blue", "blue", "blue"],
        "coral", "mint",
        [("bin_0", "coral", 1, None), ("bin_1", "mint", 2, "coral"),
         ("bin_2", "blue", 1, None)],
        init_sw=("left", "right"),
        add_buffer=True,
        freeze_pair=(2, "coral"),
        rainbow_idx=3,
        badge="Milestone",
    ))

    # ===== WORLD 6: GRAND MASTER (Lv 26-30) — All Mechanics Combined! =====
    levels.append(arch_grand_master(
        26, "Twin Engines", "expert",
        ["coral", "coral", "coral", "coral"],
        [("bin_0", "blue", 1, None), ("bin_1", "purple", 1, None),
         ("bin_2", "purple", 1, None), ("bin_3", "blue", 1, None)],
        paint_left="blue", paint_right="purple",
        init_sw=("right", "down", "right"),
        badge="Mastery",
        tutorial="Buffer Bay + Paint Gates + Portal — combine everything!",
    ))
    levels.append(arch_grand_master(
        27, "Locked Core", "expert",
        ["coral", "coral", "coral", "coral"],
        [("bin_0", "mint", 1, None), ("bin_1", "purple", 1, "mint"),
         ("bin_2", "purple", 1, None), ("bin_3", "mint", 1, None)],
        paint_left="mint", paint_right="purple",
        init_sw=("left", "right", "right"),
        badge="Expert",
    ))
    levels.append(arch_grand_master(
        28, "Frost Engine", "expert",
        ["blue", "blue", "blue", "blue"],
        [("bin_0", "coral", 1, None), ("bin_1", "mint", 1, None),
         ("bin_2", "mint", 1, "coral"), ("bin_3", "coral", 1, None)],
        paint_left="coral", paint_right="mint",
        init_sw=("left", "down", "left"),
        freeze_pair=(2, "coral"),
        badge="Expert",
    ))
    levels.append(arch_grand_master(
        29, "Prism Maze", "expert",
        ["yellow", "yellow", "yellow", "yellow"],
        [("bin_0", "coral", 1, None), ("bin_1", "blue", 1, "coral"),
         ("bin_2", "blue", 1, None), ("bin_3", "yellow", 1, None)],
        paint_left="coral", paint_right="blue",
        init_sw=("right", "right", "right"),
        rainbow_idx=3,
        badge="Expert",
    ))
    levels.append(arch_grand_master(
        30, "Grand Chroma", "expert",
        ["coral", "coral", "coral", "coral", "coral"],
        [("bin_0", "blue", 2, None), ("bin_1", "purple", 1, "blue"),
         ("bin_2", "purple", 1, None), ("bin_3", "blue", 1, "purple")],
        paint_left="blue", paint_right="purple",
        init_sw=("right", "down", "right"),
        freeze_pair=(2, "blue"),
        rainbow_idx=4,
        badge="FINALE",
        tutorial="The ultimate CHROMA FLOW puzzle — prove your mastery!",
    ))

    # Clean up unreachable bin_3 caps of 0 on Level 1 & 3 (keep all declared bins meaningful)
    for l in levels:
        l["containers"] = [c for c in l["containers"] if c["capacity"] > 0]
        valid_ids = {c["id"] for c in l["containers"]}
        for c in l["cells"]:
            if c.get("type") == "exit" and c.get("containerId") not in valid_ids:
                c["type"] = "obstacle"
                c.pop("containerId", None)

    out_path = os.path.join(
        os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
        "assets", "levels", "levels.json"
    )
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"version": 2, "levels": levels}, f, indent=2)
    print(f"Wrote {len(levels)} v2.0 levels to {out_path}")


if __name__ == "__main__":
    main()
