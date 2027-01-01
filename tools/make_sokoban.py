"""Make the Sokoban levels: random rooms, boxes pulled back from their goals as far as
they go, and a solver that checks each level and counts its fewest pushes. Every level
is made here, so the game can be shared freely. It writes them into sokoban/main.lua:

    python3 tools/make_sokoban.py
"""

import random
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

DIRS = [(0, -1), (1, 0), (0, 1), (-1, 0)]


def room(rng, w, h, wall_chance):
    """A room of w by h with a wall around it and some walls inside, all floor joined."""
    while True:
        grid = [["#"] * w for _ in range(h)]
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                grid[y][x] = "#" if rng.random() < wall_chance else " "
        floor = [(x, y) for y in range(h) for x in range(w) if grid[y][x] == " "]
        if not floor:
            continue
        # Keep the largest joined part
        seen, best = set(), []
        for start in floor:
            if start in seen:
                continue
            part, queue = [], deque([start])
            seen.add(start)
            while queue:
                x, y = queue.popleft()
                part.append((x, y))
                for dx, dy in DIRS:
                    n = (x + dx, y + dy)
                    if n not in seen and grid[n[1]][n[0]] == " ":
                        seen.add(n)
                        queue.append(n)
            if len(part) > len(best):
                best = part
        keep = set(best)
        for (x, y) in floor:
            if (x, y) not in keep:
                grid[y][x] = "#"
        return grid, sorted(keep)


def reach(grid, boxes, player):
    """The cells the player can walk to, and the smallest of them as a name for the region."""
    seen, queue = {player}, deque([player])
    while queue:
        x, y = queue.popleft()
        for dx, dy in DIRS:
            n = (x + dx, y + dy)
            if n not in seen and grid[n[1]][n[0]] != "#" and n not in boxes:
                seen.add(n)
                queue.append(n)
    return seen, min(seen)


def farthest(grid, goals, player, limit=200000):
    """Pull the boxes back from the goals: the state that needs the most pushes."""
    boxes = frozenset(goals)
    # The player may finish anywhere, so start from every region around the goals
    dist, queue = {}, deque()
    for y, row in enumerate(grid):
        for x, c in enumerate(row):
            if c != "#" and (x, y) not in boxes:
                _, region = reach(grid, boxes, (x, y))
                if (boxes, region) not in dist:
                    dist[(boxes, region)] = 0
                    queue.append((boxes, (x, y)))
    best = (0, boxes, player)
    while queue and len(dist) < limit:
        boxes, player = queue.popleft()
        cells, region = reach(grid, boxes, player)
        d = dist[(boxes, region)]
        off = sum(1 for b in boxes if b not in goals)
        if off == len(goals) and d > best[0]:
            best = (d, boxes, player)
        for (x, y) in cells:
            for dx, dy in DIRS:
                box = (x + dx, y + dy)
                back = (x - dx, y - dy)
                if box in boxes and grid[back[1]][back[0]] != "#" and back not in boxes:
                    moved = frozenset(boxes - {box} | {(x, y)})
                    _, r = reach(grid, moved, back)
                    if (moved, r) not in dist:
                        dist[(moved, r)] = d + 1
                        queue.append((moved, back))
    return best


def solve(grid, goals, boxes, player, limit=400000):
    """The fewest pushes that solve it, or None."""
    goals = frozenset(goals)
    boxes = frozenset(boxes)
    _, region = reach(grid, boxes, player)
    dist = {(boxes, region): 0}
    queue = deque([(boxes, player)])
    while queue and len(dist) < limit:
        boxes, player = queue.popleft()
        cells, region = reach(grid, boxes, player)
        d = dist[(boxes, region)]
        if boxes == goals:
            return d
        for (x, y) in cells:
            for dx, dy in DIRS:
                box = (x + dx, y + dy)
                to = (x + 2 * dx, y + 2 * dy)
                if box in boxes and grid[to[1]][to[0]] != "#" and to not in boxes:
                    moved = frozenset(boxes - {box} | {to})
                    _, r = reach(grid, moved, box)
                    if (moved, r) not in dist:
                        dist[(moved, r)] = d + 1
                        queue.append((moved, box))
    return None


def trim(rows):
    """Drop rows and columns of wall that touch no floor."""
    h, w = len(rows), len(rows[0])
    def near_floor(x, y):
        return any(0 <= x + dx < w and 0 <= y + dy < h and rows[y + dy][x + dx] != "#"
                   for dx in (-1, 0, 1) for dy in (-1, 0, 1))
    out = []
    for y in range(h):
        out.append("".join(rows[y][x] if near_floor(x, y) else " " for x in range(w)))
    while out and not out[0].strip(" "):
        out.pop(0)
    while out and not out[-1].strip(" "):
        out.pop()
    out = [r.rstrip() for r in out]
    lead = min(len(r) - len(r.lstrip(" ")) for r in out)
    return [r[lead:] for r in out]


def level(rng, boxes_n, size, wall_chance, min_push, max_push):
    for _ in range(400):
        w, h = rng.choice(size), rng.choice(size)
        grid, floor = room(rng, w, h, wall_chance)
        if len(floor) < boxes_n * 4 + 6 or len(floor) > 40:
            continue
        cells = floor[:]
        rng.shuffle(cells)
        goals = cells[:boxes_n]
        player = cells[boxes_n]
        pushes, boxes, player = farthest(grid, set(goals), player)
        if not (min_push <= pushes <= max_push):
            continue
        assert solve(grid, goals, boxes, player) == pushes
        rows = []
        for y in range(h):
            row = ""
            for x in range(w):
                c = grid[y][x]
                p = (x, y)
                if c == "#":
                    row += "#"
                elif p in boxes:
                    row += "*" if p in goals else "$"
                elif p == player:
                    row += "+" if p in goals else "@"
                else:
                    row += "." if p in goals else " "
            rows.append(row)
        return trim(rows), pushes
    raise RuntimeError("no level")


def main():
    rng = random.Random(2027)
    tiers = [  # boxes, room sizes, walls, pushes
        (2, [6, 7], 0.18, 8, 30),
        (3, [7, 8], 0.2, 14, 60),
        (4, [8, 9], 0.2, 20, 90),
    ]
    out = []
    for boxes_n, size, walls, lo, hi in tiers:
        found = []
        while len(found) < 20:
            rows, pushes = level(rng, boxes_n, size, walls, lo, hi)
            if rows not in [f[0] for f in found]:
                found.append((rows, pushes))
        found.sort(key=lambda f: f[1])
        for rows, pushes in found:
            out.append((rows, pushes))
            sys.stderr.write(f"{boxes_n} boxes, {pushes} pushes, {len(rows[0])}x{len(rows)}\n")
    # One level a line, its rows joined by "/", and its fewest pushes after a space
    lines = "\n".join("/".join(rows) + " " + str(pushes) for rows, pushes in out)
    path = ROOT / "sokoban" / "main.lua"
    text = path.read_text(encoding="utf-8")
    text = re.sub(r"(local LEVELS = \[\[\n).*?(\n\]\])", lambda m: m[1] + lines + m[2], text, flags=re.S)
    path.write_text(text, encoding="utf-8")

main()
