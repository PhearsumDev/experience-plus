-- ExperiencePlus: text on the experience bar
-- Choose what the bar's text shows (current / max, percent, XP to level, time to level, XP/hr,
-- quest XP, rested) and
-- where each part sits: left, centre or right. Parts that share a spot are joined with " | ".
-- Left at the default (current / max in the centre, nothing else), Blizzard's own text is left
-- exactly as it is. Otherwise Blizzard's text is faded out and ours is shown whenever Blizzard
-- would show its own: on hover, or all the time if you've turned that on in the game's options.
-- Dominos' bar isn't touched; Dominos has its own text settings.

local ADDON, ns = ...
local L = ns.L
local floor, format = math.floor, string.format

ns.BAR_TEXT_ITEMS = {
	{ key = "barTextCurrent", name = L["Current / max XP"],   tip = L["Your XP and the XP needed for the level, like 1,000 / 10,000."] },
	{ key = "barTextPercent", name = L["Percent"],            tip = L["How far through the level you are, like 10%."] },
	{ key = "barTextToGo",    name = L["XP to level"],        tip = L["XP still needed to level, like 9,000 to go."] },
	{ key = "barTextTime",    name = L["Time to level"],      tip = L["How long until you level at your current XP per hour, like 1h 23m to level. Hidden until you've earned some XP."] },
	{ key = "barTextRate",    name = L["XP per hour"],        tip = L["Your current XP per hour, like 12,000 XP/hr. Hidden until you've earned some XP."] },
	{ key = "barTextQuests",  name = L["Completed quest XP"], tip = L["XP waiting in your completed quests, like +1,650 quests. Hidden while you have none."] },
	{ key = "barTextRested",  name = L["Rested XP"],          tip = L["Your rested XP, like 3,000 rested. Hidden while you have none."] },
}
ns.BAR_TEXT_POSITIONS = {
	{ value = "off",    name = L["Off"] },
	{ value = "left",   name = L["Left"] },
	{ value = "center", name = L["Centre"] },
	{ value = "right",  name = L["Right"] },
}

-- Ready-made layouts for the main options page. "custom" is anything else.
ns.BAR_TEXT_PRESETS = {
	{ value = "default",  name = L["Blizzard's"], parts = { barTextCurrent = "center" } },
	{ value = "percent",  name = L["Percent"],    parts = { barTextPercent = "center" } },
	{ value = "leveling", name = L["Leveling"],   parts = { barTextPercent = "left", barTextCurrent = "center", barTextTime = "right" } },
	{ value = "quests",   name = L["Quests"],     parts = { barTextCurrent = "center", barTextQuests = "right" } },
	{ value = "all",      name = L["Everything"], parts = { barTextPercent = "left", barTextQuests = "left", barTextCurrent = "center",
		barTextTime = "center", barTextRate = "center", barTextToGo = "right", barTextRested = "right" } },
	{ value = "custom",   name = L["Custom"] },
}

-- which preset the current choices add up to
function ns:BarTextPreset()
	for _, p in ipairs(ns.BAR_TEXT_PRESETS) do
		local same = p.parts ~= nil
		for _, item in ipairs(ns.BAR_TEXT_ITEMS) do
			if same and self.db[item.key] ~= (p.parts[item.key] or "off") then same = false end
		end
		if same then return p.value end
	end
	return "custom"
end

local SEP = "  |  "
local barTexts = {}

function ns:BarTextIsDefault()
	local db = self.db
	if not db or db.barTextCurrent ~= "center" then return false end
	for i = 2, #ns.BAR_TEXT_ITEMS do
		if db[ns.BAR_TEXT_ITEMS[i].key] ~= "off" then return false end
	end
	return true
end

local function ItemText(key)
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	if maxXP <= 0 then return nil end
	if key == "barTextCurrent" then
		return ns.Long(cur) .. " / " .. ns.Long(maxXP)
	elseif key == "barTextPercent" then
		return ns.Pct(cur / maxXP * 100)
	elseif key == "barTextToGo" then
		return format(L["%s to go"], ns.Long(maxXP - cur))
	elseif key == "barTextTime" then
		local eta = ns.GetETA and ns:GetETA()
		if eta then return format(L["%s to level"], ns.Time(eta)) end
	elseif key == "barTextRate" then
		local rate = ns.GetRate and ns:GetRate()
		if rate and rate > 0 then return format(L["%s XP/hr"], ns.Long(rate)) end
	elseif key == "barTextQuests" then
		local q = ns.quests and ns.quests.total or 0
		if ns.db.showQuestXP and q > 0 then
			local landing = ns:LandingText()
			return landing and format(L["+%s quests (%s)"], ns.Long(q), landing) or format(L["+%s quests"], ns.Long(q))
		end
	elseif key == "barTextRested" then
		local exh = (GetXPExhaustion and GetXPExhaustion()) or 0
		if exh > 0 then return format(L["%s rested"], ns.Long(exh)) end
	end
end

ns.BarItemText = ItemText

-- the text for each spot, in the order the parts are listed
function ns:BarTextParts()
	local parts = { left = {}, center = {}, right = {} }
	for _, item in ipairs(ns.BAR_TEXT_ITEMS) do
		local pos = self.db[item.key]
		if parts[pos] then
			local text = ItemText(item.key)
			if text then table.insert(parts[pos], text) end
		end
	end
	return {
		left = table.concat(parts.left, SEP),
		center = table.concat(parts.center, SEP),
		right = table.concat(parts.right, SEP),
	}
end

local function Update(t)
	local custom = not ns:BarTextIsDefault()
	local visible
	if t.blizz then
		-- Blizzard decides when the text shows; we only change what it says
		t.blizz:SetAlpha(custom and 0 or 1)
		visible = custom and t.blizz:IsShown()
	else
		-- the standalone bar: on hover, or always if the game's "always show XP text" is on
		visible = t.hover or (GetCVarBool and GetCVarBool("xpBarText"))
	end
	if visible and not ns:IsCapped() then
		local parts = ns:BarTextParts()
		for pos, fs in pairs(t.strings) do
			fs:SetText(parts[pos])
			fs:SetShown(parts[pos] ~= "")
		end
	else
		for _, fs in pairs(t.strings) do fs:Hide() end
	end
end

-- parent: frame to draw on; anchor: the bar; blizz: Blizzard's own text (nil for the standalone bar);
-- inset: how far the left and right text sit in from the bar's ends; y: vertical nudge
function ns:AttachBarText(parent, anchor, blizz, inset, y)
	inset = inset or 6
	y = y or 1
	local t = { blizz = blizz, strings = {} }
	local font = blizz and blizz.GetFontObject and blizz:GetFontObject()
	local layer, sub = "OVERLAY", 7
	if blizz and blizz.GetDrawLayer then layer, sub = blizz:GetDrawLayer() end
	local spots = {
		left   = { "LEFT", inset, "LEFT" },
		center = { "CENTER", 0, "CENTER" },
		right  = { "RIGHT", -inset, "RIGHT" },
	}
	for pos, s in pairs(spots) do
		local fs = parent:CreateFontString(nil, layer or "OVERLAY", nil, sub)
		if font then
			fs:SetFontObject(font)
		elseif blizz and blizz.GetFont and blizz:GetFont() then
			fs:SetFont(blizz:GetFont())
		else
			fs:SetFontObject("TextStatusBarText")
		end
		fs:SetPoint(s[1], anchor, s[1], s[2], y)
		fs:SetJustifyH(s[3])
		fs:SetWordWrap(false)
		fs:Hide()
		t.strings[pos] = fs
	end
	if blizz then
		local function Sync() pcall(Update, t) end
		for _, method in ipairs({ "Show", "Hide", "SetShown", "SetText" }) do
			if type(blizz[method]) == "function" then hooksecurefunc(blizz, method, Sync) end
		end
	end
	barTexts[#barTexts + 1] = t
	pcall(Update, t)
	return t
end

-- Blizzard's experience bar: modern layouts keep the text on OverlayFrame, older ones on the bar
function ns:AttachBlizzardBarText(c)
	local blizz, parent
	if c.modern then
		local overlay = c.host and c.host.OverlayFrame
		blizz, parent = overlay and overlay.Text, overlay
	else
		blizz = c.sb.TextString or _G.MainMenuBarExpText
		parent = blizz and blizz:GetParent()
	end
	if not (blizz and parent and parent.CreateFontString) then return end
	-- Blizzard's end caps cover the first few pixels of the bar. Blizzard raises its own text a
	-- pixel, which leaves numbers sitting high; ours sits level with the bar's middle instead
	self:AttachBarText(parent, c.sb, blizz, 20, 0)
end

function ns:AttachStandaloneBarText(f)
	local layer = CreateFrame("Frame", nil, f.sb)
	layer:SetAllPoints(f.sb)
	layer:SetFrameLevel(f.sb:GetFrameLevel() + 3)
	local t = self:AttachBarText(layer, f.sb, nil)
	f:HookScript("OnEnter", function() t.hover = true; pcall(Update, t) end)
	f:HookScript("OnLeave", function() t.hover = false; pcall(Update, t) end)
end

function ns:RefreshBarText()
	for _, t in ipairs(barTexts) do pcall(Update, t) end
end

ns:OnUpdateAll(function()
	if ns.loggedIn then ns:RefreshBarText() end
end)

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("CVAR_UPDATE")
watcher:SetScript("OnEvent", function() ns:RefreshBarText() end)
