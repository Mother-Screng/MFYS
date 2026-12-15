-- Message For You, Sir! (MFYS)
-- Copyright (C) 2026 Mother_Screng
-- SPDX-License-Identifier: GPL-3.0-or-later
-- This program is free software: you can redistribute it and/or modify it under the terms of the
-- GNU General Public License v3 or later. See LICENSE for the full text. No warranty.
-- Options.lua: the panel under Game Menu > Options > AddOns.

local _, ns = ...

local panel
local radios = {}

function ns.RefreshOptions()
    if not panel or not ns.myKey then return end
    for _, r in ipairs(radios) do r:SetChecked(r.isChecked()) end
    local e = ns.db.chars[ns.myKey]
    panel.forWho:SetText("These settings are for " .. ns.ColoredName(e) .. " only.")
end

local function Radio(x, y, text, isChecked, onClick)
    local cb = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    local fs = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 2, 0)
    fs:SetText(text)
    cb.isChecked = isChecked
    cb:SetScript("OnClick", function()
        onClick()
        ns.RefreshOptions()
    end)
    radios[#radios + 1] = cb
    return cb
end

local function Button(x, y, width, text, onClick)
    local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    b:SetSize(width, 24)
    b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

local function Label(x, y, text, font)
    local fs = panel:CreateFontString(nil, "ARTWORK", font or "GameFontNormal")
    fs:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return fs
end

function ns.CreateOptions()
    if panel then return end
    panel = CreateFrame("Frame")
    panel.name = "Message For You, Sir!"

    Label(16, -16, "Message For You, Sir!", "GameFontNormalLarge")
    Label(16, -40, "Version " .. ns.GetVersion() .. "  -  a notepad for remembering what you planned to do next.", "GameFontHighlightSmall")
    panel.forWho = Label(16, -64, "", "GameFontHighlight")

    local function get(which) return ns.MySettings()[which] end
    local function set(which, v) return function() ns.SetSetting(which, v, true) end end

    Label(16, -96, "Pop up at login")
    Radio(24, -116, "Auto - only when this character or the account page has notes",
        function() return get("login") == "auto" end, set("login", "auto"))
    Radio(24, -142, "Always", function() return get("login") == "on" end, set("login", "on"))
    Radio(24, -168, "Never", function() return get("login") == "off" end, set("login", "off"))

    Label(16, -204, "Pop up at Log Out and Exit Game")
    Radio(24, -224, "On - shows next to the 20-second countdown (click Blizzard's Cancel to stay)",
        function() return get("logout") == "on" end, set("logout", "on"))
    Radio(24, -250, "Off", function() return get("logout") == "off" end, set("logout", "off"))

    Button(16, -292, 300, "Copy these settings to all my characters", function() ns.CopySettingsToAll() end)
    Button(16, -322, 300, "Reset window position and size", function() ns.ResetWindow() end)
    Button(16, -352, 300, "Open the notepad", function()
        if not ns.InCombat() and ns.ShowPage then ns.ShowPage("manual") end
    end)

    local help = Label(16, -396,
        "Commands:\n" ..
        "/mfys  -  open or close the notepad\n" ..
        "/mfys options  -  this panel\n" ..
        "/mfys undo  -  step back one change (this session only)\n" ..
        "/mfys revert  /  revert acct  /  revert character  -  back to how it was at login\n" ..
        "/mfys delete character / account / both / all\n" ..
        "/mfys delete character <name>  -  remove another character\n" ..
        "/mfys list  -  your characters and their notes\n" ..
        "/mfys login on / off / auto      /mfys logout on / off\n" ..
        "/mfys reset  -  default window position      /mfys save  -  save to disk now (reloads UI)\n\n" ..
        "All /mfys commands are ignored during combat, and the notepad closes itself when combat starts.",
        "GameFontHighlightSmall")
    help:SetWidth(600)

    panel:SetScript("OnShow", ns.RefreshOptions)

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
        Settings.RegisterAddOnCategory(category)
        ns.settingsCategory = category
    elseif InterfaceOptions_AddCategory then
        InterfaceOptions_AddCategory(panel)
    end
end

function ns.OpenOptions()
    if ns.InCombat() then return end
    local cat = ns.settingsCategory
    if cat and Settings and Settings.OpenToCategory then
        local id = (cat.GetID and cat:GetID()) or cat.ID
        if pcall(Settings.OpenToCategory, id) then return end
    end
    ns.Print("Open the Game Menu > Options > AddOns > Message For You, Sir!")
end
