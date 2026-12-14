# Message For You, Sir!

**Never forget what you were going to do next.**

You logged out planning to train riding, sell the linen and finish that quest chain. A week later... nothing. *Message For You, Sir!* gives each character a page of notes, plus a shared account page, and shows them to you when you log out and when you log back in.

## Features

- **A page for every character, plus an account page** shared by all of them.
- **Pops up at Log Out and Exit Game**, right next to the countdown, so you can write down your plan. It never covers the Cancel button.
- **Pops up at login** when you have notes waiting (Auto), or always, or never. Your choice, per character.
- **Look at and edit any of your characters' pages** from a dropdown.
- **Undo** for everything you change this session, and **Revert** to put it all back the way it was when you logged in.
- **Paste from your browser**: Alt-Tab, Ctrl+V. It's cleaned to plain text.
- **Closes itself when combat starts**, saving what you typed.
- Drag it, resize it, and it follows your UI Scale.

## Getting started

Type **/mfys** to open your notepad. Type **/mfys help** for all commands, or **/mfys options** for settings.

## Known design choices & limitations

- **/mfys is ignored during combat**, by design, with no message.
- **Addons can't pause the logout countdown.** Click Blizzard's Cancel if you need more time; the notepad stays open.
- **Instant logout in inns and cities** may be too quick for the notepad to appear.
- **WoW only saves addon data at logout, /reload or exit.** A crash or power cut loses changes since then. **/mfys save** saves now.
- **Undo covers the current session only.**
- **Characters appear in the dropdown after logging in once** with the addon installed.
- **Running two game clients on one account:** the one that logs out last can overwrite the other's notes.
- **The | character shows as ¦**, because | is WoW's formatting code.

By Mother_Screng. Licensed under the GNU GPL v3.

*Message for you, sir!*
