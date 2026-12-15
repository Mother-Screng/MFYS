# Tests

`harness.lua` fakes just enough of the WoW API to exercise the addon's logic (undo, revert, delete, slash commands, pop-up rules, paste clean-up) in plain Lua 5.1. It cannot test how the window looks in-game; see `TESTING.md` for that.

From the repository root:

    lua5.1 tests/harness.lua MessageForYouSir
    (cd MessageForYouSir && luacheck --config ../.luacheckrc .)
