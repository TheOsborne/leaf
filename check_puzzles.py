"""Checks puzzles.json and prints the odds. Run after editing puzzles: python3 check_puzzles.py"""
import json
from functools import lru_cache
from itertools import product
from pathlib import Path

data = json.loads(Path(__file__).with_name("puzzles.json").read_text())
GODS, PUZZLES = data["gods"], data["puzzles"]
PLAYS = list(product((0, 1), (2, 3), (0, 1), (0, 1)))  # left pick, right pick, cut left, cut right


def safe(moods, pick):
    """A hand is safe if its god isn't wrathful and the god it skipped isn't jealous."""
    return moods[pick] != "W" and moods[pick ^ 1] != "J"


def odds(p, left, right, cut_l, cut_r):
    if not {GODS.index(s) for s in p["need"]} <= {left, right}:
        return 0
    good = sum((cut_l or safe(m, left)) and (cut_r or safe(m, right)) for m in p["moods"])
    return good / len(p["moods"])


def win_chance(veins, max_cuts=2):
    """Best possible chance to finish, for a player who cuts at most max_cuts per round."""
    @lru_cache(None)
    def go(i, l, r, leaves):
        if leaves == 0 or (l + r == 0 and i < len(PUZZLES)):  # the last round may take the last vein
            return 0
        if i == len(PUZZLES):
            return 1
        best = 0
        for a, b, cl, cr in PLAYS:
            if cl > l or cr > r or cl + cr > max_cuts:
                continue
            o = odds(PUZZLES[i], a, b, cl, cr)
            best = max(best, o * go(i + 1, l - cl, r - cr, leaves)
                       + (1 - o) * go(i + 1, l - cl, r - cr, leaves - 1))
        return best
    return go(0, veins, veins, data["leaves"])


assert len(PUZZLES) == 10
assert safe("JWCC", 0) and not safe("JWCC", 1) and not safe("JCCC", 1) and not safe("JJCC", 0)
for n, p in enumerate(PUZZLES, 1):
    assert set(p["need"]) <= set(GODS) and all(len(m) == 4 and set(m) <= set("CWJ") for m in p["moods"])
    by_cuts = [max(odds(p, *x) for x in PLAYS if x[2] + x[3] == c) for c in (0, 1, 2)]
    assert by_cuts[2] == 1, f"puzzle {n} can't be solved even with two cuts"
    print(n, "+".join(p["need"]) or "anyone", " 0/1/2 cuts:", *(f"{o:.0%}" for o in by_cuts))
for v in (2, 3, 4, 5):
    print(f"{v} veins per hand: best play {win_chance(v):.0%}, never cutting {win_chance(v, 0):.0%}")
