-- Minimal fake WoW environment to exercise MFYS logic in plain Lua 5.1.
local ADDON_DIR = arg[1]

local out = {}
local function chat(msg) out[#out + 1] = msg end

-- generic frame mock
local Frame = {}
Frame.__index = function(t, k)
    if Frame[k] then return Frame[k] end
    return function() end -- any other widget method is a no-op
end
local focused
function Frame.new(kind)
    return setmetatable({ kind = kind, scripts = {}, text = "", shown = (kind ~= "Frame_named"), w = 460, h = 520, cursor = 0, enabled = true, events = {} }, Frame)
end
function Frame:SetScript(n, f) self.scripts[n] = f end
function Frame:GetScript(n) return self.scripts[n] end
function Frame:Fire(n, ...) if self.scripts[n] then return self.scripts[n](self, ...) end end
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:SetText(t) self.text = t if self.kind == "EditBox" then self:Fire("OnTextChanged", false) end end
function Frame:GetText() return self.text end
function Frame:Show() local was = self.shown self.shown = true if not was then self:Fire("OnShow") end end
function Frame:Hide() local was = self.shown self.shown = false if was then self:Fire("OnHide") end end
function Frame:IsShown() return self.shown end
function Frame:SetFocus() if focused and focused ~= self then focused:ClearFocus() end focused = self self:Fire("OnEditFocusGained") end
function Frame:ClearFocus() if focused == self then focused = nil self:Fire("OnEditFocusLost") end end
function Frame:HasFocus() return focused == self end
function Frame:GetWidth() return self.w end
function Frame:GetHeight() return self.h end
function Frame:SetSize(w, h) self.w, self.h = w, h end
function Frame:SetWidth(w) self.w = w end
function Frame:SetHeight(h) self.h = h end
function Frame:GetCursorPosition() return self.cursor end
function Frame:SetCursorPosition(c) self.cursor = c end
function Frame:SetEnabled(b) self.enabled = b end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetCenter() return 600, 300 end
function Frame:GetEffectiveScale() return 1 end
function Frame:CreateFontString() return Frame.new("FontString") end
function Frame:CreateTexture() return Frame.new("Texture") end
function Frame:SetChecked(b) self.checked = b end
function Frame:SetupMenu(f) self.menuGen = f end

local allFrames = {}
_G.CreateFrame = function(kind, name)
    local f = Frame.new(kind)
    if kind == "Frame" and name then f.shown = true end
    if name then _G[name] = f end
    allFrames[#allFrames + 1] = f
    return f
end
_G.UIParent = Frame.new("Frame"); UIParent.w, UIParent.h = 1920, 1080
_G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat(m) end }
_G.UISpecialFrames = {}
_G.tinsert = table.insert
_G.GameTooltip = Frame.new("GameTooltip")
_G.ChatFontNormal = {}
_G.StaticPopupDialogs = {}
_G.SlashCmdList = {}
local inCombat = false
_G.InCombatLockdown = function() return inCombat end
_G.UnitAffectingCombat = function() return inCombat end
_G.UnitName = function() return "Thrall", nil end
_G.GetRealmName = function() return "Forever PvP" end
_G.UnitGUID = function() return "Player-1-0001" end
_G.UnitClass = function() return "Shaman", "SHAMAN", 7 end
_G.UnitLevel = function() return 42 end
_G.time = os.time
_G.RAID_CLASS_COLORS = { SHAMAN = { colorStr = "ff0070dd" } }
local timers = {}
_G.C_Timer = { After = function(_, f) timers[#timers + 1] = f end }
local function runTimers() local t = timers timers = {} for _, f in ipairs(t) do f() end end
local lastPopup
_G.StaticPopup_Show = function(which, text, _, data) lastPopup = { which = which, text = text, data = data } end
local reloaded = false
_G.ReloadUI = function() reloaded = true end
local opened
_G.Settings = {
    RegisterCanvasLayoutCategory = function() return { GetID = function() return 99 end } end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function(id) opened = id end,
}

-- load the addon
local ns = {}
for _, file in ipairs({ "Core.lua", "UI.lua", "Options.lua" }) do
    local chunk = assert(loadfile(ADDON_DIR .. "/" .. file))
    chunk("MessageForYouSir", ns)
end

-- find the event frame (first plain frame that registered ADDON_LOADED)
local eventFrame
for _, f in ipairs(allFrames) do if f.events.ADDON_LOADED then eventFrame = f end end
local function event(e, ...) eventFrame:Fire("OnEvent", e, ...) end
local function slash(msg) SlashCmdList.MFYS(msg) end
local function accept() local p = lastPopup lastPopup = nil assert(p, "expected a popup") p.data.fn() end

---------------------------------------------------------------------------
local pass, fail = 0, 0
local function check(name, cond)
    if cond then pass = pass + 1 else fail = fail + 1 print("FAIL: " .. name) end
end

-- Existing saved data from a previous session
_G.MFYS_DB = {
    account = { text = "Send linen to Tailorbob" },
    chars = {
        ["Player-1-0002"] = { name = "Jaina", realm = "Forever PvP", classFile = "MAGE", className = "Mage", level = 20, text = "Train Frostbolt", settings = { login = "off", logout = "on" } },
    },
}
event("ADDON_LOADED", "MessageForYouSir")
event("PLAYER_LOGIN")
check("current char registered", ns.myKey == "Player-1-0001" and MFYS_DB.chars["Player-1-0001"].name == "Thrall")
check("default settings", ns.MySettings().login == "auto" and ns.MySettings().logout == "on")
check("existing data kept", MFYS_DB.chars["Player-1-0002"].text == "Train Frostbolt")

-- Login pop-up: Auto with account notes -> shows after the delay
event("PLAYER_ENTERING_WORLD", true, false)
check("no popup before delay", not MFYS_MainFrame:IsShown())
runTimers()
check("auto login popup shows (account has notes)", MFYS_MainFrame:IsShown())
check("empty character page still shown", ns.IsBlank(ns.GetText(ns.myKey)))
MFYS_MainFrame:Hide()

-- Reload does not pop up
event("PLAYER_ENTERING_WORLD", false, true)
runTimers()
check("no popup on reload", not MFYS_MainFrame:IsShown())

-- Login while in combat waits for combat to end
inCombat = true
event("PLAYER_ENTERING_WORLD", true, false)
runTimers()
check("no popup during combat", not MFYS_MainFrame:IsShown())
inCombat = false
event("PLAYER_REGEN_ENABLED")
check("popup after combat", MFYS_MainFrame:IsShown())
MFYS_MainFrame:Hide()

-- Typing session on the character page
slash("")
check("/mfys opens", MFYS_MainFrame:IsShown())
local charEdit, acctEdit
for _, f in ipairs(allFrames) do if f.kind == "EditBox" then if not charEdit then charEdit = f else acctEdit = f end end end
local function type_(edit, text) edit.text = text edit.cursor = #text edit:Fire("OnTextChanged", true) end
charEdit:SetFocus()
type_(charEdit, "Learn 2h Mace in Thunder Bluff")
check("live saved while typing", ns.GetText(ns.myKey) == "Learn 2h Mace in Thunder Bluff")
check("undo button lights while typing", ns.undoStack and true)
charEdit:ClearFocus()
check("typing session committed", #ns.undoStack == 1)

-- second session, then undo via button-equivalent while still typing
charEdit:SetFocus()
type_(charEdit, "Learn 2h Mace in Thunder Bluff\nBuy arrows")
ns.Undo(false)
check("undo mid-session reverts to session start", ns.GetText(ns.myKey) == "Learn 2h Mace in Thunder Bluff")
check("editbox shows undone text", charEdit:GetText() == "Learn 2h Mace in Thunder Bluff")
charEdit:ClearFocus()

-- Paste clean-up
charEdit:SetFocus()
type_(charEdit, "a|cffff0000red\r\nb\tc")
check("pipe made safe", not ns.GetText(ns.myKey):find("|", 1, true))
check("CRLF and tab cleaned", ns.GetText(ns.myKey) == "a\194\166cffff0000red\nb    c")
charEdit:ClearFocus()
ns.Undo(false)

-- Combat closes and commits
charEdit:SetFocus()
type_(charEdit, "Learn 2h Mace in Thunder Bluff\nFish in Ratchet")
local depth = #ns.undoStack
event("PLAYER_REGEN_DISABLED")
check("combat closes window", not MFYS_MainFrame:IsShown())
check("combat commits typing", #ns.undoStack == depth + 1 and ns.GetText(ns.myKey):find("Ratchet"))

-- Slash commands silent in combat
inCombat = true
local before = #out
slash("")
slash("help")
slash("buy arrows")
check("all /mfys silent in combat", #out == before and not MFYS_MainFrame:IsShown())
inCombat = false

-- Hint for text after /mfys
slash("buy arrows")
check("hint for note text", out[#out]:find("'buy' isn't a command", 1, true))
slash("Delete old macros")
check("command word with bad args shows usage", out[#out]:find("Usage: /mfys delete", 1, true))

-- Settings
slash("login off")
check("login off", ns.MySettings().login == "off")
slash("logout off")
check("logout off", ns.MySettings().logout == "off")
slash("login maybe")
check("usage for bad value", out[#out]:find("Usage", 1, true))
slash("login auto") slash("logout on")

-- Logout pop-up
MFYS_MainFrame:Hide()
event("PLAYER_CAMPING")
runTimers()
check("logout popup", MFYS_MainFrame:IsShown())
check("logout popup does not take keyboard", not charEdit:HasFocus() and not acctEdit:HasFocus())
MFYS_MainFrame:Hide()
slash("logout off")
event("PLAYER_QUITING")
check("exit popup respects off", not MFYS_MainFrame:IsShown())
slash("logout on")

-- Delete account (confirm) and undo
slash("delete account")
check("delete asks first", lastPopup and lastPopup.which == "MFYS_CONFIRM" and ns.GetText("account") ~= "")
accept()
check("account deleted", ns.GetText("account") == "")
slash("undo")
check("undo restores account", ns.GetText("account") == "Send linen to Tailorbob")

-- Delete all needs typed DELETE dialog
slash("delete all")
check("delete all uses typed dialog", lastPopup.which == "MFYS_CONFIRM_TYPED" and lastPopup.text:find("2 character pages", 1, true))
accept()
check("all pages cleared", ns.GetText("account") == "" and ns.GetText(ns.myKey) == "" and MFYS_DB.chars["Player-1-0002"].text == "")
check("settings survive delete all", MFYS_DB.chars["Player-1-0002"].settings.login == "off")
slash("undo")
check("undo delete all", MFYS_DB.chars["Player-1-0002"].text == "Train Frostbolt" and ns.GetText("account") ~= "")

-- Delete another character by name, then undo
slash("delete character jaina")
accept()
check("Jaina removed", MFYS_DB.chars["Player-1-0002"] == nil)
slash("undo")
check("Jaina restored with settings", MFYS_DB.chars["Player-1-0002"] and MFYS_DB.chars["Player-1-0002"].settings.login == "off")
slash("delete character Nobody")
check("unknown name message", out[#out]:find("No character called", 1, true))

-- Revert
ns.SetText("account", "cat walked on keyboard jjjjjjj")
slash("revert acct")
accept()
check("revert acct", ns.GetText("account") == "Send linen to Tailorbob")
slash("undo")
check("revert is undoable", ns.GetText("account"):find("jjjj", 1, true))
slash("revert")
accept()
check("revert all: account", ns.GetText("account") == "Send linen to Tailorbob")
check("revert all: character back to login (empty)", ns.GetText(ns.myKey) == "")
slash("revert")
check("nothing to revert message", out[#out]:find("Nothing to revert", 1, true))

-- Dropdown view switch
ns.SetViewKey("Player-1-0002")
check("view other character", charEdit:GetText() == "Train Frostbolt")
charEdit:SetFocus()
type_(charEdit, "Train Frostbolt\nBuy wool")
charEdit:ClearFocus()
check("edit other character", MFYS_DB.chars["Player-1-0002"].text == "Train Frostbolt\nBuy wool")
MFYS_MainFrame:Hide()
event("PLAYER_CAMPING")
check("auto popups switch back to you", ns.viewKey == ns.myKey)
MFYS_MainFrame:Hide()

-- Copy settings, list, options, save, reset
slash("login on")
ns.CopySettingsToAll()
check("copy settings", MFYS_DB.chars["Player-1-0002"].settings.login == "on")
slash("list")
check("list mentions Jaina", table.concat(out, "\n"):find("Jaina", 1, true))
slash("options")
check("options opens", opened == 99)
slash("reset")
check("reset window", MFYS_DB.window.x == 0.5 and MFYS_DB.window.y == 0.42)
slash("save")
check("save reloads", reloaded)
slash("undo")
slash("undo") slash("undo") slash("undo") slash("undo") slash("undo") slash("undo")
check("undo eventually empty", out[#out]:find("Nothing to undo", 1, true))

print(("%d passed, %d failed"):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
