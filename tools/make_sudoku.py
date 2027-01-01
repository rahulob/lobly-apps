"""Print the puzzle list for sudoku/main.lua.

Each line holds a level's puzzles as 81 letters: the solution's digit, as a-i
when it is shown from the start and as A-I when the player has to find it.
Every puzzle has one solution.
"""

import random

UNITS = [[r * 9 + c for c in range(9)] for r in range(9)]
UNITS += [[r * 9 + c for r in range(9)] for c in range(9)]
UNITS += [[(b // 3 * 3 + k // 3) * 9 + b % 3 * 3 + k % 3 for k in range(9)] for b in range(9)]
PEERS = [set().union(*(u for u in UNITS if i in u)) - {i} for i in range(81)]


def solutions(cells, limit, rng=None):
    """Return up to `limit` full grids."""
    best, options = None, None
    for i in range(81):
        if cells[i]:
            continue
        free = set(range(1, 10)) - {cells[p] for p in PEERS[i]}
        if best is None or len(free) < len(options):
            best, options = i, free
            if len(free) < 2:
                break
    if best is None:
        return [cells[:]]
    found = []
    options = sorted(options)
    if rng:
        rng.shuffle(options)
    for value in options:
        cells[best] = value
        found += solutions(cells, limit - len(found), rng)
        if len(found) >= limit:
            break
    cells[best] = 0
    return found


def needs_guess(cells):
    """True when filling in forced digits alone does not solve it."""
    cells = cells[:]
    progress = True
    while progress:
        progress = False
        free = {i: set(range(1, 10)) - {cells[p] for p in PEERS[i]} for i in range(81) if not cells[i]}
        for i, options in free.items():
            if len(options) == 1:
                cells[i], progress = options.pop(), True
                break
        if progress:
            continue
        for unit in UNITS:
            for value in range(1, 10):
                places = [i for i in unit if i in free and value in free[i]]
                if len(places) == 1:
                    cells[places[0]], progress = value, True
                    break
            if progress:
                break
    return 0 in cells


def puzzle(rng, givens, hard):
    while True:
        solution = solutions([0] * 81, 1, rng)[0]
        cells = solution[:]
        order = list(range(81))
        rng.shuffle(order)
        for i in order:
            if sum(map(bool, cells)) <= givens:
                break
            value, cells[i] = cells[i], 0
            if len(solutions(cells[:], 2)) > 1 or (not hard and needs_guess(cells)):
                cells[i] = value
        if sum(map(bool, cells)) <= givens + (2 if hard else 1) and needs_guess(cells) == hard:
            return "".join(chr((97 if cells[i] else 65) + solution[i] - 1) for i in range(81))


if __name__ == "__main__":
    rng = random.Random(2027)
    for name, givens, hard in (("easy", 40, False), ("medium", 31, False), ("hard", 26, True)):
        print(f"  {name} = {{")
        for _ in range(16):
            print(f'    "{puzzle(rng, givens, hard)}",')
        print("  },")
