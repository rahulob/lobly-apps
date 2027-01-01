# Lobly apps

Apps for Lobly OS, firmware for the Seeed reTerminal Sticky. On the device, open Apps or Games, then Not installed, and tap one to download it to the SD card.

| App | |
| --- | --- |
| Calculator | Sums with the keypad |
| Flashcards | Study Anki decks (`.apkg`) from the SD card |
| Pomodoro | 25 minutes of focus, then a break |

| Game | |
| --- | --- |
| 2048 | Swipe to join equal tiles |
| Dice | Roll up to six dice, d4 to d20 |
| Minesweeper | Find the mines; hold a square to flag it |
| Sokoban | Push the boxes onto their spots in 60 levels, with undo, restart and your fewest moves. The levels are made by `tools/make_sokoban.py`, which checks that each one can be solved, so they are free to share |
| Sudoku | Three levels, with notes, a clock that stops while you are away, and your best and average times |
| Whodunit | 400 numbered cases in four levels, from Noob to Mastermind: read the clues, mark the table (a yes crosses out the rest of its row and column), name the culprit |
| Wordle | Find the five-letter word in six tries, with your numbers on its first page (folder `dailyword`) |
| Word Ladder | Get from one word to another, one letter at a time; letters already in place are underlined, with your numbers on its first page |

## Change or add an app

Each folder is one app: `app.json` describes it, `main.lua` is the code (Lua 5.4).

1. Change the code, and raise `version` in `app.json`. The device offers an update only for a higher version.
2. Run `lua tests/test.lua`.
3. Run `python3 tools/make_catalog.py`, which puts the icon in `app.json`, copies the code in `shared` into the games that use it, and writes `catalog.json`.
4. Push to `main`. GitHub can take about 5 minutes to serve the new files.

`api` in `app.json` is the version of the `lobly` functions that the app needs. 1 came with Lobly OS 0.2.0. 2 came with 0.3.0 and adds `swipe`, `hold` and more exact numbers. 3 comes with 0.4.0 and adds files of the app's own and text in the reading font. 0.5.0 adds `lobly.fonts()` and `lobly.book_font()`; an app can check for them and still run on 0.4.0.

`type` is `app` or `game`, and decides where the device lists it. Lobly OS before 0.4.0 lists everything under Apps.

The icon is the picture in `icons/<folder>.txt`: 24 lines of 24 characters, `#` for black and `.` for white. The device draws it at twice that size.

## Word games

Wordle and Word Ladder carry their puzzles in the code, so they need no Wi-Fi. Each new game picks one at random, and none comes back before all were played. The choice, the score and the keyboard are in `shared/words.lua`: change them there, not in the games.

`tools/make_words.py` made the word lists from SCOWL (`licenses/SCOWL.txt`). A save names a puzzle by its place in the list, so add new ones at the end.

## Flashcards

It opens the `.apkg` files that [Anki](https://apps.ankiweb.net) exports, in the current and the older format. Copy them into the `flashcards` folder on the SD card. The app is not part of Anki and has nothing to do with its makers.

- The first time a deck opens, its database is unpacked from the file and stays on the card. The notes are read from it when a card is shown.
- Progress is kept on the device, in a file of its own for each deck. Progress that Anki exported with the deck is taken over once. A newer export with the same name adds its new cards, and progress made here stays. Nothing goes back to Anki.
- Cards come back with Anki's older method, SM-2, and its usual settings: steps of 1 and 10 minutes, 20 new cards a day (can be changed for each deck), up to 200 reviews a day.
- The Font button on the list of decks picks the font of the cards, apart from the reading font. It needs Lobly OS 0.5.0; before that, cards use the reading font.
- Cards are shown as text. Pictures appear as `[image]`, and sound, colours and card styles are left out. Subdecks are studied together.

`tests/decks` holds a small deck in both formats, without its zip.
