-- Message For You, Sir! (MFYS)
-- Copyright (C) 2026 Mother_Screng
-- SPDX-License-Identifier: GPL-3.0-or-later
-- This program is free software: you can redistribute it and/or modify it under the terms of the
-- GNU General Public License v3 or later. See LICENSE for the full text. No warranty.
-- UI.lua: the notepad window.

local _, ns = ...
local ACCOUNT = ns.ACCOUNT
local issecret = ns.issecret

local MIN_W, MIN_H, MAX_W, MAX_H = 320, 280, 1400, 1100
local PAD_L, PAD_R = 20, 40               -- right side leaves room for the scroll bar
local TOP_H, HEADER_H, GAP, BOTTOM_H = 40, 26, 6, 44

local frame                                -- the window
local slots = {}                           -- slots.char, slots.account
local undoButton
local charDropdown, dropdownKind           -- "menu" (modern dropdown) or "cycle" (fallback button)
local movedForDialog = false

local function num(v)
    if v == nil or issecret(v) then return nil end
    return v
end

local function clamp(v, lo, hi)
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

---------------------------------------------------------------------------
-- Typing sessions: one session = one undo step
---------------------------------------------------------------------------

local function CommitSlot(s)
    if not s.session then return end
    local now = ns.GetText(s.pageKey)
    if now ~= s.session.start then
        ns.PushUndo("typing on " .. ns.PageName(s.pageKey),
            { { key = s.pageKey, textBefore = s.session.start, textAfter = now } })
    end
    if s.edit:HasFocus() then s.session = { start = now } else s.session = nil end
end

function ns.CommitSessions()
    for _, s in pairs(slots) do CommitSlot(s) end
end

function ns.UpdateUndoButton()
    if not undoButton then return end
    local can = #ns.undoStack > 0
    if not can then
        for _, s in pairs(slots) do
            if s.session and ns.GetText(s.pageKey) ~= s.session.start then can = true end
        end
    end
    undoButton:SetEnabled(can)
end

local function SlotLoad(s)
    s.loading = true
    s.edit:SetText(ns.GetText(s.pageKey))
    s.loading = false
    s.edit:SetCursorPosition(0)
    s.scroll:SetVerticalScroll(0)
end

---------------------------------------------------------------------------
-- Window position: centre stored as a fraction of the screen, size in UI units
---------------------------------------------------------------------------

function ns.ApplyWindow()
    if not frame then return end
    local win = ns.db.window
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    frame:ClearAllPoints()
    frame:SetSize(clamp(win.w, MIN_W, MAX_W), clamp(win.h, MIN_H, MAX_H))
    frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", clamp(win.x, 0, 1) * W, clamp(win.y, 0, 1) * H)
    movedForDialog = false
end

function ns.SaveWindow()
    if not frame then return end
    local x, y = frame:GetCenter()
    x, y = num(x), num(y)
    if not x or not y then return end
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local win = ns.db.window
    win.x, win.y = x / W, y / H
    win.w, win.h = frame:GetWidth(), frame:GetHeight()
    ns.ApplyWindow() -- re-anchor to the centre point so the next resolution change behaves
end

---------------------------------------------------------------------------
-- Layout
---------------------------------------------------------------------------

function ns.Layout()
    if not frame then return end
    local w, h = frame:GetWidth(), frame:GetHeight()
    local innerW = w - PAD_L - PAD_R
    local cS, aS = slots.char, slots.account
    local cOpen, aOpen = not cS.collapsed, not aS.collapsed
    local avail = h - TOP_H - BOTTOM_H - 2 * HEADER_H - 3 * GAP
    if avail < 40 then avail = 40 end
    local ch, ah = 0, 0
    if cOpen and aOpen then
        ch = math.floor(avail / 2)
        ah = avail - ch
    elseif cOpen then
        ch = avail
    elseif aOpen then
        ah = avail
    end

    local y = TOP_H
    local function place(s, sh)
        s.header:ClearAllPoints()
        s.header:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD_L, -y)
        s.header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -PAD_L, -y)
        y = y + HEADER_H + GAP
        if sh > 0 then
            s.scroll:ClearAllPoints()
            s.scroll:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD_L, -y)
            s.scroll:SetSize(innerW, sh)
            s.edit:SetWidth(innerW)
            s.scroll:Show()
            s.hint:Hide()
            y = y + sh + GAP
        else
            s.scroll:Hide()
            s.hint:Show()
        end
    end
    place(cS, ch)
    place(aS, ah)
end

---------------------------------------------------------------------------
-- Keep clear of Blizzard's logout / exit dialog
---------------------------------------------------------------------------

local function FindLogoutDialog()
    if StaticPopup_FindVisible then
        for _, which in ipairs({ "CAMP", "QUIT" }) do
            local ok, d = pcall(StaticPopup_FindVisible, which)
            if ok and d then return d end
        end
    end
    for i = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local d = _G["StaticPopup" .. i]
        if d and d:IsShown() and (d.which == "CAMP" or d.which == "QUIT") then return d end
    end
end

local function AvoidDialog()
    if not frame or not frame:IsShown() then return end
    local d = FindLogoutDialog()
    if not d then return end
    local fs, ds = frame:GetEffectiveScale(), d:GetEffectiveScale()
    local fl, fr, ft, fb = num(frame:GetLeft()), num(frame:GetRight()), num(frame:GetTop()), num(frame:GetBottom())
    local dl, dr, dt, db = num(d:GetLeft()), num(d:GetRight()), num(d:GetTop()), num(d:GetBottom())
    if not (fl and fr and ft and fb and dl and dr and dt and db) then return end
    -- compare in screen pixels
    local overlap = fl * fs < dr * ds and fr * fs > dl * ds and fb * fs < dt * ds and ft * fs > db * ds
    if not overlap then return end

    -- Move the window just below the dialog (in our own units), shrinking it if needed.
    local cx = ((dl + dr) / 2) * ds / fs
    local top = db * ds / fs - 12
    local space = top - 8
    if frame:GetHeight() > space then frame:SetHeight(math.max(MIN_H, space)) end
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "BOTTOMLEFT", cx, top)
    movedForDialog = true
    ns.Layout()
end

---------------------------------------------------------------------------
-- Character dropdown
---------------------------------------------------------------------------

local function RefreshDropdown()
    if not charDropdown then return end
    if dropdownKind == "menu" then
        charDropdown:GenerateMenu()
    else
        charDropdown:SetText(ns.CharLabel(ns.viewKey))
    end
end

function ns.SetViewKey(key)
    if not ns.db.chars[key] then key = ns.myKey end
    local s = slots.char
    s.edit:ClearFocus()
    CommitSlot(s)
    ns.viewKey = key
    s.pageKey = key
    s.collapsed = false
    SlotLoad(s)
    RefreshDropdown()
    ns.Layout()
    ns.UpdateUndoButton()
end

local function CreateCharDropdown(parent)
    local ok, dd = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
    if ok and dd and dd.SetupMenu then
        dd:SetWidth(260)
        dd:SetupMenu(function(_, root)
            for _, key in ipairs(ns.SortedCharKeys()) do
                root:CreateRadio(ns.CharLabel(key),
                    function(k) return ns.viewKey == k end,
                    function(k) ns.SetViewKey(k) end,
                    key)
            end
        end)
        return dd, "menu"
    end
    -- Fallback: a button that cycles through characters (left = next, right = previous).
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(260, 22)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(_, button)
        local keys = ns.SortedCharKeys()
        local idx = 1
        for i, k in ipairs(keys) do if k == ns.viewKey then idx = i end end
        idx = idx + (button == "RightButton" and -1 or 1)
        if idx < 1 then idx = #keys elseif idx > #keys then idx = 1 end
        ns.SetViewKey(keys[idx])
    end)
    return b, "cycle"
end

---------------------------------------------------------------------------
-- Building the window
---------------------------------------------------------------------------

local function CreateHeader(s, labelText)
    local h = CreateFrame("Frame", nil, frame)
    h:SetHeight(HEADER_H)
    s.label = h:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    s.label:SetPoint("LEFT", h, "LEFT", 0, 0)
    s.label:SetText(labelText)

    local hint = CreateFrame("Button", nil, h)
    hint:SetSize(170, HEADER_H)
    local fs = hint:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    fs:SetPoint("LEFT", hint, "LEFT", 0, 0)
    fs:SetText("(empty - click to write)")
    hint:SetScript("OnClick", function()
        s.collapsed = false
        ns.Layout()
        s.edit:SetFocus()
    end)
    hint:Hide()
    s.header, s.hint = h, hint
end

local function CreatePage(s)
    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetMaxLetters(ns.MAX_LETTERS)
    edit:SetTextInsets(6, 6, 6, 6)
    edit:SetSize(300, 100)
    scroll:SetScrollChild(edit)

    local bg = scroll:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", scroll, "TOPLEFT", -3, 3)
    bg:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 3, -3)
    bg:SetColorTexture(0, 0, 0, 0.45)

    -- Clicking empty space below the text puts the cursor at the end.
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function()
        edit:SetFocus()
        edit:SetCursorPosition(#edit:GetText())
    end)

    edit:SetScript("OnEditFocusGained", function()
        s.session = { start = ns.GetText(s.pageKey) }
        ns.UpdateUndoButton()
    end)
    edit:SetScript("OnEditFocusLost", function()
        CommitSlot(s)
        ns.UpdateUndoButton()
    end)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        frame:Hide()
    end)
    edit:SetScript("OnTabPressed", function()
        local other = (s == slots.char) and slots.account or slots.char
        if not other.collapsed then other.edit:SetFocus() end
    end)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if s.loading or not userInput then return end
        local text = self:GetText()
        local clean, cur = ns.Sanitize(text, self:GetCursorPosition())
        if clean ~= text then
            s.loading = true
            self:SetText(clean)
            self:SetCursorPosition(cur)
            s.loading = false
            text = clean
        end
        if not s.session then s.session = { start = ns.GetText(s.pageKey) } end
        ns.SetText(s.pageKey, text) -- saved as you type
        ns.UpdateUndoButton()
    end)
    -- Keep the cursor visible while typing.
    edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
        y = num(y); h = num(h)
        if not y or not h then return end
        y = -y
        local offset, height = scroll:GetVerticalScroll(), scroll:GetHeight()
        if y < offset then
            scroll:SetVerticalScroll(y)
        elseif y + h > offset + height then
            scroll:SetVerticalScroll(y + h - height)
        end
    end)

    s.scroll, s.edit = scroll, edit
end

local function AddTooltip(widget, text)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.CreateUI()
    if frame then return end
    frame = CreateFrame("Frame", "MFYS_MainFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM") -- below DIALOG, so Blizzard's logout dialog always draws on top
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    if frame.SetResizeBounds then frame:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H) end
    if frame.SetDontSavePosition then frame:SetDontSavePosition(true) end
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    frame:Hide()
    tinsert(UISpecialFrames, "MFYS_MainFrame") -- Escape closes it

    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        ns.SaveWindow()
    end)
    frame:SetScript("OnSizeChanged", function() ns.Layout() end)

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOP", frame, "TOP", 0, -16)
    title:SetText("Message for you, sir!")

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function() frame:Hide() end)

    local gear = CreateFrame("Button", nil, frame)
    gear:SetSize(18, 18)
    gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
    gear:SetNormalTexture("Interface\\WorldMap\\Gear_64Grey")
    gear:SetHighlightTexture("Interface\\WorldMap\\Gear_64Grey", "ADD")
    gear:SetScript("OnClick", function() if ns.OpenOptions then ns.OpenOptions() end end)
    AddTooltip(gear, "Options")

    -- Character section
    slots.char = { pageKey = ns.viewKey }
    CreateHeader(slots.char, "Character:")
    charDropdown, dropdownKind = CreateCharDropdown(slots.char.header)
    charDropdown:SetPoint("LEFT", slots.char.label, "RIGHT", 8, 0)
    slots.char.hint:SetPoint("LEFT", charDropdown, "RIGHT", 10, 0)
    CreatePage(slots.char)

    -- Account section
    slots.account = { pageKey = ACCOUNT }
    CreateHeader(slots.account, "Account (shared by all your characters)")
    slots.account.hint:SetPoint("LEFT", slots.account.label, "RIGHT", 10, 0)
    CreatePage(slots.account)

    -- Bottom bar
    undoButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
    undoButton:SetSize(80, 22)
    undoButton:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", PAD_L, 16)
    undoButton:SetText("Undo")
    undoButton:SetScript("OnClick", function() ns.Undo(false) end)
    AddTooltip(undoButton, "Undo the last change (this session only)")
    undoButton:Disable()

    local footer = frame:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    footer:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -32, 22)
    footer:SetText("/mfys help")

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -10, 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        ns.SaveWindow()
    end)

    frame:SetScript("OnHide", function()
        for _, s in pairs(slots) do s.edit:ClearFocus() end
        ns.CommitSessions()
        slots.char.collapsed, slots.account.collapsed = false, false
        if movedForDialog then ns.ApplyWindow() end
        ns.UpdateUndoButton()
    end)

    -- Re-place the window when the resolution or UI scale changes.
    local watcher = CreateFrame("Frame")
    watcher:RegisterEvent("UI_SCALE_CHANGED")
    watcher:RegisterEvent("DISPLAY_SIZE_CHANGED")
    watcher:SetScript("OnEvent", function()
        if frame:IsShown() and not movedForDialog then
            ns.ApplyWindow()
            ns.Layout()
        end
    end)

    ns.ApplyWindow()
    ns.Layout()
end

---------------------------------------------------------------------------
-- Showing, hiding, refreshing
---------------------------------------------------------------------------

-- mode: "manual" (/mfys), "auto" (login pop-up), "logout" (logout / exit pop-up)
function ns.ShowPage(mode)
    if not frame then return end
    local wasShown = frame:IsShown()

    if mode ~= "manual" then
        -- Automatic pop-ups never hold the keyboard, and always show the character you're playing.
        for _, s in pairs(slots) do s.edit:ClearFocus() end
        if ns.viewKey ~= ns.myKey then ns.SetViewKey(ns.myKey) end
    end
    if not ns.db.chars[ns.viewKey] then ns.viewKey = ns.myKey end
    slots.char.pageKey, slots.account.pageKey = ns.viewKey, ACCOUNT

    if not wasShown then
        SlotLoad(slots.char)
        SlotLoad(slots.account)
        ns.ApplyWindow()
        slots.char.collapsed, slots.account.collapsed = false, false
    end

    if mode ~= "manual" then
        local cEmpty = ns.IsBlank(ns.GetText(ns.viewKey))
        local aEmpty = ns.IsBlank(ns.GetText(ACCOUNT))
        if not (cEmpty and aEmpty) then -- if both are empty, show both: it's a prompt to write something
            slots.char.collapsed, slots.account.collapsed = cEmpty, aEmpty
        end
    end

    RefreshDropdown()
    frame:Show()
    ns.Layout()
    ns.UpdateUndoButton()

    if mode == "logout" then
        -- The dialog may appear a moment after the event, so check a few times.
        AvoidDialog()
        C_Timer.After(0, AvoidDialog)
        C_Timer.After(0.25, AvoidDialog)
    end
end

function ns.TogglePage()
    if not frame then return end
    if frame:IsShown() then frame:Hide() else ns.ShowPage("manual") end
end

function ns.CloseForCombat()
    if frame and frame:IsShown() then frame:Hide() end -- OnHide saves the typing session
end

-- Called after undo / delete / revert changed the saved data.
function ns.RefreshUI()
    if not frame then return end
    if not ns.db.chars[ns.viewKey] then
        ns.viewKey = ns.myKey
        slots.char.pageKey = ns.myKey
    end
    for _, s in pairs(slots) do
        local want = ns.GetText(s.pageKey)
        if s.edit:GetText() ~= want then
            s.loading = true
            s.edit:SetText(want)
            s.loading = false
        end
        if s.session then s.session.start = want end
    end
    RefreshDropdown()
    ns.UpdateUndoButton()
end
