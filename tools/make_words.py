"""Write the word lists of Word Guess and Word Ladder into their main.lua.

The words come from SCOWL (licenses/SCOWL.txt), in Debian's package "scowl":

    python3 tools/make_words.py /usr/share/dict/scowl

The same SCOWL gives the same lists. A save names a puzzle by its place in the
list, so add new ones at the end instead of changing the order.
"""

import random
import re
import sys
from collections import deque
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCOWL = Path(sys.argv[1])

# Not fit for a puzzle, or not words people would think of
UNKIND = """bitch whore horny penis semen sperm boobs booby butte moron idiot bigot nappy paddy gypsy lynch queer
slave pussy enema bosom bawdy fagot fatty loony negro kinky thong groin penal slang crass rabid vomit death slain
abort hussy sissy lemme gimme gonna wanna kinda sorta dunno franc maria harry delta datum flied fiver menus gurus
iamb unman laxer mamma levee saris radii fungi cacti taxis junta infix retch rummy tepee suing tying vying eking cuing
ruing awing icing axing acing aping erode undid uteri fetus feted fiche filet karat kayak tonne veld wryer shyer
muter nuder odder parch crepe lamer saner sager viler apter bluer barer baser surer purer ruder rifer riser weest
sorer paler dimer huger haler riper gayer rawer rarer wiser wider freer truer slier drier dryer coyer cuter latch
damn hell crap shit piss tits cock dick cunt slut fuck rape anal anus porn dyke homo kike spic coon wank turd twat
arse fart poop pimp scum dope drug kill dead gore cums jism smut puke suck sexy nude boob butt hoes dago gook hick
fags fagot wops jews chink spick whop pube puss lewd lust orgy""".split()
NEVER = """fuck shit cunt kike spic dago gook dyke fags wops coon twat wank negro fagot chink spick homos darky
kikes spics dykes coons dagos gooks wanks twats cunts fucks shits homo jism pubes""".split()


def load(length, size):
    words = set()
    for spelling in ("english", "american") + (("british",) if size > 60 else ()):
        for path in SCOWL.glob(f"{spelling}-words.*"):
            if int(path.suffix[1:]) <= size:
                words.update(re.findall(rf"^[a-z]{{{length}}}$", path.read_text(encoding="latin-1"), re.M))
    return words - set(NEVER)


def is_inflected(word, shorter):
    if word.endswith("s") and not word.endswith(("ss", "us", "is")):
        return True
    return word.endswith("ed") and any(stem in shorter for stem in (word[:-1], word[:-2], word[:-3]))


def neighbours(words):
    groups = {}
    for word in words:
        for i in range(len(word)):
            groups.setdefault(word[:i] + "_" + word[i + 1:], []).append(word)
    return {
        word: sorted(other for i in range(len(word)) for other in groups[word[:i] + "_" + word[i + 1:]] if other != word)
        for word in words
    }


def distances(start, near):
    found = {start: 0}
    queue = deque([start])
    while queue:
        word = queue.popleft()
        for other in near[word]:
            if other not in found:
                found[other] = found[word] + 1
                queue.append(other)
    return found


def put(app, name, value):
    path = ROOT / app / "main.lua"
    text, count = re.subn(rf'^local {name} = ".*"$', f'local {name} = "{value}"', path.read_text(encoding="utf-8"), flags=re.M)
    if count != 1:
        raise ValueError(f"{path}: needs one line with {name}")
    path.write_text(text, encoding="utf-8")


rng = random.Random(1877)

shorter = load(4, 70) | load(3, 70)
answers = sorted(word for word in load(5, 35) if not is_inflected(word, shorter) and word not in UNKIND)
rng.shuffle(answers)
guesses = sorted(load(5, 70) | set(answers))
put("dailyword", "ANSWERS", "".join(answers))
put("dailyword", "WORDS", "".join(guesses))

# The shortest way must go over common words only, and no rare word may shorten it.
steps = load(4, 70)
common = {word for word in load(4, 35) if word not in UNKIND}
ends = sorted(word for word in common if not is_inflected(word, load(3, 70)))
near_common, near_all = neighbours(common), neighbours(steps)
rng.shuffle(ends)
ladders, used = [], {}
while len(ladders) < 2000:
    start = rng.choice(ends)
    from_start = distances(start, near_common)
    real = distances(start, near_all)
    goals = [w for w in ends if 4 <= from_start.get(w, 0) <= 6 and real[w] == from_start[w] and used.get(w, 0) < 4]
    if used.get(start, 0) >= 4 or not goals:
        continue
    goal = rng.choice(goals)
    way = [goal]
    while way[-1] != start:
        way.append(rng.choice([w for w in near_common[way[-1]] if from_start.get(w) == from_start[way[-1]] - 1]))
    way.reverse()
    used[start] = used.get(start, 0) + 1
    used[goal] = used.get(goal, 0) + 1
    ladders.append("".join(way))
put("ladder", "LADDERS", " ".join(ladders))
put("ladder", "WORDS", "".join(sorted(steps)))
print(f"{len(answers)} words to find from {len(guesses)}; {len(ladders)} ladders over {len(steps)} words")
