-- Message For You, Sir! (MFYS)
-- Copyright (C) 2026 Mother_Screng
-- SPDX-License-Identifier: GPL-3.0-or-later
-- This program is free software: you can redistribute it and/or modify it under the terms of the
-- GNU General Public License v3 or later. See LICENSE for the full text. No warranty.
-- Core.lua: saved data, undo history, revert, delete, slash commands, events.

local ADDON_NAME, ns = ...

ns.ACCOUNT = "account"          -- page key for the account-wide page
ns.MAX_LETTERS = 10000          -- per page
ns.LOGIN_DELAY = 1.5            -- seconds after a real login before the pop-up
ns.DEFAULT_WINDOW = { x = 0.5, y = 0.42, w = 460, h = 520 } -- x/y = centre as a fraction of the screen

local ACCOUNT = ns.ACCOUNT

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------

-- Forever runs Midnight's API, where some values can be "secret".
-- Branching on a secret throws an error, so everything we read from the
-- game goes through these guards.
local issecret = issecretvalue or function() return false end
ns.issecret = issecret

function ns.Plain(v)
    if issecret(v) then return nil end
    return v
end

local function truthy(v)
    if issecret(v) then return true end -- can't tell: assume the cautious answer
    return v and true or false
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99MFYS|r: " .. msg)
end
ns.Print = Print

local function trim(s)
    s = s:gsub("^%s+", "")
    s = s:gsub("%s+$", "")
    return s
end
ns.trim = trim

local function deepcopy(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = deepcopy(v) end
    return c
end
ns.deepcopy = deepcopy

local function IsBlank(text)
    return not text or not text:find("%S")
end
ns.IsBlank = IsBlank

local function CountLines(text)
    local n = 0
    for line in ((text or "") .. "\n"):gmatch("(.-)\n") do
        if line:find("%S") then n = n + 1 end
    end
    return n
end
ns.CountLines = CountLines

function ns.InCombat()
    if InCombatLockdown and truthy(InCombatLockdown()) then return true end
    if UnitAffectingCombat and truthy(UnitAffectingCombat("player")) then return true end
    return false
end

function ns.GetVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local v = get and get(ADDON_NAME, "Version")
    return v or "0.2.1"
end

-- Clean up typed or pasted text so it is safe plain text.
-- Returns the cleaned text and the cursor position adjusted to match.
--   * Windows/Mac line endings -> "\n"
--   * tabs -> 4 spaces
--   * "|" (the game's escape character) -> the look-alike broken bar
--   * other invisible control characters removed
local BROKEN_BAR = "\194\166" -- U+00A6
local function CleanPart(s)
    s = s:gsub("\r\n", "\n")
    s = s:gsub("\r", "\n")
    s = s:gsub("\t", "    ")
    s = s:gsub("|", BROKEN_BAR)
    s = s:gsub("[%z\1-\8\11\12\14-\31\127]", "")
    return s
end
function ns.Sanitize(text, cursor)
    cursor = cursor or #text
    local clean = CleanPart(text)
    if clean == text then return text, cursor end
    return clean, #CleanPart(text:sub(1, cursor))
end

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
-- MFYS_DB = {
--   schema  = 1,
--   account = { text = "" },
--   chars   = { [playerGUID] = { name, realm, className, classFile, level,
--                                 lastSeen, text, settings = { login, logout } } },
--   window  = { x, y, w, h },   -- shared by all characters
-- }

local VALID_LOGIN  = { auto = true, on = true, off = true }
local VALID_LOGOUT = { on = true, off = true }

local function NormalizeEntry(e)
    if type(e.text) ~= "string" then e.text = "" end
    if type(e.settings) ~= "table" then e.settings = {} end
    if not VALID_LOGIN[e.settings.login] then e.settings.login = "auto" end
    if not VALID_LOGOUT[e.settings.logout] then e.settings.logout = "on" end
end

function ns.InitDB()
    if type(MFYS_DB) ~= "table" then MFYS_DB = {} end
    local db = MFYS_DB
    db.schema = db.schema or 1
    if type(db.account) ~= "table" then db.account = {} end
    if type(db.account.text) ~= "string" then db.account.text = "" end
    if type(db.chars) ~= "table" then db.chars = {} end
    for _, e in pairs(db.chars) do
        if type(e) == "table" then NormalizeEntry(e) end
    end
    if type(db.window) ~= "table" then db.window = {} end
    for k, v in pairs(ns.DEFAULT_WINDOW) do
        if type(db.window[k]) ~= "number" then db.window[k] = v end
    end
    ns.db = db
end

function ns.RegisterCurrentCharacter()
    local db = ns.db
    local name = ns.Plain(UnitName("player")) or "Unknown"
    local realm = ns.Plain(GetRealmName()) or ""
    local guid = ns.Plain(UnitGUID("player"))
    -- The player's GUID is permanent across renames and transfers.
    local key = guid or ("name:" .. name .. "-" .. realm)

    local e = db.chars[key]
    if type(e) ~= "table" then
        e = {}
        db.chars[key] = e
    end
    e.name, e.realm = name, realm
    local className, classFile = UnitClass("player")
    e.className = ns.Plain(className) or e.className or ""
    e.classFile = ns.Plain(classFile) or e.classFile
    e.level = ns.Plain(UnitLevel("player")) or e.level
    e.lastSeen = time()
    NormalizeEntry(e)

    ns.myKey = key
    ns.viewKey = key
end

function ns.GetEntry(key)
    if key == ACCOUNT then return ns.db.account end
    return ns.db.chars[key]
end

function ns.GetText(key)
    local e = ns.GetEntry(key)
    return e and e.text or ""
end

function ns.SetText(key, text)
    local e = ns.GetEntry(key)
    if e then e.text = text end
end

function ns.MySettings()
    return ns.db.chars[ns.myKey].settings
end

function ns.PageName(key)
    if key == ACCOUNT then return "the account page" end
    local e = ns.db.chars[key]
    return (e and e.name or "?") .. "'s page"
end

function ns.ColoredName(e)
    local name = e.name or "?"
    if e.classFile and C_ClassColor and C_ClassColor.GetClassColor then
        local color = C_ClassColor.GetClassColor(e.classFile)
        if color and color.WrapTextInColorCode then return color:WrapTextInColorCode(name) end
    end
    local rc = e.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.classFile]
    if rc and rc.colorStr then return "|c" .. rc.colorStr .. name .. "|r" end
    return name
end

function ns.CharLabel(key)
    local e = ns.db.chars[key]
    if not e then return "?" end
    local info = {}
    if e.level then info[#info + 1] = tostring(e.level) end
    if e.className and e.className ~= "" then info[#info + 1] = e.className end
    local label = ns.ColoredName(e)
    if #info > 0 then label = label .. " - " .. table.concat(info, " ") end
    if e.realm and e.realm ~= "" then label = label .. " (" .. e.realm .. ")" end
    return label
end

-- Current character first, then everyone else by name.
function ns.SortedCharKeys()
    local chars = ns.db.chars
    local keys = {}
    for k in pairs(chars) do
        if k ~= ns.myKey then keys[#keys + 1] = k end
    end
    table.sort(keys, function(a, b)
        local na, nb = (chars[a].name or ""):lower(), (chars[b].name or ""):lower()
        if na ~= nb then return na < nb end
        return (chars[a].realm or "") < (chars[b].realm or "")
    end)
    if chars[ns.myKey] then table.insert(keys, 1, ns.myKey) end
    return keys
end

---------------------------------------------------------------------------
-- Undo history (this session only; cleared by login and /reload)
---------------------------------------------------------------------------
-- Each step is { label = "...", changes = { change, ... } } where a change is
--   { key, textBefore, textAfter }                -- a page's text changed
--   { key, entry = true, entryBefore = copy|nil } -- a character was removed/restored

ns.undoStack = {}

function ns.PushUndo(label, changes)
    if not changes or #changes == 0 then return end
    ns.undoStack[#ns.undoStack + 1] = { label = label, changes = changes }
    if ns.UpdateUndoButton then ns.UpdateUndoButton() end
end

function ns.CommitAll()
    if ns.CommitSessions then ns.CommitSessions() end
end

function ns.Refresh()
    if ns.RefreshUI then ns.RefreshUI() end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.Undo(fromSlash)
    ns.CommitAll() -- a typing session still in progress becomes the step we undo
    local item = table.remove(ns.undoStack)
    if not item then
        if fromSlash then Print("Nothing to undo this session.") end
        return
    end
    for i = #item.changes, 1, -1 do
        local c = item.changes[i]
        if c.entry then
            ns.db.chars[c.key] = c.entryBefore and deepcopy(c.entryBefore) or nil
        else
            ns.SetText(c.key, c.textBefore)
        end
    end
    ns.Refresh()
    if fromSlash then Print("Undid: " .. item.label .. ".") end
end

-- Change a page's text and return the undo record (nil if nothing changed).
local function TextChange(key, newText)
    local old = ns.GetText(key)
    if old == newText then return nil end
    ns.SetText(key, newText)
    return { key = key, textBefore = old, textAfter = newText }
end

---------------------------------------------------------------------------
-- Confirmation dialogs
---------------------------------------------------------------------------

local function DialogEditBox(dialog)
    return dialog.editBox or dialog.EditBox or (dialog.GetEditBox and dialog:GetEditBox())
end
local function DialogButton1(dialog)
    return dialog.button1 or (dialog.GetButton1 and dialog:GetButton1())
        or (dialog.ButtonContainer and dialog.ButtonContainer.Button1)
end
local function TypedMatches(dialog, word)
    local eb = DialogEditBox(dialog)
    if not eb then return true end -- can't find the box: the button press is the confirmation
    return trim(eb:GetText() or ""):upper() == word
end

StaticPopupDialogs["MFYS_CONFIRM"] = {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data) if data and data.fn then data.fn() end end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

StaticPopupDialogs["MFYS_CONFIRM_TYPED"] = {
    text = "%s",
    button1 = "Delete",
    button2 = CANCEL or "Cancel",
    hasEditBox = true,
    maxLetters = 16,
    OnShow = function(self)
        local eb = DialogEditBox(self)
        if eb then eb:SetText("") eb:SetFocus() end
        local b = DialogButton1(self)
        if b then b:Disable() end
    end,
    EditBoxOnTextChanged = function(self, data)
        local b = DialogButton1(self:GetParent())
        if b and data then b:SetEnabled(trim(self:GetText() or ""):upper() == data.word) end
    end,
    EditBoxOnEnterPressed = function(self, data)
        local dialog = self:GetParent()
        if data and TypedMatches(dialog, data.word) then
            dialog:Hide()
            data.fn()
        end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    OnAccept = function(self, data)
        if not data then return end
        if TypedMatches(self, data.word) then
            data.fn()
        else
            Print("Nothing deleted - you need to type " .. data.word .. ".")
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
}

function ns.Confirm(text, fn)
    StaticPopup_Show("MFYS_CONFIRM", text, nil, { fn = fn })
end

function ns.ConfirmTyped(text, word, fn)
    StaticPopup_Show("MFYS_CONFIRM_TYPED", text, nil, { fn = fn, word = word })
end

local UNDO_NOTE = "\n\n(You can /mfys undo this until you log out or reload.)"

---------------------------------------------------------------------------
-- Delete
---------------------------------------------------------------------------

local function ClearPages(keys, label)
    local changes = {}
    for _, key in ipairs(keys) do
        local c = TextChange(key, "")
        if c then changes[#changes + 1] = c end
    end
    ns.PushUndo(label, changes)
    ns.Refresh()
end

local function NonBlank(keys)
    local out = {}
    for _, key in ipairs(keys) do
        if not IsBlank(ns.GetText(key)) then out[#out + 1] = key end
    end
    return out
end

function ns.RequestDelete(which)
    ns.CommitAll()
    if which == "character" or which == "account" or which == "both" then
        local keys
        if which == "character" then keys = { ns.myKey }
        elseif which == "account" then keys = { ACCOUNT }
        else keys = { ns.myKey, ACCOUNT } end
        local todo = NonBlank(keys)
        if #todo == 0 then
            Print("Nothing to delete - " .. (#keys == 1 and ns.PageName(keys[1]) .. " is" or "both pages are") .. " already empty.")
            return
        end
        local names = {}
        for i, key in ipairs(todo) do names[i] = ns.PageName(key) end
        local what = table.concat(names, " and ")
        ns.Confirm("Delete " .. what .. "?" .. UNDO_NOTE, function()
            ClearPages(todo, "delete " .. what)
            Print("Deleted " .. what .. ".")
        end)
    elseif which == "all" then
        local keys = {}
        for key in pairs(ns.db.chars) do keys[#keys + 1] = key end
        keys = NonBlank(keys)
        local nChars = #keys
        if not IsBlank(ns.GetText(ACCOUNT)) then keys[#keys + 1] = ACCOUNT end
        if #keys == 0 then
            Print("Nothing to delete - every page is already empty.")
            return
        end
        local text = ("Delete ALL notes?\n\nThis wipes %d character page%s%s.\nYour settings are kept.\n\nType DELETE to confirm.")
            :format(nChars, nChars == 1 and "" or "s", #keys > nChars and " and the account page" or "")
        ns.ConfirmTyped(text, "DELETE", function()
            ClearPages(keys, "delete all")
            Print("Deleted all notes. /mfys undo brings them back until you log out or reload.")
        end)
    end
end

-- /mfys delete character <name>  (name, or Name-Realm if the name is on several realms)
function ns.RequestDeleteByName(arg)
    ns.CommitAll()
    local want = trim(arg):lower()
    local matches = {}
    for key, e in pairs(ns.db.chars) do
        local n, r = (e.name or ""):lower(), (e.realm or ""):lower()
        if want == n or want == n .. "-" .. r or want == n .. "-" .. r:gsub("%s", "") then
            matches[#matches + 1] = key
        end
    end
    if #matches == 0 then
        Print("No character called '" .. trim(arg) .. "'. Type /mfys list to see them.")
        return
    elseif #matches > 1 then
        Print("More than one '" .. trim(arg) .. "' - use Name-Realm, as shown by /mfys list.")
        return
    end
    local key = matches[1]
    if key == ns.myKey then
        ns.RequestDelete("character")
        return
    end
    local e = ns.db.chars[key]
    ns.Confirm("Remove " .. (e.name or "?") .. " from Message For You, Sir! completely?\n\nTheir page and their settings are deleted and they leave the character list." .. UNDO_NOTE, function()
        local before = deepcopy(ns.db.chars[key])
        if not before then return end
        ns.db.chars[key] = nil
        if ns.viewKey == key then ns.viewKey = ns.myKey end
        ns.PushUndo("remove " .. (e.name or "?"), { { key = key, entry = true, entryBefore = before } })
        ns.Refresh()
        Print("Removed " .. (e.name or "?") .. ".")
    end)
end

---------------------------------------------------------------------------
-- Revert (back to how things were at login / last reload)
---------------------------------------------------------------------------

function ns.TakeSnapshot()
    ns.snapshot = { account = ns.db.account.text, chars = deepcopy(ns.db.chars) }
end

-- Work out what a revert would do, without doing it.
local function PlanRevert(scope)
    local snap, plan = ns.snapshot, {}
    if not snap then return plan end
    if scope == "all" or scope == "account" then
        if ns.GetText(ACCOUNT) ~= snap.account then
            plan[#plan + 1] = { key = ACCOUNT, text = snap.account }
        end
    end
    if scope == "character" then
        local s = snap.chars[ns.myKey]
        local was = s and s.text or ""
        if ns.GetText(ns.myKey) ~= was then plan[#plan + 1] = { key = ns.myKey, text = was } end
    elseif scope == "all" then
        for key, s in pairs(snap.chars) do
            if ns.db.chars[key] then
                if ns.db.chars[key].text ~= s.text then plan[#plan + 1] = { key = key, text = s.text } end
            else
                plan[#plan + 1] = { key = key, restore = s } -- removed this session
            end
        end
    end
    return plan
end

function ns.RequestRevert(scope)
    ns.CommitAll()
    local plan = PlanRevert(scope)
    if #plan == 0 then
        Print("Nothing to revert - no changes since you logged in or reloaded.")
        return
    end
    local what = (scope == "all" and "all pages")
        or (scope == "account" and "the account page")
        or ns.PageName(ns.myKey)
    local verb = (scope == "all") and "they were" or "it was"
    ns.Confirm("Put " .. what .. " back the way " .. verb .. " when you logged in?\n\n(/mfys undo brings your changes back.)", function()
        local changes = {}
        for _, p in ipairs(PlanRevert(scope)) do -- re-plan: things may have changed while the dialog was open
            if p.restore then
                ns.db.chars[p.key] = deepcopy(p.restore)
                changes[#changes + 1] = { key = p.key, entry = true, entryBefore = nil }
            else
                local c = TextChange(p.key, p.text)
                if c then changes[#changes + 1] = c end
            end
        end
        ns.PushUndo("revert " .. what, changes)
        ns.Refresh()
        Print("Reverted " .. what .. ".")
    end)
end

---------------------------------------------------------------------------
-- Settings
---------------------------------------------------------------------------

function ns.ShouldShowOnLogin()
    local mode = ns.MySettings().login
    if mode == "off" then return false end
    if mode == "on" then return true end
    return not IsBlank(ns.GetText(ns.myKey)) or not IsBlank(ns.GetText(ACCOUNT))
end

local SETTING_TEXT = {
    login = {
        auto = "Login pop-up: Auto (only when this character or the account page has notes).",
        on = "Login pop-up: On.",
        off = "Login pop-up: Off.",
    },
    logout = {
        on = "Logout & Exit Game pop-up: On.",
        off = "Logout & Exit Game pop-up: Off.",
    },
}

function ns.SetSetting(which, value, quiet)
    ns.MySettings()[which] = value
    if not quiet then Print(SETTING_TEXT[which][value]) end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.CopySettingsToAll()
    local mine, n = ns.MySettings(), 0
    for key, e in pairs(ns.db.chars) do
        if key ~= ns.myKey then
            e.settings.login, e.settings.logout = mine.login, mine.logout
            n = n + 1
        end
    end
    Print(("Copied this character's settings to %d other character%s."):format(n, n == 1 and "" or "s"))
end

function ns.ResetWindow()
    ns.db.window = deepcopy(ns.DEFAULT_WINDOW)
    if ns.ApplyWindow then ns.ApplyWindow() end
    if ns.Layout then ns.Layout() end
    Print("Window position and size reset.")
end

---------------------------------------------------------------------------
-- /mfys list and help
---------------------------------------------------------------------------

local function LinesText(n)
    if n == 0 then return "empty" end
    return n .. (n == 1 and " line" or " lines")
end

function ns.ListCharacters()
    Print("Known characters (log in once with the addon to be listed):")
    for _, key in ipairs(ns.SortedCharKeys()) do
        local e = ns.db.chars[key]
        local line = ("   %s-%s: %s"):format(ns.ColoredName(e), e.realm or "?", LinesText(CountLines(e.text)))
        if key == ns.myKey then line = line .. "  (you)" end
        DEFAULT_CHAT_FRAME:AddMessage(line)
    end
    DEFAULT_CHAT_FRAME:AddMessage("   Account page: " .. LinesText(CountLines(ns.GetText(ACCOUNT))))
end

local HELP = {
    "/mfys - open or close your notepad",
    "/mfys options - settings",
    "/mfys undo - step back one change (this session only)",
    "/mfys revert - put ALL pages back to how they were at login",
    "/mfys revert acct  or  revert character - just that page",
    "/mfys delete character / account / both / all",
    "/mfys delete character <name> - remove another character",
    "/mfys list - your characters and their notes",
    "/mfys login on / off / auto - login pop-up for this character",
    "/mfys logout on / off - logout & exit pop-up for this character",
    "/mfys reset - put the window back in its default spot",
    "/mfys save - save to disk now (reloads your interface)",
}

function ns.PrintHelp()
    Print("Message For You, Sir! v" .. ns.GetVersion())
    for _, line in ipairs(HELP) do DEFAULT_CHAT_FRAME:AddMessage("   " .. line) end
end

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------

local function Hint(word)
    Print("'" .. word .. "' isn't a command - type /mfys to open your page, or /mfys help.")
end

function ns.HandleSlash(msg)
    if ns.InCombat() then return end -- by design: silently ignored in combat
    if not ns.db or not ns.myKey then return end
    msg = trim(msg or "")
    if msg == "" then
        if ns.TogglePage then ns.TogglePage() end
        return
    end

    local wordOrig, restOrig = msg:match("^(%S+)%s*(.-)$")
    local cmd, rest = wordOrig:lower(), restOrig:lower()

    if cmd == "help" or cmd == "?" then
        ns.PrintHelp()
    elseif cmd == "options" and rest == "" then
        if ns.OpenOptions then ns.OpenOptions() end
    elseif cmd == "undo" and rest == "" then
        ns.Undo(true)
    elseif cmd == "revert" then
        if rest == "" then ns.RequestRevert("all")
        elseif rest == "acct" or rest == "account" then ns.RequestRevert("account")
        elseif rest == "character" or rest == "char" then ns.RequestRevert("character")
        else Print("Usage: /mfys revert   or   /mfys revert acct   or   /mfys revert character") end
    elseif cmd == "delete" then
        if rest == "character" or rest == "char" then ns.RequestDelete("character")
        elseif rest == "account" or rest == "acct" then ns.RequestDelete("account")
        elseif rest == "both" then ns.RequestDelete("both")
        elseif rest == "all" then ns.RequestDelete("all")
        else
            local which, name = restOrig:match("^(%S+)%s+(.+)$")
            if which and (which:lower() == "character" or which:lower() == "char") then
                ns.RequestDeleteByName(name)
            else
                Print("Usage: /mfys delete character / account / both / all   or   /mfys delete character <name>")
            end
        end
    elseif cmd == "list" and rest == "" then
        ns.ListCharacters()
    elseif cmd == "reset" and rest == "" then
        ns.ResetWindow()
    elseif cmd == "save" and rest == "" then
        ns.CommitAll()
        ReloadUI()
    elseif cmd == "login" then
        if VALID_LOGIN[rest] then ns.SetSetting("login", rest)
        else Print("Usage: /mfys login on / off / auto") end
    elseif cmd == "logout" then
        if VALID_LOGOUT[rest] then ns.SetSetting("logout", rest)
        else Print("Usage: /mfys logout on / off") end
    else
        Hint(wordOrig)
    end
end

SLASH_MFYS1 = "/mfys"
SlashCmdList["MFYS"] = function(msg) ns.HandleSlash(msg) end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

function ns.TryLoginPopup()
    if not ns.ShouldShowOnLogin() then return end
    if ns.InCombat() then
        ns.pendingLogin = true -- show it once combat ends
        return
    end
    if ns.ShowPage then ns.ShowPage("auto") end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_CAMPING")
events:RegisterEvent("PLAYER_QUITING")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("PLAYER_LOGOUT")

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON_NAME then ns.InitDB() end

    elseif event == "PLAYER_LOGIN" then
        ns.RegisterCurrentCharacter()
        ns.TakeSnapshot()
        if ns.CreateUI then ns.CreateUI() end
        if ns.CreateOptions then ns.CreateOptions() end

    elseif event == "PLAYER_ENTERING_WORLD" then
        local isInitialLogin = ...
        -- Only a real login: not /reload, not loading screens.
        if isInitialLogin and not issecret(isInitialLogin) then
            C_Timer.After(ns.LOGIN_DELAY, ns.TryLoginPopup)
        end

    elseif event == "PLAYER_REGEN_DISABLED" then
        if ns.CloseForCombat then ns.CloseForCombat() end

    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.pendingLogin then
            ns.pendingLogin = false
            if ns.ShouldShowOnLogin() and ns.ShowPage then ns.ShowPage("auto") end
        end

    elseif event == "PLAYER_CAMPING" or event == "PLAYER_QUITING" then
        if ns.myKey and ns.MySettings().logout == "on" and ns.ShowPage then
            ns.ShowPage("logout")
        end

    elseif event == "PLAYER_LEVEL_UP" then
        local level = ns.Plain((...))
        local e = ns.myKey and ns.db.chars[ns.myKey]
        if e and level then e.level = level end

    elseif event == "PLAYER_LOGOUT" then
        ns.CommitAll()
    end
end)
