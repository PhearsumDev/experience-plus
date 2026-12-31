-- ExperiencePlus: Core
-- Tracks completed-quest XP, XP per hour and time to level. Drawing lives in Bar.lua.

local ADDON, ns = ...
local L = ns.L

ns.defaults = {
	showQuestXP = true,   -- coloured segment for completed quests
	questColor  = "ff9ef2c7", -- AARRGGBB, pastel mint
	colorPreset = "mint",
	restedOverlap = true,       -- give the part of the segment over rested XP its own colour
	restedColor = "ff5ecfd6",   -- AARRGGBB, soft teal (between mint and the rested blue)
	-- Blizzard's own experience bar colours. While these match the defaults, Blizzard's bar art
	-- is left completely alone; change one and that part of the bar is recoloured.
	xpColor       = "ff94008c", -- Blizzard's XP purple (0.58, 0, 0.55)
	restedXPColor = "ff0063e0", -- Blizzard's rested blue (0, 0.39, 0.88)
	pulse       = true,   -- soft breathing glow on the segment
	onlyTracked = false,  -- count only quests you're tracking
	groupByZone = false,  -- tooltip: completed quests grouped under their zone
	fullTooltip = false,  -- tooltip: always show everything, not just while Shift is held
	hideDividers = false, -- hide the lines that split the experience bar into segments
	questLogXP = true,    -- XP beside each quest in the quest log (Forever)
	outlevelWarning = true, -- point out quests that give less XP once you level up (Forever)
	trackerXP = true,     -- XP beside each quest in the quest tracker (Forever)
	completedOnly = false, -- quest log filter: only quests that are ready to hand in
	-- text on the bar: "off", "left", "center" or "right" for each part (see BarText.lua)
	barTextPreset  = "default", -- kept in step with the parts below
	barTextCurrent = "center",
	barTextPercent = "off",
	barTextToGo    = "off",
	barTextTime    = "off",
	barTextRate    = "off",
	barTextQuests  = "off",
	barTextRested  = "off",
	levelSummary = true,  -- print a summary in chat (only you see it) when you level up
	dungeonSummaryMode = "popup", -- when you leave a dungeon: "popup", "chat", "both" or "off"
	brokerText  = "pctTime", -- what the data broker feed (Titan Panel, ElvUI...) shows
	readyAlert   = true,  -- tell you when your completed quests are enough to level up
	statsRange   = "all",      -- stats window: "session", "level" or "all"
	statsTab     = "overview", -- stats window tab
	rateWindow  = 15,     -- minutes of history used for XP/hr
	standalone  = false,  -- force our own bar (for UIs that hide Blizzard's)
	locked      = true,
	width       = 520,
	pos         = nil,
}

local SESSION_RESUME = 15 * 60 -- log back in within 15 min and the session carries on
local HISTORY_KEEP   = 60 * 60 -- always keep at least an hour of gains

-- count/total/list: the completed quests that count towards the bar.
-- skipped: completed quests left out because they aren't tracked (only with "only tracked" on).
-- unknown: completed quests whose XP this client can't tell us (Classic without Questie).
ns.quests = { total = 0, count = 0, list = {}, skipped = {}, unknown = {} }

---------------------------------------------------------------------------
-- Small helpers
---------------------------------------------------------------------------
local floor, max, min, format = math.floor, math.max, math.min, string.format

-- Forever and retail run the modern client; TBC Anniversary and other Classic clients don't.
ns.isClassic = WOW_PROJECT_ID ~= nil and WOW_PROJECT_MAINLINE ~= nil and WOW_PROJECT_ID ~= WOW_PROJECT_MAINLINE

local function Now()
	return (GetServerTime and GetServerTime()) or time()
end
ns.Now = Now

function ns.Long(n)
	n = floor((n or 0) + 0.5)
	if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
	return tostring(n)
end

function ns.Short(n)
	n = n or 0
	if n >= 1e6 then return format("%.1fm", n / 1e6) end
	if n >= 1e5 then return format("%dk", floor(n / 1e3 + 0.5)) end
	if n >= 1e3 then return format("%.1fk", n / 1e3) end
	return tostring(floor(n + 0.5))
end

-- a share of the level: whole numbers from 10% up, one decimal below that
function ns.Pct(p)
	p = p or 0
	if p <= 0 then return "0%" end
	if p >= 10 then return format("%d%%", floor(p)) end
	local point = DECIMAL_SEPERATOR or "."
	if p < 0.1 then return "<0" .. point .. "1%" end
	return (format("%.1f%%", floor(p * 10) / 10):gsub("%.", point))
end

-- XP still needed this level, now and after handing in the completed quests that are counted
function ns:XPToLevel()
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	if not maxXP or maxXP <= 0 then return 0, 0, 0, 0 end
	local need = max(maxXP - cur, 0)
	local after = max(need - ((self.quests and self.quests.total) or 0), 0)
	return need, need / maxXP * 100, after, after / maxXP * 100
end

function ns.Time(sec)
	if not sec or sec ~= sec or sec == math.huge or sec < 0 then return "?" end
	sec = floor(sec + 0.5)
	if sec >= 86400 then return format(L["%dd %dh"], floor(sec / 86400), floor(sec % 86400 / 3600)) end
	if sec >= 3600 then return format(L["%dh %02dm"], floor(sec / 3600), floor(sec % 3600 / 60)) end
	if sec >= 60 then return format(L["%dm"], floor(sec / 60)) end
	return L["<1m"]
end

function ns:Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cffffd100Experience Plus|r: " .. msg)
end

local listeners = {}
function ns:OnUpdateAll(fn) listeners[#listeners + 1] = fn end
function ns:FireUpdate()
	for i = 1, #listeners do listeners[i]() end
end

---------------------------------------------------------------------------
-- Quest segment colour
---------------------------------------------------------------------------
ns.COLOR_PRESETS = {
	{ key = "mint",     name = "Mint",     hex = "ff9ef2c7" },
	{ key = "gold",     name = "Gold##colour",     hex = "ffffc21f" },
	{ key = "sky",      name = "Sky",      hex = "ff8fd3ff" },
	{ key = "lavender", name = "Lavender", hex = "ffc9b3ff" },
	{ key = "rose",     name = "Rose",     hex = "ffff9ec2" },
	{ key = "peach",    name = "Peach",    hex = "ffffc49e" },
}

function ns.PresetByKey(key)
	for _, p in ipairs(ns.COLOR_PRESETS) do
		if p.key == key then return p end
	end
end

function ns.PresetForHex(hex)
	hex = (hex or ""):lower()
	for _, p in ipairs(ns.COLOR_PRESETS) do
		if p.hex == hex then return p.key end
	end
end

function ns.HexToRGB(hex)
	hex = (hex or ""):gsub("^#", "")
	if #hex == 6 then hex = "ff" .. hex end
	local r, g, b = tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16), tonumber(hex:sub(7, 8), 16)
	if not (r and g and b) then return 0.62, 0.95, 0.78 end
	return r / 255, g / 255, b / 255
end

function ns.RGBToHex(r, g, b)
	return format("ff%02x%02x%02x", floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
end

-- Names used by /xpp color <name> and the colour picker.
ns.COLOR_TARGETS = {
	quest    = "questColor",
	overlap  = "restedColor",
	rested   = "restedColor",   -- 1.1.0 name for the overlap colour, kept working
	xp       = "xpColor",
	restedxp = "restedXPColor",
}

ns.colorSettings = {}

function ns:GetColor(key)
	return ns.HexToRGB(self.db and self.db[key] or ns.defaults[key])
end

function ns:GetQuestColor()  return self:GetColor("questColor") end
function ns:GetRestedColor() return self:GetColor("restedColor") end

-- True when the player has changed this colour away from its default.
function ns:IsCustomColor(key)
	local v = self.db and self.db[key]
	return v ~= nil and v:lower() ~= ns.defaults[key]
end

function ns:SetColor(key, hex)
	hex = hex:lower()
	-- Go through the settings panel first so its colour square redraws, then make sure it's saved.
	local setting = self.colorSettings[key]
	if setting then setting:SetValue(hex) end
	self.db[key] = hex
	if key == "questColor" then
		self.db.colorPreset = ns.PresetForHex(hex) or "custom"
	end
	self:FireUpdate()
end

function ns:SetQuestColor(hex)  self:SetColor("questColor", hex) end
function ns:SetRestedColor(hex) self:SetColor("restedColor", hex) end

function ns:ResetBarColors()
	self:SetColor("xpColor", ns.defaults.xpColor)
	self:SetColor("restedXPColor", ns.defaults.restedXPColor)
end

-- which: a key of ns.COLOR_TARGETS (defaults to the quest colour)
function ns:OpenColorPicker(which)
	if not ColorPickerFrame then return end
	local key = ns.COLOR_TARGETS[which or "quest"] or "questColor"
	local r, g, b = self:GetColor(key)
	local previous = self.db[key]
	local function Picked()
		local nr, ng, nb = ColorPickerFrame:GetColorRGB()
		ns:SetColor(key, ns.RGBToHex(nr, ng, nb))
	end
	local function Cancelled()
		ns:SetColor(key, previous)
	end
	if ColorPickerFrame.SetupColorPickerAndShow then
		ColorPickerFrame:SetupColorPickerAndShow({ r = r, g = g, b = b, swatchFunc = Picked, cancelFunc = Cancelled })
	else
		ColorPickerFrame.func, ColorPickerFrame.cancelFunc = Picked, Cancelled
		ColorPickerFrame.hasOpacity = false
		ColorPickerFrame:SetColorRGB(r, g, b)
		ColorPickerFrame:Hide()
		ColorPickerFrame:Show()
	end
end

---------------------------------------------------------------------------
-- Level state
---------------------------------------------------------------------------
function ns:IsCapped()
	if IsXPUserDisabled and IsXPUserDisabled() then return true end
	if UnitXPMax("player") <= 0 then return true end
	if GameRulesUtil and GameRulesUtil.IsPlayerAtEffectiveMaxLevel then
		local ok, capped = pcall(GameRulesUtil.IsPlayerAtEffectiveMaxLevel)
		if ok then return capped end
	end
	if IsPlayerAtEffectiveMaxLevel then return IsPlayerAtEffectiveMaxLevel() end
	if GetMaxPlayerLevel then return UnitLevel("player") >= GetMaxPlayerLevel() end
	return false
end

---------------------------------------------------------------------------
-- Where your completed quests would land you: "Level 54 + 30%"
-- The game only says how much XP your current level needs. The original levelling table below is
-- used for later levels while it agrees with your current one; otherwise whatever your
-- characters have seen for themselves is, and failing that the XP left over is shown as a number.
---------------------------------------------------------------------------
local LEVEL_XP = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900,
	14400, 16000, 17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400,
	44300, 47400, 50800, 54500, 58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000,
	106300, 111800, 117500, 123200, 129100, 135100, 141200, 147500, 153900, 160400, 167100, 173900,
	180800, 187900, 195000, 202300, 209800 }

function ns:RememberLevelXP()
	local maxXP = UnitXPMax("player")
	if not (self.db and maxXP and maxXP > 0) or self:IsCapped() then return end
	self.db.levelXP = self.db.levelXP or {}
	self.db.levelXP[UnitLevel("player")] = maxXP
end

local function XPForLevel(level)
	if LEVEL_XP[UnitLevel("player")] == UnitXPMax("player") then return LEVEL_XP[level] end
	return ns.db.levelXP and ns.db.levelXP[level]
end

-- nil if your completed quests won't level you. Otherwise the level, then how far into it
-- (0 to 1), or nil and the XP left over if that level's size isn't known.
function ns:Landing()
	local level, need = UnitLevel("player"), UnitXPMax("player")
	local xp = UnitXP("player") + self.quests.total
	if need <= 0 or self.quests.total <= 0 or xp < need or self:IsCapped() then return end
	local cap = GetMaxPlayerLevel and GetMaxPlayerLevel()
	while need and xp >= need do
		xp, level = xp - need, level + 1
		if type(cap) == "number" and level >= cap then return level end
		need = XPForLevel(level)
	end
	if not need then return level, nil, xp end
	return level, xp / need
end

function ns:LandingText()
	local level, share, left = self:Landing()
	if not level then return end
	if share and share >= 0.01 then return format(L["Level %d + %s"], level, ns.Pct(share * 100)) end
	if left and left > 0 then return format(L["Level %d + %s"], level, format(L["%s XP"], ns.Long(left))) end
	return format(L["Level %d"], level)
end

---------------------------------------------------------------------------
-- Completed quests
---------------------------------------------------------------------------
-- The quest log is read two ways: the modern C_QuestLog API (Forever, retail) and the older
-- GetQuestLogTitle API (TBC Anniversary and other Classic clients).
local function ModernLog()
	local QL = C_QuestLog
	return QL and QL.GetNumQuestLogEntries and QL.GetInfo
end
ns.ModernLog = ModernLog

-- Forever and retail answer "how much XP does this quest give" for any quest. The older quest API
-- (TBC Anniversary and the Classic clients after it) answers for whichever quest is selected
-- instead, so its answer is never used there, whatever functions that client happens to have.
local CLIENT = GetBuildInfo and select(4, GetBuildInfo())
function ns.GameKnowsQuestXP()
	if type(CLIENT) == "number" and CLIENT >= 20000 and CLIENT < 100000 then return false end
	return (ModernLog() and GetQuestLogRewardXP) and true or false
end

local function IsReadyForTurnIn(questID)
	local QL = C_QuestLog
	if QL.IsFailed and QL.IsFailed(questID) then return false end
	if QL.ReadyForTurnIn and QL.ReadyForTurnIn(questID) then return true end
	if QL.IsComplete and QL.IsComplete(questID) then return true end
	return false
end

ns.IsReady = IsReadyForTurnIn -- the bar, the quest log and its filter all go by this

-- Classic: isComplete is 1 when done and -1 when failed. Quests with nothing to do
-- ("Report to Goldshire") have no objectives and are ready as soon as you accept them.
local function IsReadyForTurnInClassic(questID, isComplete)
	if isComplete == 1 then return true end
	if isComplete == -1 then return false end
	local QL = C_QuestLog
	if QL and QL.GetQuestObjectives then
		local objectives = QL.GetQuestObjectives(questID)
		return type(objectives) == "table" and #objectives == 0
	end
	return false
end

local function IsTracked(questID, logIndex)
	local QL = C_QuestLog
	if QL and QL.GetQuestWatchType then return QL.GetQuestWatchType(questID) ~= nil end
	if QL and QL.IsQuestWatched then return QL.IsQuestWatched(questID) and true or false end
	if IsQuestWatched then return IsQuestWatched(logIndex) and true or false end
	return true -- can't tell, so don't leave anything out
end

-- Classic clients don't give addons quest XP. Questie carries its own quest XP data,
-- so when it's installed we ask it instead.
local function QuestieXP()
	local loader = _G.QuestieLoader
	if type(loader) ~= "table" or type(loader.ImportModule) ~= "function" then return end
	local ok, mod = pcall(loader.ImportModule, loader, "QuestXP")
	if ok and type(mod) == "table" and type(mod.GetQuestLogRewardXP) == "function" and mod.db then
		return mod
	end
end

function ns.HasQuestieXP()
	return QuestieXP() ~= nil
end

---------------------------------------------------------------------------
-- Quest XP you've learned from your own turn-ins (account-wide).
-- ExperiencePlusDB.questXP[questID] = { xp = XP received, level = your level then,
--                                       qlevel = the quest's level if known }
-- Used when neither the game nor Questie knows a quest's XP. If you're now a different
-- level, it's adjusted with the same level scaling Questie uses.
---------------------------------------------------------------------------
local function LevelMultiplier(questLevel, playerLevel)
	local m = 2 * (questLevel - playerLevel) + 20
	if m < 1 then return 1 end
	if m > 10 then return 10 end
	return m
end

-- The game's rounding for quest XP (the same steps Questie uses).
local function RoundQuestXP(xp)
	if xp <= 100 then return 5 * floor((xp + 2) / 5) end
	if xp <= 500 then return 10 * floor((xp + 5) / 10) end
	if xp <= 1000 then return 25 * floor((xp + 12) / 25) end
	return 50 * floor((xp + 25) / 50)
end

function ns:LearnQuestXP(questID, xp, playerLevel)
	if not (self.db and questID and xp and xp > 0) then return end
	self.db.questXP = self.db.questXP or {}
	self.db.questXP[questID] = { xp = xp, level = playerLevel or UnitLevel("player"),
		qlevel = ns.questLevels and ns.questLevels[questID] or nil }
end

-- Turn-ins recorded by the stats (1.8+) on any character count as learned too.
function ns:SeedLearnedQuestXP()
	if not (self.db and self.db.chars) then return end
	self.db.questXP = self.db.questXP or {}
	local learned = self.db.questXP
	for _, char in pairs(self.db.chars) do
		local recent = char.stats and char.stats.recent
		for _, r in ipairs(recent or {}) do
			if r.id and (r.xp or 0) > 0 and not learned[r.id] then
				learned[r.id] = { xp = r.xp, level = r.level }
			end
		end
	end
end

function ns.LearnedQuestXP(questID, questLevel)
	local rec = ns.db and ns.db.questXP and ns.db.questXP[questID]
	if not rec or (rec.xp or 0) <= 0 then return end
	local ql = questLevel or rec.qlevel
	local now = UnitLevel("player")
	if not ql or not rec.level or rec.level == now then return rec.xp end
	local before, after = LevelMultiplier(ql, rec.level), LevelMultiplier(ql, now)
	if before == after then return rec.xp end
	return RoundQuestXP(rec.xp * 10 / before * after / 10)
end

-- Returns the XP a quest gives, and where it came from ("game", "questie", "learned"
-- or nil if unknown).
-- The game's own figure is used where it can be trusted (useGame): Forever and retail
-- answer per quest. TBC Anniversary's older quest API answers for whichever quest is
-- selected instead, so there it comes from Questie, then your own past turn-ins.
function ns.QuestXP(questID, questLevel, useGame)
	if useGame and GetQuestLogRewardXP then
		local xp = GetQuestLogRewardXP(questID) or 0
		if xp > 0 then return xp, "game" end
	end
	local questie = QuestieXP()
	if questie then
		local ok, qxp = pcall(questie.GetQuestLogRewardXP, questie, questID)
		if ok and type(qxp) == "number" and qxp > 0 then return qxp, "questie" end
	end
	local learned = ns.LearnedQuestXP(questID, questLevel)
	if learned and learned > 0 then return learned, "learned" end
	return 0, nil
end

---------------------------------------------------------------------------
-- Forever pays full XP for quests up to 5 levels below you, then 80%, 60%, and 50% from 8 levels
-- on. (Vanilla and TBC keep falling, to 10%.) Checked against real turn-ins on the live game.
-- The game's own figure already has this taken off for your level now.
---------------------------------------------------------------------------
local IS_FOREVER = type(CLIENT) == "number" and CLIENT >= 16000 and CLIENT < 17000
ns.isForever = IS_FOREVER

local function ForeverShare(questLevel, playerLevel)
	return max(5, min(10, 2 * (questLevel - playerLevel) + 20))
end

-- What a quest in your log will give once you level up, if that's less than the xp it gives now.
-- Close rather than exact: the game rounds, so it can be one step out.
function ns.NextLevelXP(questID, xp)
	if not (IS_FOREVER and ns.db and ns.db.outlevelWarning and questID and (xp or 0) > 0) then return end
	local level = UnitLevel("player")
	-- nothing gives XP at the level cap, so there's no use singling quests out just before it
	if GetMaxPlayerLevel and level + 1 >= GetMaxPlayerLevel() then return end
	local QL = C_QuestLog
	local index = QL and QL.GetLogIndexForQuestID and QL.GetLogIndexForQuestID(questID)
	local info = index and QL.GetInfo(index)
	if not info or info.isScaling or (info.level or 0) <= 0 then return end
	local now, after = ForeverShare(info.level, level), ForeverShare(info.level, level + 1)
	if after >= now then return end
	local later = RoundQuestXP(xp * after / now)
	if later < xp then return later end
end

-- Lists every quest in the log: calls fn(logIndex, questID, title, isReady, level, zone).
-- zone is the quest log header the quest sits under (usually its zone).
local function EachQuest(fn)
	local zone
	if ModernLog() then
		local QL = C_QuestLog
		for i = 1, QL.GetNumQuestLogEntries() do
			local info = QL.GetInfo(i)
			if info and info.isHeader then zone = info.title end
			local id = info and info.questID
			if id and id > 0 and not info.isHeader and not info.isHidden then
				fn(i, id, info.title, IsReadyForTurnIn(id), info.level, zone)
			end
		end
	elseif GetNumQuestLogEntries and GetQuestLogTitle then
		for i = 1, (GetNumQuestLogEntries()) do
			local title, questLevel, _, isHeader, _, isComplete, _, id = GetQuestLogTitle(i)
			if title and isHeader then zone = title end
			if title and not isHeader and id and id > 0 then
				fn(i, id, title, IsReadyForTurnInClassic(id, isComplete), questLevel, zone)
			end
		end
	end
end

function ns:ScanQuests()
	-- While changing zones the client briefly reports every quest as having no objectives,
	-- which would read as complete. Keep the last result until the loading screen is done.
	if self.loading then return end

	local q = self.quests
	wipe(q.list)
	wipe(q.skipped)
	q.unknown = q.unknown or {}
	wipe(q.unknown)
	q.total, q.count = 0, 0
	q.fading, q.fadeLoss = 0, 0 -- counted quests that give less once you level up, and how much less
	local onlyTracked = self.db and self.db.onlyTracked

	local useGame = ns.GameKnowsQuestXP()
	self.gameQuestXP = useGame

	ns.questTitles = ns.questTitles or {}
	ns.questLevels = ns.questLevels or {}
	EachQuest(function(i, id, title, ready, questLevel, zone)
		-- remembered for naming quests and learning their XP once they're handed in
		if title then ns.questTitles[id] = title end
		if questLevel and questLevel > 0 then ns.questLevels[id] = questLevel end
		if not ready then return end
		local xp, source = ns.QuestXP(id, questLevel, useGame)
		local entry = { title = title or format(L["Quest %d"], id), xp = xp, questID = id, source = source, zone = zone }
		if onlyTracked and not IsTracked(id, i) then
			q.skipped[#q.skipped + 1] = entry
		elseif xp > 0 then
			q.count = q.count + 1
			q.total = q.total + xp
			q.list[q.count] = entry
			local later = useGame and ns.NextLevelXP(id, xp)
			if later then
				entry.fades = true
				q.fading, q.fadeLoss = q.fading + 1, q.fadeLoss + xp - later
			end
		else
			-- XP unknown: still listed, so nothing goes missing quietly
			q.unknown[#q.unknown + 1] = entry
		end
	end)

	if self.MaybeShowQuestieNotice then self:MaybeShowQuestieNotice() end

	table.sort(q.skipped, function(a, b) return a.xp > b.xp end)
	table.sort(q.list, function(a, b) return a.xp > b.xp end)
end

-- Every finished quest's XP, tracked or not: the total, and { [questID] = xp }.
-- Comparing it before and after a stretch of play credits a quest to where it was finished
-- rather than where it was handed in (see Dungeon.lua).
function ns:ReadyPool()
	local total, ready = 0, {}
	for _, list in ipairs({ self.quests.list, self.quests.skipped }) do
		for _, e in ipairs(list) do
			total = total + e.xp
			ready[e.questID] = e.xp
		end
	end
	return total, ready
end

-- Remember what was already finished when the session (and any run in progress) began.
-- Called a few seconds after login, once the game has sent quest rewards.
function ns:MarkReadyPool()
	if not self.session then return end
	local total, ready = self:ReadyPool()
	local s = self.session
	if not (s.startPool and s.credited) then
		-- these were earned before this session, so they never count towards its XP per hour
		s.startPool, s.credited, s.before = total, {}, {}
		for id, xp in pairs(ready) do s.credited[id], s.before[id] = xp, true end
	end
	local run = self.char and self.char.run
	if run and not run.startPool then run.startPool, run.startReady = total, ready end
end

---------------------------------------------------------------------------
-- XP rate
---------------------------------------------------------------------------
function ns:StartSession()
	local t = Now()
	self.session = { start = t, lastSeen = t, total = 0, gains = {} }
	self.char.session = self.session
end

function ns:ResetSession()
	self:StartSession()
	self:MarkReadyPool()
	self:Print(L["XP session reset."])
	self:FireUpdate()
end

function ns:PruneGains(t)
	local g = self.session.gains
	local cutoff = t - max(self.db.rateWindow * 60, HISTORY_KEEP)
	local first = 1
	while g[first] and g[first][1] < cutoff do first = first + 1 end
	if first > 1 then
		local n = #g
		for j = first, n do g[j - first + 1] = g[j] end
		for j = n - first + 2, n do g[j] = nil end
	end
end

---------------------------------------------------------------------------
-- A finished quest counts towards XP per hour when you finish it, not when you hand it in.
-- Handing in ten quests at once would otherwise look like a burst of speed, and time to level
-- would be far too short until it wore off.
--   session.credited[questID]  already counted (or finished before the session began)
--   session.before, beforeXP   finished before the session, and the XP they've given since
--   session.earnedQuests       { time, xp } as each quest was finished
--   session.handIns            { time, xp } as each was handed in, taken back off the raw gains
---------------------------------------------------------------------------
local QUEST_WINDOW = 60 * 60 -- quests come in lumps, so they're averaged over longer than kills
local QUEST_SPAN_MIN = 15 * 60
local SETTLE = 4             -- seconds a quest must stay finished, in case the client flickers

local seenReady = {}

local function Trim(list, cutoff)
	while list[1] and list[1][1] < cutoff do table.remove(list, 1) end
end

local function Credit(s, questID, xp)
	s.credited[questID] = xp
	s.earnedQuests = s.earnedQuests or {}
	s.earnedQuests[#s.earnedQuests + 1] = { Now(), xp }
	if ns.StatsZoneQuest then ns:StatsZoneQuest(xp) end
end

-- Called every few seconds.
function ns:CreditFinishedQuests()
	local s = self.session
	if not (s and s.credited) or self.loading then return end
	local now = Now()
	local _, ready = self:ReadyPool()
	for id, xp in pairs(ready) do
		local handedIn = s.lastHandIn and s.lastHandIn[1] == id and now - s.lastHandIn[2] < 30
		if not s.credited[id] and not handedIn then
			seenReady[id] = seenReady[id] or now
			if now - seenReady[id] >= SETTLE then Credit(s, id, xp) end
		end
	end
	for id in pairs(seenReady) do
		if not ready[id] or s.credited[id] then seenReady[id] = nil end
	end
end

-- Called with the XP a quest actually gave (Stats.lua).
function ns:QuestHandedIn(questID, xp)
	local s = self.session
	if not (s and xp and xp > 0) then return end
	s.credited = s.credited or {}
	if s.before and s.before[questID] then
		s.beforeXP = (s.beforeXP or 0) + xp
		s.before[questID] = nil
	end
	if not s.credited[questID] then Credit(s, questID, xp) end -- finished and handed in at once
	s.credited[questID] = nil -- repeatable quests can be earned again
	s.lastHandIn = { questID, Now() }
	s.handIns = s.handIns or {}
	s.handIns[#s.handIns + 1] = { Now(), xp }
	if ns.StatsZoneQuest then ns:StatsZoneQuest(-xp) end -- counted where it was finished instead
end

local function SumSince(list, from)
	local sum = 0
	for i = #(list or {}), 1, -1 do
		if list[i][1] < from then break end
		sum = sum + list[i][2]
	end
	return sum
end

function ns:RecordGain(amount)
	local s, t = self.session, Now()
	s.total = s.total + amount
	s.gains[#s.gains + 1] = { t, amount }
	s.lastSeen = t
	self:PruneGains(t)
	Trim(s.earnedQuests or {}, t - QUEST_WINDOW)
	Trim(s.handIns or {}, t - max(self.db.rateWindow * 60, HISTORY_KEEP))
	local run = self.char and self.char.run
	if run then run.xp = run.xp + amount; run.lastSeen = t end
end

-- Returns your XP/hr now, XP/hr over the whole session, session seconds, session XP.
-- Now = kills and exploration over the rolling window, plus finished quests over the last hour.
function ns:GetRates()
	local s, t = self.session, Now()
	if not s then return end
	local elapsed = t - s.start
	local earned = s.total - (s.beforeXP or 0)
	local sessionRate = (elapsed >= 60 and earned > 0) and (earned / elapsed * 3600) or nil
	local rate
	if elapsed >= 60 then
		local window = self.db.rateWindow * 60
		local other = max(SumSince(s.gains, t - window) - SumSince(s.handIns, t - window), 0)
		local quests = SumSince(s.earnedQuests, t - QUEST_WINDOW)
		rate = other / min(window, elapsed) + quests / max(min(QUEST_WINDOW, elapsed), QUEST_SPAN_MIN)
		rate = rate > 0 and rate * 3600 or nil
	end
	return rate, sessionRate, elapsed, s.total
end

function ns:GetRate()
	local recent, session = self:GetRates()
	return recent or session
end

-- Seconds to level at the current rate; second value is with quests turned in (<= 0 means they'd level you).
function ns:GetETA()
	local rate = self:GetRate()
	if not rate or rate <= 0 then return end
	local need = UnitXPMax("player") - UnitXP("player")
	return need / rate * 3600, (need - self.quests.total) / rate * 3600
end

---------------------------------------------------------------------------
-- Kills to level
-- Kill XP is read from the combat XP messages ("Kobold dies, you gain 90 experience.
-- (+45 exp Rested bonus)"). The rested part is taken off so the average is what a kill
-- is worth without rested, and rested is added back when working out kills to level.
---------------------------------------------------------------------------
local KILL_SAMPLES = 15 -- average over this many recent kills

-- Turn one of Blizzard's message formats into a Lua pattern, so chat messages can be read in
-- every game language. Returns the pattern and, for each capture, which argument it is:
-- some languages number their arguments (%2$d) and put them in a different order.
-- %s becomes (.-), %d becomes (%d+), and plural forms like |4point:points; match any wording.
local function EscapePattern(s)
	return (s:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

function ns.ToPattern(fmt)
	fmt = fmt:gsub("|4[^;]*;", "\001")
	local out, order, pos, n = {}, {}, 1, 0
	while true do
		local s, e, index, kind = fmt:find("%%(%d*)%$?([sd])", pos)
		if not s then break end
		out[#out + 1] = EscapePattern(fmt:sub(pos, s - 1))
		n = n + 1
		order[n] = tonumber(index) or n
		out[#out + 1] = kind == "s" and "(.-)" or "(%d+)"
		pos = e + 1
	end
	out[#out + 1] = EscapePattern(fmt:sub(pos))
	return (table.concat(out):gsub("\001", ".-")), order
end

-- Matches msg against a pattern from ns.ToPattern; returns the arguments by their number
function ns.MatchFormat(msg, pattern, order)
	local caps = { msg:match(pattern) }
	if #caps == 0 then return end
	local args = {}
	for i, v in ipairs(caps) do args[order[i] or i] = v end
	return args
end

-- The game words a kill differently when you're rested, in a group or in a raid, and some
-- languages change the whole sentence, so every version is read from the game's own text.
local restedKills, plainKills
local function BuildKillPatterns()
	local function Add(list, text, tail)
		if type(text) ~= "string" then return end
		if tail then text = text:gsub("[%.。]%s*$", "") end -- penalties and the like add to the end
		local pattern, order = ns.ToPattern(text)
		list[#list + 1] = { "^" .. pattern, order }
	end
	restedKills, plainKills = {}, {}
	-- argument 2 is the total, argument 3 the rested bonus ("+45")
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION1_GROUP)
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION1_RAID)
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION2_GROUP)
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION2_RAID)
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION1 or "%s dies, you gain %d experience. (%s exp %s bonus)")
	Add(restedKills, COMBATLOG_XPGAIN_EXHAUSTION2)
	Add(plainKills, COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience.", true)
	Add(plainKills, COMBATLOG_XPGAIN_FIRSTPERSON_GROUP)
	Add(plainKills, COMBATLOG_XPGAIN_FIRSTPERSON_RAID)
end

-- Returns the XP a kill gave without rested, then the total, or nil if it isn't a kill.
function ns.ParseKillXP(msg)
	if not restedKills then BuildKillPatterns() end
	for _, p in ipairs(restedKills) do
		local args = ns.MatchFormat(msg, p[1], p[2])
		local total = args and tonumber(args[2])
		if total then
			local bonus = tonumber(args[3] and args[3]:match("%d+")) or 0
			return max(total - bonus, 1), total
		end
	end
	for _, p in ipairs(plainKills) do
		local args = ns.MatchFormat(msg, p[1], p[2])
		local total = args and tonumber(args[2])
		if total then return total, total end
	end
end

-- Recent kill XP is kept per character (not per session), so the estimate is ready as soon
-- as you log in. Kills this session are counted separately.
function ns:RecordKill(baseXP)
	local c = self.char
	if not c then return end
	c.kills = c.kills or {}
	c.kills[#c.kills + 1] = baseXP
	while #c.kills > KILL_SAMPLES do table.remove(c.kills, 1) end
	if self.session then self.session.killCount = (self.session.killCount or 0) + 1 end
	if c.run then c.run.kills = c.run.kills + 1 end
	local st = c.levelStats
	if st then st.kills = (st.kills or 0) + 1 end
end

-- What a kill of a mob your own level is worth in classic: 45 + 5 x level.
-- Used until there are real kills to go on.
-- In Outland (TBC) mobs are worth more: 235 + 5 x level.
function ns.SameLevelKillXP(level)
	level = level or UnitLevel("player")
	local mapID = GetInstanceInfo and select(8, GetInstanceInfo())
	if mapID == 530 then return 235 + 5 * level end
	return 45 + 5 * level
end

-- Returns: average XP per kill without rested, how many kills it's based on (0 means it's
-- the same-level guess), and kills this session.
function ns:GetKillStats()
	local list = self.char and self.char.kills
	local sessionKills = self.session and self.session.killCount or 0
	if not list or #list == 0 then
		return ns.SameLevelKillXP(), 0, sessionKills
	end
	local sum = 0
	for i = 1, #list do sum = sum + list[i] end
	return sum / #list, #list, sessionKills
end

-- Kills needed to gain `need` XP, using up rested first (rested kills are worth double).
function ns:KillsFor(need)
	local avg = self:GetKillStats()
	if not avg or avg <= 0 then return end
	if need <= 0 then return 0 end
	local rested = (GetXPExhaustion and GetXPExhaustion()) or 0
	local kills
	if need <= 2 * rested then
		kills = need / (2 * avg)
	else
		kills = (need - rested) / avg
	end
	return math.ceil(kills)
end

-- Kills to level now, and after handing in completed quests (0 means the quests are enough).
function ns:GetKillsToLevel()
	local need = UnitXPMax("player") - UnitXP("player")
	local now = self:KillsFor(need)
	if not now then return end
	return now, self:KillsFor(need - self.quests.total)
end

---------------------------------------------------------------------------
-- This level: time played, kills, quests and XP since you reached your current level.
-- Kept per character. "partial" means tracking started part-way through the level
-- (first install, or levels gained with the addon turned off).
---------------------------------------------------------------------------
local lastTick

function ns:StartLevelStats(level, partial)
	self.char.levelStats = { level = level, played = 0, kills = 0, quests = 0, xp = 0, partial = partial }
	lastTick = GetTime()
end

function ns:GetLevelStats()
	return self.char and self.char.levelStats
end

-- Add the time since the last tick to time played at this level.
function ns:TickPlayed()
	local st = self:GetLevelStats()
	local now = GetTime()
	if st and lastTick then
		local dt = now - lastTick
		if dt > 0 and dt < 600 then -- skip odd jumps
			st.played = st.played + dt
			if ns.StatsPlayed then ns:StatsPlayed(dt) end
		end
	end
	lastTick = now
end

-- one/many are format strings like "%s kill" / "%s kills"
local function Plural(n, one, many)
	return format(n == 1 and L[one] or L[many], ns.Long(n))
end
ns.Plural = Plural

function ns:PrintLevelSummary(st, newLevel, gained)
	local rate = (st.played >= 60 and gained > 0) and (gained / st.played * 3600) or nil
	local details = format(L["%s played, %s, %s"],
		ns.Time(st.played), Plural(st.kills or 0, "%s kill", "%s kills"), Plural(st.quests or 0, "%s quest", "%s quests"))
	if rate then details = details .. format(L[", %s XP/hr"], ns.Long(rate)) end
	local text = "|cff40ff40" .. format(L["Level %d!"], newLevel) .. "|r "
	if st.partial then
		text = text .. format(L["Since Experience Plus started tracking level %d: %s."], st.level, details)
	else
		text = text .. format(L["Level %d took %s."], st.level, details)
	end
	ns:Print(text)
end

---------------------------------------------------------------------------
-- "Head back to town": alert once when your completed quests become enough to level up.
-- It re-arms when they stop being enough (you hand them in, level up, or untrack some).
---------------------------------------------------------------------------
local wasReady -- nil until the first check after login, so logging in never alerts

function ns:CheckReadyAlert()
	if self.loading or not self.db then return end
	local q = self.quests
	local ready = not self:IsCapped() and q.count > 0
		and UnitXP("player") + q.total >= UnitXPMax("player")
	if wasReady == false and ready and self.db.readyAlert then
		local msg = q.count == 1 and L["Your completed quest will level you up. Time to hand it in!"]
			or L["Your completed quests will level you up. Time to hand them in!"]
		self:Print(msg)
		if UIErrorsFrame and UIErrorsFrame.AddMessage then
			local r, g, b = self:GetQuestColor()
			UIErrorsFrame:AddMessage(msg, r, g, b)
		end
		if PlaySound then
			pcall(PlaySound, (SOUNDKIT and SOUNDKIT.MAP_PING) or 3175, "Master")
		end
	end
	wasReady = ready and true or false
end

ns:OnUpdateAll(function() ns:CheckReadyAlert() end)

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local lastXP, lastMax
local queued, needScan

function ns:Queue(rescan)
	if rescan then needScan = true end
	if queued then return end
	queued = true
	C_Timer.After(0.15, function()
		queued = false
		if needScan then needScan = false; ns:ScanQuests() end
		ns:FireUpdate()
	end)
end

-- Called once per level-up, from whichever arrives first: PLAYER_LEVEL_UP or the XP update
-- that rolls over. lastXP/lastMax still hold the old level's values at that point.
local expectRollover = false -- PLAYER_LEVEL_UP came first; the next XP update is its rollover

local function OnDing(newLevel)
	local st = ns:GetLevelStats()
	if not st or not newLevel or st.level >= newLevel then return false end
	ns:TickPlayed()
	local finish = (lastXP and lastMax) and max(lastMax - lastXP, 0) or 0
	local gained = st.partial and (st.xp + finish) or (lastMax or st.xp + finish)
	local done = st
	ns:StartLevelStats(newLevel, false)
	if ns.StatsLevelUp then ns:StatsLevelUp(newLevel) end
	if ns.db.levelSummary then
		-- a moment later, so it lands after the game's own level-up messages
		C_Timer.After(0.5, function() ns:PrintLevelSummary(done, newLevel, gained) end)
	end
	return true
end

-- Stats: XP is credited to the level it was earned at. On a level-up the old level's
-- remainder is credited before the new level starts, the rest after.
local function StatsXP(amount, level)
	if ns.StatsXP and amount and amount > 0 then ns:StatsXP(amount, level) end
end

local function TrackXP()
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	if lastXP and ns.session then
		local delta
		if cur >= lastXP and not expectRollover then
			delta = cur - lastXP
			local st = ns:GetLevelStats()
			if st and delta > 0 then st.xp = st.xp + delta end
			StatsXP(delta)
		else -- dinged: finish the old level, then count into the new one
			local finish = max((lastMax or 0) - lastXP, 0)
			delta = finish + cur
			if not expectRollover then
				local st = ns:GetLevelStats()
				StatsXP(finish, st and st.level)
				OnDing(max(UnitLevel("player"), st and st.level + 1 or 0)) -- a rollover always means a new level
			else
				StatsXP(finish, max(UnitLevel("player") - 1, 1))
			end
			local st = ns:GetLevelStats()
			if st then st.xp = st.xp + cur end
			StatsXP(cur)
		end
		if delta > 0 then ns:RecordGain(delta) end
	end
	expectRollover = false
	lastXP, lastMax = cur, maxXP
end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_LEAVING_WORLD")
f:RegisterEvent("PLAYER_XP_UPDATE")
f:RegisterEvent("PLAYER_LEVEL_UP")
f:RegisterEvent("QUEST_LOG_UPDATE")
-- tracking changes (names differ between clients, so register whichever exist)
pcall(f.RegisterEvent, f, "QUEST_WATCH_LIST_CHANGED")
pcall(f.RegisterEvent, f, "QUEST_WATCH_UPDATE")
f:RegisterEvent("QUEST_TURNED_IN")
f:RegisterEvent("UPDATE_EXHAUSTION")
f:RegisterEvent("PLAYER_UPDATE_RESTING")
f:RegisterEvent("PLAYER_LOGOUT")
f:RegisterEvent("CHAT_MSG_COMBAT_XP_GAIN")
f:RegisterEvent("ENABLE_XP_GAIN")
f:RegisterEvent("DISABLE_XP_GAIN")

f:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON then return end
		ExperiencePlusDB = ExperiencePlusDB or {}
		ExperiencePlusCharDB = ExperiencePlusCharDB or {}
		for k, v in pairs(ns.defaults) do
			if ExperiencePlusDB[k] == nil then ExperiencePlusDB[k] = v end
		end
		ns.db, ns.char = ExperiencePlusDB, ExperiencePlusCharDB
		ns.char.polestarChecked = nil -- left over from 1.20.0
		f:UnregisterEvent("ADDON_LOADED")
		if ns.OnLoaded then ns:OnLoaded() end

	elseif event == "PLAYER_LOGIN" then
		local s = ns.char.session
		if s and s.gains and s.lastSeen and (Now() - s.lastSeen) < SESSION_RESUME then
			ns.session = s
			ns:PruneGains(Now())
		else
			ns:StartSession()
		end
		if ns.session and ns.session.kills and not ns.char.kills then
			ns.char.kills = ns.session.kills -- carried over from 1.3.0
		end
		if ns.session then ns.session.kills = nil end
		local st = ns.char.levelStats
		if not st or st.level ~= UnitLevel("player") then
			ns:StartLevelStats(UnitLevel("player"), true)
		end
		lastTick = GetTime()
		if ns.OnLogin then ns:OnLogin() end
		C_Timer.After(10, function() ns:ScanQuests(); ns:MarkReadyPool() end)
		ns:Queue(true)

	elseif event == "PLAYER_LEAVING_WORLD" then
		ns.loading = true

	elseif event == "PLAYER_ENTERING_WORLD" then
		ns.loading = false
		if not lastXP then lastXP, lastMax = UnitXP("player"), UnitXPMax("player") end
		ns:Queue(true)

	elseif event == "PLAYER_XP_UPDATE" then
		TrackXP()
		ns:Queue(false)

	elseif event == "PLAYER_LEVEL_UP" then
		if OnDing(arg1) then expectRollover = true end
		-- quest rewards shift with level, give the client a moment to catch up
		C_Timer.After(1, function() ns:Queue(true) end)

	elseif event == "QUEST_LOG_UPDATE" or event == "QUEST_TURNED_IN"
		or event == "QUEST_WATCH_LIST_CHANGED" or event == "QUEST_WATCH_UPDATE" then
		if event == "QUEST_TURNED_IN" then
			local st = ns:GetLevelStats()
			if st then st.quests = (st.quests or 0) + 1 end
			if ns.char.run then ns.char.run.quests = ns.char.run.quests + 1 end
		end
		ns:Queue(true)

	elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
		local baseXP, totalXP = nil, nil
		if arg1 then baseXP, totalXP = ns.ParseKillXP(arg1) end
		if baseXP then
			ns:RecordKill(baseXP)
			if ns.StatsKill then ns:StatsKill(totalXP, totalXP - baseXP) end
			ns:Queue(false)
		end

	elseif event == "PLAYER_LOGOUT" then
		ns:TickPlayed()
		if ns.session then ns.session.lastSeen = Now() end

	else
		ns:Queue(false)
	end
end)

-- Keep the ETA ticking down between XP gains.
C_Timer.NewTicker(5, function()
	if ns.session then
		ns:TickPlayed()
		ns:RememberLevelXP()
		ns:CreditFinishedQuests()
		ns:FireUpdate()
	end
end)
