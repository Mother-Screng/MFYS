# In-game test checklist (v0.2.1)

Turn on Lua errors first: `/console scriptErrors 1`. If anything errors, copy the whole error text back.

## Things the documentation couldn't tell us (most important)

1. **Logout pop-up:** stand outside a city, Game Menu > Log Out. Does the notepad appear next to the countdown, below the dialog, with Cancel clickable? Click Cancel: does the notepad stay open?
2. **Exit Game:** same test with Game Menu > Exit Game. Are both Exit Now and Cancel clear?
3. **Inn logout:** log out inside an inn. Does the notepad flash up, or not appear at all? (Either is accepted. Just tell me which.)
4. **Login in combat:** log out next to a hostile mob, wait, log back in while it attacks. The pop-up should wait until combat ends.
5. **Options panel:** `/mfys options` and the gear button. Does the panel open on the right page?
6. **Disconnect:** write a note, unplug the network (or disable Wi-Fi) and let the game disconnect. Log back in. Is the note there?
7. **Character dropdown:** does it open a list, show class colours, and switch pages?

## Everyday checks

- `/mfys` opens and closes; Escape closes; the X closes.
- Type on both pages, `/reload`, reopen: text is still there.
- Undo button: grey at first, lights up as you type, puts the page back.
- Paste a few lines from a browser (Alt-Tab, Ctrl+V), including a `|` character.
- Drag and resize the window; log in another character: same position and size.
- Start a fight while typing: the window closes and Undo brings back the state before you started typing.
- `/mfys buy arrows`: should print the "isn't a command" hint.
- `/mfys delete account` then `/mfys undo`.
- `/mfys delete all`: the Delete button stays disabled until you type DELETE.
- `/mfys revert`: puts pages back to how they were at login; `/mfys undo` reverses it.
- `/mfys list`, `/mfys reset`, `/mfys save`.
- During combat, `/mfys` (anything) does nothing at all.
