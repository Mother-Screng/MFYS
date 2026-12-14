# Message For You, Sir! — Design (v0.1.0)

A notepad for World of Warcraft: Forever that helps players remember what they planned to do next. Every decision below was agreed during design; "why" notes are kept where the reason isn't obvious.

## Platform

- Game: World of Warcraft: Forever, interface `16001`.
- Forever runs the modern (Midnight) addon API, including **secret values**. Everything read from the game goes through `issecretvalue` guards; nothing branches on a value that could be secret.

## Command

- One slash command: `/mfys`. Bare `/mfys` opens/closes the notepad.
- Anything after `/mfys` is a **command, never note text**. Unknown words print:
  `'buy' isn't a command - type /mfys to open your page, or /mfys help.`
- **In combat every `/mfys` command silently does nothing** (no message, no window).

| Command | What it does |
|---|---|
| `/mfys` | Open / close the notepad |
| `/mfys options` | Options panel (also gear button, and Game Menu > Options > AddOns) |
| `/mfys undo` | Step back one change |
| `/mfys revert` | All pages back to how they were at login (or last `/reload`) |
| `/mfys revert acct` / `revert character` | Just that page |
| `/mfys delete character` / `account` / `both` / `all` | Clear pages (Yes/No; "all" also needs DELETE typed) |
| `/mfys delete character <name>` | Remove another character entirely (page + settings) |
| `/mfys list` | Known characters and their note counts |
| `/mfys login on/off/auto`, `/mfys logout on/off` | Pop-up settings for this character |
| `/mfys reset` | Default window position and size |
| `/mfys save` | Save to disk now (`/reload`) |
| `/mfys help` | Command list |

## The page

- Free text, like paper. Two sections in one window:
  - **Top:** a dropdown that starts on the character you're playing and lists every character that has logged in with the addon (class colour, level, class, realm). Any of them can be viewed and edited.
  - **Bottom:** the account page, always shown.
- Only characters that have logged in with the addon exist. No adding by name. (The API has no character list outside character select.) Use the account page if needed.
- To put the same note on several characters: copy, switch the dropdown, paste.
- Copy/paste works normally. Typed and pasted text is cleaned: plain text only, `|` becomes `¦` (the game's escape character would garble text), line endings normalised, tabs to spaces, invisible control characters removed, 10,000 characters per page.
- Every keystroke is written into the saved data immediately; the game writes it to disk at logout, `/reload` or exit.
- Pages are stored under the character's permanent GUID; the name is a display label.
- Opening the window never takes the keyboard. Click into a page to type. Escape while typing saves and closes; Tab jumps between the two pages.

## Window

- Draggable, resizable (bottom-right grip), can't be pushed off-screen.
- Position is stored as a fraction of the screen; size in UI units (follows UI Scale). Shared by all characters. `/mfys reset` or the options button restores the default (centred, a little below the middle).
- Drawn in the MEDIUM strata, below Blizzard's dialogs.

## Undo and revert

- Undo button greys out when there's nothing to undo and lights up as soon as you type.
- One step = one typing session (focus in until focus out), one delete, or one revert. Last in, first out. Pressing Undo mid-typing puts that page back to how it was when you started typing.
- History is per session: cleared at login and `/reload`. No redo (deliberately: this is a shopping list, not an essay).
- Revert restores pages to the login snapshot. It asks first and is itself undoable.

## Pop-ups

- **Login:** real logins only (not `/reload`, not loading screens). Waits 1.5 s; if you're in combat, waits until combat ends. Never takes the keyboard.
- **Log Out and Exit Game** (same setting): shows next to Blizzard's 20-second countdown. The addon cannot pause or cancel that timer (`CancelLogout` is protected). If the window would overlap the dialog it moves below it for that pop-up only, so Cancel and Exit Now stay clickable. If you cancel, the window stays open.
- Automatic pop-ups always show the character you're playing; an empty section collapses to a "click to write" line. If both pages are empty, both are shown as a prompt to write.
- **Combat start:** the typing session is saved as an undo step, the keyboard is released, the window closes. It does not reopen afterwards.

## Settings (per character)

- Logout: **On** by default. Login: **Auto** by default (shows only if this character's page or the account page has notes). On/Off chosen explicitly always sticks.
- Options panel can copy this character's login/logout settings to all known characters. New characters start with the defaults.

## Known limits (accepted)

- Instant logout in inns/cities may be too quick for the page to show.
- Alt-F4, crashes, power cuts: changes since the last logout/`/reload` are lost. `/mfys save` forces a save. The game keeps a `.bak` of the saved file.
- Internet/server disconnects are expected to save normally (the client returns to the login screen) — to be confirmed in testing.
- Two clients on one account: whichever logs out last overwrites the other's changes.

## Saved data

```lua
MFYS_DB = {
  schema  = 1,
  account = { text = "" },
  chars   = { ["Player-…"] = { name, realm, className, classFile, level, lastSeen,
                               text, settings = { login = "auto", logout = "on" } } },
  window  = { x = 0.5, y = 0.42, w = 460, h = 520 },
}
```
