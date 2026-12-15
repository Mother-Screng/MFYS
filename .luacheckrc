std = "lua51"
max_line_length = false
globals = {
    "MFYS_DB", "SLASH_MFYS1", "SlashCmdList", "StaticPopupDialogs",
}
read_globals = {
    "issecretvalue", "DEFAULT_CHAT_FRAME", "InCombatLockdown", "UnitAffectingCombat",
    "C_AddOns", "GetAddOnMetadata", "UnitName", "GetRealmName", "UnitGUID", "UnitClass",
    "UnitLevel", "time", "C_ClassColor", "RAID_CLASS_COLORS", "YES", "NO", "CANCEL",
    "StaticPopup_Show", "StaticPopup_FindVisible", "STATICPOPUP_NUMDIALOGS", "ReloadUI",
    "CreateFrame", "C_Timer", "UIParent", "UISpecialFrames", "tinsert", "GameTooltip",
    "ChatFontNormal", "Settings", "InterfaceOptions_AddCategory", "_G",
}

exclude_files = { "tests/" }
