-- ExperiencePlus: quest XP in the quest log and tracker, and a completed-quests filter
-- Forever's quest log (the panel beside the world map) and quest tracker. On clients without
-- them (TBC Anniversary's classic quest log) none of this runs.
--
-- Everything here happens after Blizzard has built the list: Experience Plus adds its own text to
-- the quest buttons, hides quests the filter leaves out and lays the list out again. Blizzard's
-- functions are never replaced, and nothing is written into the tracker's own layout, which keeps
-- quest item buttons in the tracker usable in combat.

local ADDON, ns = ...
local L = ns.L
local format = string.format

local function QuestLevel(questID)
	local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
	local info = index and C_QuestLog.GetInfo(index)
	return info and info.level
end

local function XPFor(questID, level)
	local xp = ns.QuestXP(questID, level or QuestLevel(questID), ns.GameKnowsQuestXP())
	return xp or 0
end

local function SetXPText(fs, questID, xp)
	fs:SetText(format(L["%s XP"], ns.Long(xp)))
	if ns.NextLevelXP(questID, xp) then
		fs:SetTextColor(1, 0.6, 0.2) -- gives less once you level up
	elseif ns.IsReady(questID) then
		fs:SetTextColor(ns:GetQuestColor())
	else
		fs:SetTextColor(0.7, 0.7, 0.7)
	end
end

---------------------------------------------------------------------------
-- Quest log
---------------------------------------------------------------------------
local logStrings = setmetatable({}, { __mode = "k" })

-- XP on the right of the quest's title, where Blizzard puts tags like "Elite". The title is
-- narrowed to make room, and the button grows if that wraps the title onto another line.
local function DecorateLogButton(button)
	local fs = logStrings[button]
	if not fs then
		fs = button:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		fs:SetJustifyH("RIGHT")
		fs:SetWordWrap(false)
		logStrings[button] = fs
	end
	local questID = button.questID
	local xp = (ns.db.questLogXP and questID) and XPFor(questID, button.info and button.info.level) or 0
	if xp <= 0 then fs:Hide() return end

	SetXPText(fs, questID, xp)
	local anchor = (button.TagText and button.TagText:IsShown()) and button.TagText or button.StorylineTexture
	fs:ClearAllPoints()
	fs:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
	fs:Show()

	local text = button.Text
	local before = text:GetHeight()
	text:SetPoint("RIGHT", fs, "LEFT", -4, 0)
	text:SetHeight(0) -- let it measure itself again at the new width
	local after = text:GetHeight()
	if after ~= before then button:SetHeight(button:GetHeight() + after - before) end
end

-- Hovering a quest says what the orange means
local function AddLogTooltip(button)
	local questID = button.questID or (button.info and button.info.questID)
	if not (ns.db and ns.db.questLogXP and questID) then return end
	local later = ns.NextLevelXP(questID, XPFor(questID, button.info and button.info.level))
	if not later then return end
	GameTooltip:AddLine(format(L["Drops to about %s XP at level %d."], ns.Long(later), UnitLevel("player") + 1), 1, 0.6, 0.2, true)
	GameTooltip:Show()
end
ns.AddLogTooltip = AddLogTooltip

-- Whether the quests under a header (by its quest log index) include a completed one
local function HeaderHasCompleted(headerIndex)
	local QL = C_QuestLog
	for i = headerIndex + 1, QL.GetNumQuestLogEntries() do
		local info = QL.GetInfo(i)
		if not info or info.isHeader then break end
		if info.questID and not info.isHidden and ns.IsReady(info.questID) then return true end
	end
	return false
end

local function AnyCompleted()
	local QL = C_QuestLog
	for i = 1, QL.GetNumQuestLogEntries() do
		local info = QL.GetInfo(i)
		if info and not info.isHeader and not info.isHidden and info.questID and ns.IsReady(info.questID) then return true end
	end
	return false
end

local HEADER_POOLS = { "headerFramePool", "campaignHeaderFramePool", "campaignHeaderMinimalFramePool", "covenantCallingsHeaderFramePool" }

local function AfterLogUpdate()
	local Q = QuestScrollFrame
	if not (ns.db and Q and Q.titleFramePool and Q.Contents) then return end
	local filter = ns.db.completedOnly
	local hidden = {}

	for button in Q.titleFramePool:EnumerateActive() do
		if filter and button.questID and not ns.IsReady(button.questID) then
			button:Hide()
			hidden[button.questID] = true
		else
			pcall(DecorateLogButton, button)
		end
	end

	if filter then
		-- the hidden quests' objective lines and map pins
		for _, child in ipairs({ Q.Contents:GetChildren() }) do
			if child.questID and hidden[child.questID] then child:Hide() end
		end
		-- headers left with nothing completed under them
		for _, key in ipairs(HEADER_POOLS) do
			local pool = Q[key]
			if type(pool) == "table" and pool.EnumerateActive then
				for header in pool:EnumerateActive() do
					if header.questLogIndex and not HeaderHasCompleted(header.questLogIndex) then header:Hide() end
				end
			end
		end
	end

	if ns.emptyText then ns.emptyText:SetShown(filter and not AnyCompleted()) end
	Q.Contents:Layout()
end

local function RefreshLog()
	if QuestMapFrame and QuestMapFrame:IsVisible() and QuestLogQuests_Update then
		pcall(QuestLogQuests_Update)
	end
end

---------------------------------------------------------------------------
-- Completed-quests filter: a button beside the quest log's settings button, and the same
-- choice in that settings menu
---------------------------------------------------------------------------
local FILTER_ICON = "Interface\\GossipFrame\\ActiveQuestIcon"

local function UpdateFilterButton()
	local b = ns.filterButton
	if not b then return end
	local on = ns.db.completedOnly
	b.Icon:SetDesaturated(not on)
	b.Icon:SetAlpha(on and 1 or 0.65)
	b.Selected:SetShown(on)
end

function ns:SetCompletedOnly(on)
	on = on and true or false
	-- through the settings panel when it's there, so its checkbox stays in step
	local setting = Settings and Settings.GetSetting and Settings.GetSetting("ExperiencePlus_completedOnly")
	if setting and setting:GetValue() ~= on then setting:SetValue(on) end
	self.db.completedOnly = on
	UpdateFilterButton()
	if PlaySound and SOUNDKIT then
		PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
	end
	RefreshLog()
end

local function FilterTooltip(b)
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	GameTooltip:SetText(L["Completed quests"])
	if ns.db.completedOnly then
		GameTooltip:AddLine(L["Showing only quests that are ready to hand in. Click to show all quests."], 1, 1, 1, true)
	else
		GameTooltip:AddLine(L["Click to show only quests that are ready to hand in."], 1, 1, 1, true)
	end
	GameTooltip:Show()
end

-- Forever's top row is the search box, then the "Quests: 37/40" box, then the settings button.
-- The count box is narrowed a little (its text sits on the right, with room to spare on the left)
-- so the button fits between it and the settings button.
-- The search box is left alone: resizing it while a search is active makes it report its text as
-- changed, which rebuilds the quest log, which resizes it again, every frame. That swallowed clicks
-- on the quests in the search results.
local FILTER_ROOM = 18

local function CreateFilterButton()
	local Q = QuestScrollFrame
	local gear = Q and Q.SettingsDropdown
	if ns.filterButton or not gear then return end

	local b = CreateFrame("Button", nil, gear:GetParent())
	b:SetSize(14, 14)
	-- right after the "Quests: 37/40" box, so it can never sit underneath it
	local count = _G.QuestLogCount
	if type(count) == "table" and count.GetRight and count.GetWidth and count:GetWidth() > 60 then
		count:SetWidth(count:GetWidth() - FILTER_ROOM) -- set once; Blizzard never resizes it
		b:SetPoint("LEFT", count, "RIGHT", 2, 0)
	else
		b:SetPoint("RIGHT", gear, "LEFT", -3, 0)
	end
	b:SetFrameLevel(gear:GetFrameLevel() + 1)

	b.Selected = b:CreateTexture(nil, "BACKGROUND")
	b.Selected:SetTexture("Interface\\Buttons\\UI-Quickslot-Depress")
	b.Selected:SetPoint("TOPLEFT", -3, 3)
	b.Selected:SetPoint("BOTTOMRIGHT", 3, -3)
	b.Selected:SetAlpha(0.6)

	b.Icon = b:CreateTexture(nil, "ARTWORK")
	b.Icon:SetTexture(FILTER_ICON)
	b.Icon:SetSize(14, 14)
	b.Icon:SetPoint("CENTER")

	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetTexture(FILTER_ICON)
	hl:SetSize(14, 14)
	hl:SetPoint("CENTER", b.Icon)
	hl:SetBlendMode("ADD")
	hl:SetAlpha(0.4)

	b:SetScript("OnMouseDown", function() b.Icon:SetPoint("CENTER", 1, -1) end)
	b:SetScript("OnMouseUp", function() b.Icon:SetPoint("CENTER") end)
	b:SetScript("OnClick", function(self)
		ns:SetCompletedOnly(not ns.db.completedOnly)
		if GameTooltip:IsOwned(self) then FilterTooltip(self) end
	end)
	b:SetScript("OnEnter", FilterTooltip)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local empty = Q:CreateFontString(nil, "OVERLAY", "GameFontDisable")
	empty:SetPoint("TOP", Q, "TOP", 0, -40)
	empty:SetWidth(240)
	empty:SetText(L["No quests are ready to hand in yet."])
	empty:Hide()
	ns.emptyText = empty

	ns.filterButton = b
	UpdateFilterButton()
end

local function AddToSettingsMenu()
	if not (Menu and Menu.ModifyMenu) then return end
	Menu.ModifyMenu("MENU_QUEST_MAP_FRAME_SETTINGS", function(owner, rootDescription)
		rootDescription:CreateCheckbox(L["Show only completed quests"],
			function() return ns.db.completedOnly end,
			function() ns:SetCompletedOnly(not ns.db.completedOnly) end)
	end)
end

---------------------------------------------------------------------------
-- Quest tracker
-- The XP goes on the right of the quest's name, only when the name fits on one line with room
-- to spare, so the tracker's own layout never changes.
---------------------------------------------------------------------------
local trackerStrings = setmetatable({}, { __mode = "k" })

local function TextWidth(fs)
	return fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth() or fs:GetStringWidth()
end

local function DecorateBlock(block)
	local header = block.HeaderText
	if not header then return end
	local fs = trackerStrings[block]
	if not fs then
		fs = block:CreateFontString(nil, "ARTWORK")
		fs:SetFontObject(header:GetFontObject() or "GameFontHighlightSmall")
		fs:SetJustifyH("RIGHT")
		fs:SetWordWrap(false)
		fs:SetPoint("TOPRIGHT", header, "TOPRIGHT", 0, 0)
		trackerStrings[block] = fs
	end
	local questID = block.id
	local xp = (ns.db.trackerXP and type(questID) == "number") and XPFor(questID) or 0
	if xp <= 0 then fs:Hide() return end

	SetXPText(fs, questID, xp)
	local oneLine = not header.GetNumLines or header:GetNumLines() <= 1
	local fits = oneLine and (TextWidth(header) + TextWidth(fs) + 8 <= header:GetWidth())
	fs:SetShown(fits)
end

local function HideBlockXP(block)
	local fs = trackerStrings[block]
	if fs then fs:Hide() end
end

function ns:RefreshTrackerXP()
	local tracker = _G.QuestObjectiveTracker
	if tracker and tracker.EnumerateActiveBlocks then
		tracker:EnumerateActiveBlocks(function(block) pcall(DecorateBlock, block) end)
	end
end

---------------------------------------------------------------------------
-- Setup
---------------------------------------------------------------------------
local logHooked, trackerHooked = false, false

local function Setup()
	if not logHooked and type(QuestLogQuests_Update) == "function" and QuestScrollFrame then
		logHooked = true
		hooksecurefunc("QuestLogQuests_Update", function() pcall(AfterLogUpdate) end)
		if type(QuestMapLogTitleButton_OnEnter) == "function" then
			hooksecurefunc("QuestMapLogTitleButton_OnEnter", function(button) pcall(AddLogTooltip, button) end)
		end
		pcall(CreateFilterButton)
		pcall(AddToSettingsMenu)
	end
	local tracker = _G.QuestObjectiveTracker
	if not trackerHooked and tracker and type(tracker.EndLayout) == "function" and tracker.EnumerateActiveBlocks then
		trackerHooked = true
		hooksecurefunc(tracker, "EndLayout", function(self)
			self:EnumerateActiveBlocks(function(block) pcall(DecorateBlock, block) end)
		end)
		if type(tracker.OnFreeBlock) == "function" then
			hooksecurefunc(tracker, "OnFreeBlock", function(_, block) HideBlockXP(block) end)
		end
	end
	return logHooked and trackerHooked
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:SetScript("OnEvent", function(self, event)
	if not ns.ModernLog() then
		if event == "PLAYER_LOGIN" then self:UnregisterAllEvents() end
		return
	end
	if Setup() then self:UnregisterAllEvents() end
end)

-- settings changes and quest XP updates
ns:OnUpdateAll(function()
	if not ns.loggedIn then return end
	UpdateFilterButton()
	ns:RefreshTrackerXP()
	local level = UnitLevel("player")
	if ns.questLogLevel ~= level then -- levelled up: XP and warnings have changed
		ns.questLogLevel, ns.questLogDirty = level, true
	end
	if ns.questLogDirty then
		ns.questLogDirty = false
		RefreshLog()
	end
end)
