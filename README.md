# Message For You, Sir!

*A notepad for World of Warcraft: Forever that reminds you what you planned to do next.*

By **Mother_Screng**

You log out meaning to train journeyman riding, sell the linen and finish that Hyjal chain. A week later you log back in and have no idea. **Message For You, Sir!** gives every character a page of notes, plus one shared account page, and puts them in front of you when you log in and when you log out.

## Features

- **One page per character, plus an account page** shared by all your characters, in one window.
- **Pops up when you log out or exit**, next to the 20-second countdown, so you can jot down your plan. It never covers Blizzard's Cancel button.
- **Pops up when you log in**, automatically, but only if you have notes waiting.
- **Read and edit any of your characters' pages** from a dropdown (characters appear once they've logged in with the addon).
- **Undo** button and `/mfys undo` for every change this session. `/mfys revert` puts everything back to how it was when you logged in (for when the cat walks across the keyboard).
- **Safe paste**: copy text from a web page, Alt-Tab back and paste. It's cleaned to plain text.
- **Combat safe**: closes itself (saving your text) the moment combat starts.
- Draggable, resizable window that follows your UI Scale.

## Install

Download the release and unzip the `MessageForYouSir` folder into the `Interface\AddOns\` folder of your WoW Forever install (the game-version folder inside `World of Warcraft` that contains `Interface` and `WTF`).

## Commands

| Command | What it does |
|---|---|
| `/mfys` | Open or close the notepad |
| `/mfys options` | Settings (also in Game Menu > Options > AddOns) |
| `/mfys undo` | Step back one change (this session only) |
| `/mfys revert` | Put all pages back to how they were at login |
| `/mfys revert acct` / `/mfys revert character` | Just that page |
| `/mfys delete character` / `account` / `both` / `all` | Clear pages (asks first) |
| `/mfys delete character <name>` | Remove another character from the addon |
| `/mfys list` | Your characters and how many notes each has |
| `/mfys login on` / `off` / `auto` | Login pop-up for this character |
| `/mfys logout on` / `off` | Logout & Exit Game pop-up for this character |
| `/mfys reset` | Put the window back in its default spot |
| `/mfys save` | Save to disk now (reloads your interface) |
| `/mfys help` | Show the command list |

Notes are typed into the window, not after `/mfys`. `/mfys buy arrows` tells you how to open the page instead.

## Known design choices & limitations

- **`/mfys` does nothing during combat**, on purpose, with no message. The notepad also closes itself when combat starts, saving what you typed.
- **It can't pause the logout timer.** Blizzard doesn't allow addons to. If you need more time, click Blizzard's **Cancel** and the notepad stays open.
- **Logging out in an inn or city** is instant, so the notepad may not get a chance to appear.
- **Crashes, Alt-F4 and power cuts** lose anything typed since your last logout or `/reload`. WoW only saves addon data at those moments. Use `/mfys save` after writing something important.
- **Undo only covers the current session.** It resets at login and `/reload`.
- **Characters must log in once** with the addon installed before they appear in the dropdown.
- **Two game clients on one account:** whichever logs out last can overwrite notes changed on the other.
- **The `|` character** shows as `¦`, because `|` is WoW's text-formatting code.

## Settings

Per character:
- **Login pop-up:** Auto (default, only when there are notes), Always, Never.
- **Logout / Exit Game pop-up:** On (default) or Off.

One button copies your settings to all your characters.

## License

Copyright (C) 2026 Mother_Screng. GPL v3 (or later). See [LICENSE](LICENSE) for the full text.
