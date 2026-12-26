-- A stand-in for the game: just enough of WoW's API to load the addon and drive it.
print = function() end
local STUB = {}
setmetatable(STUB, { __index = function() return STUB end, __call = function() return STUB end })
-- like the game, anything not defined here is nil
G = { now = 1000000, xp = 1000, xpMax = 10000, level = 30, maxLevel = 60, rested = 0, inside = false, dead = false,
	shift = false, toc = 16001, chat = {}, popups = {}, timers = {}, log = {}, instance = "The Deadmines", zone = "Westfall" }
_G.LOCALE = LOCALE or "enUS"
strmatch, tinsert, unpack = string.match, table.insert, unpack or table.unpack
time = function(t) return t and os.time(t) or G.now end
date = os.date
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function securecallfunction(f, ...) return f(...) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function GetLocale() return LOCALE end
function GetBuildInfo() return "1.0", "1", "", G.toc end
function GetServerTime() return G.now end
function GetTime() return G.now end
function UnitXP() return G.xp end
function UnitXPMax() return G.xpMax end
function UnitLevel() return G.level end
function UnitName() return "Tester" end
function GetRealmName() return "Realm" end
function UnitClass() return "Warrior", "WARRIOR" end
function GetRealZoneText() return G.zone end
function GetMaxPlayerLevel() return G.maxLevel end
function IsPlayerAtEffectiveMaxLevel() return G.level >= G.maxLevel end
function IsXPUserDisabled() return false end
GameRulesUtil = {}
function GetXPExhaustion() return G.rested end
function GetRestState() return G.rested > 0 and 1 or 2 end
function IsShiftKeyDown() return G.shift end
function IsInInstance() return G.inside, G.inside and "party" or "none" end
function GetInstanceInfo() return G.inside and G.instance or G.zone, "party", 1, "", 5, 0, false, 36 end
function UnitIsDeadOrGhost() return G.dead end
function BreakUpLargeNumbers(n) local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse() return (s:gsub("^,", "")) end
DECIMAL_SEPERATOR = "."
WOW_PROJECT_ID, WOW_PROJECT_MAINLINE = 1, 1
StaticPopupDialogs = {}
function StaticPopup_Show(n) G.popups[#G.popups + 1] = n end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) G.chat[#G.chat + 1] = m end }
SlashCmdList = {}
C_Timer = { After = function(s, f) G.timers[#G.timers + 1] = { at = G.now + s, f = f } end, NewTicker = function(s, f) local t = { at = G.now + s, every = s, f = f } G.timers[#G.timers + 1] = t end }

-- quests: { id, title, level, xp, done, zone header before it }
local function Q(id) for _, e in ipairs(G.log) do if e.questID == id then return e end end end
C_QuestLog = {
	GetNumQuestLogEntries = function() return #G.log end,
	GetInfo = function(i) return G.log[i] end,
	IsFailed = function() return false end,
	IsComplete = function(id) local q = Q(id) return q and q.done and not q.report or false end,
	ReadyForTurnIn = function(id) local q = Q(id) return q and q.done or false end,
	GetQuestWatchType = function(id) local q = Q(id) if q and q.untracked then return nil end return 0 end,
	GetLogIndexForQuestID = function(id) for i, e in ipairs(G.log) do if e.questID == id then return i end end end,
	GetAllCompletedQuestIDs = function() return {} end,
	GetTitleForQuestID = function(id) local q = Q(id) return q and q.title end,
}
function GetQuestLogRewardXP(id) local q = Q(id) return q and q.xp or 0 end

function hooksecurefunc() end

-- frames: remember scripts and events so tests can fire them
FRAMES = {}
local frameMT = { __index = function(_, k) return STUB end }
function CreateFrame()
	local f = setmetatable({ scripts = {}, events = {} }, frameMT)
	f.SetScript = function(self, n, fn) self.scripts[n] = fn end
	f.HookScript = function(self, n, fn) local old = self.scripts[n]; self.scripts[n] = old and function(...) old(...) fn(...) end or fn end
	f.RegisterEvent = function(self, e) self.events[e] = true end
	f.UnregisterEvent = function(self, e) self.events[e] = nil end
	f.UnregisterAllEvents = function(self) self.events = {} end
	f.CreateTexture = function() return CreateFrame() end
	f.CreateFontString = function()
		local s = CreateFrame()
		s.SetText = function(self, t) self.text = t end
		s.GetText = function(self) return self.text end
		return s
	end
	f.CreateAnimationGroup = f.CreateTexture
	f.CreateAnimation = f.CreateTexture
	f.Show = function(self) self.shown = true end
	f.Hide = function(self) self.shown = false end
	f.SetShown = function(self, v) self.shown = v and true or false end
	f.IsShown = function(self) return self.shown and true or false end
	f.IsVisible = f.IsShown
	f.IsPlaying = function() return false end
	f.GetFrameLevel = function() return 1 end
	f.GetWidth = function() return 1000 end
	f.GetHeight = function() return 12 end
	f.GetCenter = function() return nil end
	FRAMES[#FRAMES + 1] = f
	return f
end
function Fire(event, ...)
	for i = 1, #FRAMES do
		local f = FRAMES[i]
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end
-- move time on, running any timers that come due
function Wait(seconds)
	local stop = G.now + seconds
	while true do
		local best
		for i, t in ipairs(G.timers) do if t.at <= stop and (not best or t.at < G.timers[best].at) then best = i end end
		if not best then break end
		local t = table.remove(G.timers, best)
		if t.at > G.now then G.now = t.at end
		if t.every then G.timers[#G.timers + 1] = { at = G.now + t.every, every = t.every, f = t.f } end
		t.f()
	end
	G.now = stop
end

-- a tooltip that remembers its lines
function NewTooltip()
	local tt = { left = {}, right = {}, shown = true }
	local n = tt.left
	function tt:AddLine(t) self.left[#self.left + 1] = t; self.right[#self.left] = false end
	function tt:AddDoubleLine(a, b) self.left[#self.left + 1] = a; self.right[#self.left] = b end
	function tt:SetText(t) self:ClearLines(); self:AddLine(t) end
	function tt:ClearLines() self.left, self.right = {}, {} end
	function tt:NumLines() return #self.left end
	function tt:Show() self.shown = true end
	function tt:Hide() self.shown = false end
	function tt:IsShown() return self.shown end
	function tt:SetOwner(o) self.owner = o; self:ClearLines() end
	function tt:GetOwner() return self.owner end
	function tt:IsOwned(o) return self.owner == o end
	function tt:Dump() local o = {} for i, l in ipairs(self.left) do o[i] = self.right[i] and (l .. " || " .. self.right[i]) or l end return table.concat(o, "\n") end
	return tt
end
GameTooltip = NewTooltip()
function GameTooltip:GetName() return "GameTooltip" end
local function Region(side, i) return { GetText = function() local t = GameTooltip[side][i] return t or nil end, IsShown = function() return GameTooltip[side][i] and true or false end,
	GetTextColor = function() return 1, 1, 1 end, GetNumLines = function() return 1 end } end
for i = 1, 60 do _G["GameTooltipTextLeft" .. i], _G["GameTooltipTextRight" .. i] = Region("left", i), Region("right", i) end

-- settings panel: real enough that options read and write the saved variables
SETTINGS, PAGES, CONTROLS = {}, {}, {}
local function Layout(page) return { AddInitializer = function(_, i) CONTROLS[#CONTROLS + 1] = { page = page, header = i } end } end
Settings = {
	VarType = { Boolean = "boolean", Number = "number", String = "string" },
	RegisterVerticalLayoutCategory = function(name) PAGES[#PAGES + 1] = name return { name = name, GetID = function() return 1 end }, Layout(name) end,
	RegisterVerticalLayoutSubcategory = function(_, name) PAGES[#PAGES + 1] = name return { name = name, GetID = function() return 2 end }, Layout(name) end,
	RegisterAddOnCategory = function() end,
	RegisterAddOnSetting = function(cat, var, key, tbl, kind, name, default)
		assert(type(name) == "string" and default ~= nil and type(default) == kind, var)
		assert(not SETTINGS[var], "registered twice: " .. var)
		local s = { var = var, key = key, name = name, page = cat.name, cbs = {} }
		function s:GetValue() local v = tbl[key] if v == nil then return default end return v end
		function s:SetValue(v) if tbl[key] == v then return end tbl[key] = v for _, cb in ipairs(self.cbs) do cb(self, v) end end
		function s:SetValueChangedCallback(cb) self.cbs[#self.cbs + 1] = cb end
		SETTINGS[var] = s
		return s
	end,
	GetSetting = function(var) return SETTINGS[var] end,
	CreateControlTextContainer = function() local d = {} return { Add = function(_, v, t) d[#d + 1] = { value = v, label = t } end, GetData = function() return d end } end,
	CreateSliderOptions = function() return {} end,
	OpenToCategory = function() end,
}
local function Control(kind) return function(cat, s, a, b)
	local c = { page = cat.name, setting = s, kind = kind, options = type(a) == "function" and a() or nil, tip = kind == "dropdown" and b or a }
	CONTROLS[#CONTROLS + 1] = c
	return c
end end
Settings.CreateCheckbox, Settings.CreateDropdown, Settings.CreateSlider, Settings.CreateColorSwatch =
	Control("checkbox"), Control("dropdown"), Control("slider"), Control("swatch")
function CreateSettingsListSectionHeaderInitializer(t) return t end
function CreateSettingsButtonInitializer(_, t) return t end
MinimalSliderWithSteppersMixin = nil
UIParent = CreateFrame()
UISpecialFrames = {}
RAID_CLASS_COLORS = {}

ns = {}
function LoadAddonFile(name, src) local f = assert(loadstring(src, "@" .. name)) f("ExperiencePlus", ns) end
function Start()
	Fire("ADDON_LOADED", "ExperiencePlus")
	assert(ns.settingsError == nil, ns.settingsError)
	Fire("PLAYER_LOGIN")
	Fire("PLAYER_ENTERING_WORLD")
	Wait(12)
end
-- game actions
function Gain(xp) G.xp = G.xp + xp
	if G.xp >= G.xpMax then G.xp = G.xp - G.xpMax G.level = G.level + 1 G.xpMax = G.nextMax or G.xpMax Fire("PLAYER_LEVEL_UP", G.level) end
	Fire("PLAYER_XP_UPDATE") Wait(1) end
function Quest(id, xp, done, title) G.log[#G.log + 1] = { questID = id, xp = xp, done = done, title = title or ("Quest number " .. id), level = 30 } Fire("QUEST_LOG_UPDATE") Wait(1) end
function Finish(id) Q(id).done = true Fire("QUEST_LOG_UPDATE") Wait(1) end
function HandIn(id) local q = Q(id) for i, e in ipairs(G.log) do if e == q then table.remove(G.log, i) break end end
	Fire("QUEST_TURNED_IN", id, q.xp, 0) Gain(q.xp) end
function Enter() G.inside = true Fire("PLAYER_ENTERING_WORLD") Wait(2) end
function Leave() G.inside = false Fire("PLAYER_ENTERING_WORLD") Wait(2) end
function eq(a, b, what) if a ~= b then error((what or "") .. ": expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
function near(a, b, tol, what) if not a or math.abs(a - b) > tol then error((what or "") .. ": expected about " .. tostring(b) .. ", got " .. tostring(a), 2) end end
function has(text, bit) if not tostring(text):find(bit, 1, true) then error("missing '" .. bit .. "' in:\n" .. tostring(text), 2) end end
function hasnt(text, bit) if tostring(text):find(bit, 1, true) then error("unexpected '" .. bit .. "' in:\n" .. tostring(text), 2) end end
