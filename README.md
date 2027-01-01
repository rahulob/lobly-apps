# Lobly apps

Apps for Lobly OS, firmware for the Seeed reTerminal Sticky. On the device, open Apps or Games, then Not installed, and tap one to download it to the SD card.

| App | |
| --- | --- |
| Calculator | Sums with the keypad |
| Pomodoro | 25 minutes of focus, then a break |

| Game | |
| --- | --- |
| 2048 | Swipe to join equal tiles |
| Daily Word | A five-letter word each day, with a calendar of past ones |
| Dice | Roll up to six dice, d4 to d20 |
| Minesweeper | Find the mines; hold a square to flag it |
| Sudoku | Three levels, with notes |
| Whodunit | Read the clues, mark the grid, name the culprit |
| Word Ladder | Change one letter at a time; a new ladder each day |

## Change or add an app

Each folder is one app: `app.json` describes it, `main.lua` is the code (Lua 5.4).

1. Change the code, and raise `version` in `app.json`. The device offers an update only for a higher version.
2. Run `lua tests/test.lua`.
3. Run `python3 tools/make_catalog.py`, which puts the icon in `app.json`, copies the code in `shared` into the games that use it, and writes `catalog.json`.
4. Push to `main`. GitHub can take about 5 minutes to serve the new files.

`api` in `app.json` is the version of the `lobly` functions that the app needs. 1 came with Lobly OS 0.2.0. 2 came with 0.3.0 and adds `swipe`, `hold` and more exact numbers.

`type` is `app` or `game`, and decides where the device lists it. Lobly OS before 0.4.0 lists everything under Apps.

The icon is the picture in `icons/<folder>.txt`: 24 lines of 24 characters, `#` for black and `.` for white. The device draws it at twice that size.

## Daily puzzles

Daily Word and Word Ladder carry their puzzles in the code, so they need no Wi-Fi. The first puzzle is for 1 January 2026. Once the list is used up, it starts again. The calendar and the keyboard are in `shared/daily.lua`: change them there, not in the games.

Before Lobly OS 0.4.0 an app cannot tell the time zone, so there the day changes at midnight UTC.

`tools/make_words.py` made the word lists from SCOWL (`licenses/SCOWL.txt`). Do not run it again for a game that people already play: it would change the puzzles of past days.
