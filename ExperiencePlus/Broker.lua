-- ExperiencePlus: data broker feed (LibDataBroker-1.1)
-- Shows your XP on Titan Panel, ElvUI's data texts, Bazooka, ChocolateBar and any other data
-- broker display. Hover it for the full Experience Plus tooltip, click it for your questing
-- stats, right-click for options. What its text shows is set under Options > Other.

local ADDON, ns = ...
local L = ns.L
local format = string.format

local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
if not LDB then return end

ns.BROKER_CHOICES = {
	{ value = "pctTime", name = L["Percent and time to level"] },
	{ value = "barTextPercent", name = L["Percent"] },
	{ value = "barTextCurrent", name = L["Current / max XP"] },
	{ value = "barTextToGo", name = L["XP to level"] },
	{ value = "barTextTime", name = L["Time to level"] },
	{ value = "barTextRate", name = L["XP per hour"] },
	{ value = "barTextQuests", name = L["Completed quest XP"] },
}

local obj = LDB:NewDataObject("Experience Plus", {
	type = "data source",
	label = L["XP"],
	text = L["XP"],
	icon = "Interface\\Icons\\INV_Misc_Book_09",
})
if not obj then return end -- another copy already registered it
ns.broker = obj

local function Text()
	if ns:IsCapped() then return format(L["Level %d"], UnitLevel("player")) end
	local choice = ns.db.brokerText or "pctTime"
	if choice == "pctTime" then
		local pct, time = ns.BarItemText("barTextPercent"), ns.BarItemText("barTextTime")
		if pct and time then return pct .. "  |  " .. time end
		return pct or L["XP"]
	end
	-- the item's own text, or what it would say with nothing to show yet
	return ns.BarItemText(choice) or (choice == "barTextQuests" and format(L["+%s quests"], "0")) or "..."
end

function ns:UpdateBroker()
	if not self.db then return end
	local ok, text = pcall(Text)
	obj.text = ok and text or L["XP"]
end

function obj.OnTooltipShow(tt)
	if not ns.db then return end
	if ns:IsCapped() then
		tt:AddLine("Experience Plus", 1, 1, 1)
		tt:AddLine(L["Click for questing stats, right-click for options"], 0.5, 0.5, 0.5)
	else
		ns:FillTooltip(tt, true, "compartment")
	end
end

function obj.OnClick(_, button)
	if not ns.db then return end
	if button == "RightButton" then
		if not (ns.OpenSettings and ns.OpenSettings()) then SlashCmdList.EXPERIENCEPLUS("report") end
	else
		ns:ToggleStats()
	end
end

ns:OnUpdateAll(function() if ns.loggedIn then ns:UpdateBroker() end end)
