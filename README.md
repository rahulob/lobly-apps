# Lobly apps

Apps for Lobly OS, firmware for the Seeed reTerminal Sticky. On the device, open Apps > Not installed and tap an app to download it to the SD card.

| App | |
| --- | --- |
| Calculator | Sums with the keypad |
| 2048 | Swipe to join equal tiles |
| Minesweeper | Find the mines; hold a square to flag it |
| Sudoku | Three levels, with notes |
| Dice | Roll up to six dice, d4 to d20 |
| Pomodoro | 25 minutes of focus, then a break |

## Change or add an app

Each folder is one app: `app.json` describes it, `main.lua` is the code (Lua 5.4).

1. Change the code, and raise `version` in `app.json`. The device offers an update only for a higher version.
2. Run `lua tests/test.lua`.
3. Run `python3 tools/make_catalog.py`, which writes `catalog.json`.
4. Push to `main`. GitHub can take about 5 minutes to serve the new files.

`api` in `app.json` is the version of the `lobly` functions that the app needs. 1 came with Lobly OS 0.2.0. 2 came with 0.3.0 and adds `swipe`, `hold` and more exact numbers.
