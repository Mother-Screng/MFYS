# Tests

`harness.lua` fakes just enough of the WoW API to exercise the addon's logic (undo, revert, delete, slash commands, pop-up rules, paste clean-up) in plain Lua 5.1. It can't test how the window looks in-game; see `TESTING.md` for that. WoW never loads this folder.

From the addon folder:

    lua5.1 tests/harness.lua .
    luacheck .
