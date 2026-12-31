-- ExperiencePlus: questing stats
-- Records where your XP, gold and time go, for the stats window (StatsUI.lua).
--
-- Every number is kept in "buckets" with the same fields:
--   xp       all XP gained          quest / kill / explore   XP by source
--   rested   bonus XP from rested   kills / quests           counts
--   money    copper from quests     played                   seconds played
-- There's one bucket for the session, one per level, and one for all time.

local ADDON, ns = ...
local L = ns.L

local floor, max, min, format = math.floor, math.max, math.min, string.format

local ZONE_RATE_MIN = 10 * 60 -- time in a zone before its XP per hour means much
local RECENT_KEEP = 100 -- recent turn-ins kept for the Quests tab

local function NewBucket()
	return { xp = 0, quest = 0, kill = 0, explore = 0, rested = 0, kills = 0, quests = 0, money = 0, played = 0 }
end
ns.NewBucket = NewBucket

---------------------------------------------------------------------------
-- Storage: account-wide, one entry per character, so alts can see each other.
--   ExperiencePlusDB.chars["Name-Realm"] = { name, realm, class, classFile, level,
--                                           lastSeen, lifetime, stats = { ... } }
---------------------------------------------------------------------------
local function NewStats()
	return { since = time(), total = NewBucket(), levels = {}, zones = {}, recent = {}, days = {}, best = {} }
end

function ns:CurrentKey()
	if not self.charKey then
		local name = UnitName and UnitName("player")
		if not name or name == "" or name == UNKNOWNOBJECT then return end
		self.charKey = name .. "-" .. ((GetRealmName and GetRealmName()) or "")
	end
	return self.charKey
end

-- The logged-in character's entry, created on first use. Stats from 1.8.0, which were
-- saved per character, move across the first time.
function ns:CurrentChar()
	local db, key = self.db, self:CurrentKey()
	if not db or not key or not self.char then return end
	db.chars = db.chars or {}
	local e = db.chars[key]
	if not e then
		e = { stats = self.char.stats or NewStats() }
		db.chars[key] = e
		self:UpdateCharInfo()
	end
	self.char.stats = nil
	return e
end

-- Name, class and level as shown in the character list.
function ns:UpdateCharInfo()
	local key = self:CurrentKey()
	local e = key and self.db and self.db.chars and self.db.chars[key]
	if not e then return end
	e.name = UnitName("player")
	e.realm = GetRealmName and GetRealmName() or ""
	local className, classFile = UnitClass("player")
	e.class, e.classFile = className, classFile
	e.level = UnitLevel("player")
	e.lastSeen = time()
end

-- Stats for a character key; nil means the logged-in character.
function ns:StatsDB(key)
	if key == nil or key == self:CurrentKey() then
		local e = self:CurrentChar()
		return e and e.stats
	end
	local e = self.db and self.db.chars and self.db.chars[key]
	return e and e.stats
end

function ns:StatsSession()
	local sess = self.session
	if not sess then return end
	sess.stats = sess.stats or NewBucket()
	return sess.stats
end

-- The bucket for a level. A level first seen part-way through (install, or played without
-- the addon) is marked partial, so its time isn't treated as a full level.
function ns:StatsLevel(level)
	local s = self:StatsDB()
	if not s then return end
	level = level or UnitLevel("player")
	local b = s.levels[level]
	if not b then
		b = NewBucket()
		b.partial = true
		s.levels[level] = b
	end
	return b
end

-- Called by Core when you level up: the new level starts from zero.
function ns:StatsLevelUp(newLevel)
	local s = self:StatsDB()
	if not s or not newLevel then return end
	local b = NewBucket()
	b.partial = false
	s.levels[newLevel] = b
end

local function Zone()
	local z = GetRealZoneText and GetRealZoneText()
	if not z or z == "" then z = GetZoneText and GetZoneText() end
	if not z or z == "" then z = L["Unknown"] end
	return z
end

local function ZoneBucket(s, zone)
	local z = s.zones[zone]
	if not z then
		z = { xp = 0, quests = 0, money = 0 }
		s.zones[zone] = z
	end
	return z
end

-- Adds to the session, level (current unless given) and all-time buckets.
local function AddAll(field, amount, level)
	if not amount or amount == 0 then return end
	local s = ns:StatsDB()
	if not s then return end
	s.total[field] = (s.total[field] or 0) + amount
	local lb = ns:StatsLevel(level)
	if lb then lb[field] = (lb[field] or 0) + amount end
	local sb = ns:StatsSession()
	if sb then sb[field] = (sb[field] or 0) + amount end
end

---------------------------------------------------------------------------
-- Recording (hooks called from Core.lua, plus our own events below)
---------------------------------------------------------------------------
-- Every XP gain, whatever the source.
function ns:StatsXP(amount, level)
	if not amount or amount <= 0 then return end
	AddAll("xp", amount, level)
	local s = self:StatsDB()
	if s then
		local z = ZoneBucket(s, Zone())
		z.xp = z.xp + amount
		z.earned = (z.earned or 0) + amount
	end
end

-- XP per hour in each zone: "earned" over "time", both counted from 1.22.0 on.
-- A quest counts in the zone you finished it in, as with your overall XP per hour. Otherwise the
-- city you hand everything in at would come out on top. Core calls this with the quest's XP as you
-- finish it, and takes it back off as you hand it in.
function ns:StatsZoneQuest(xp)
	local s = self:StatsDB()
	if not s then return end
	local z = ZoneBucket(s, Zone())
	z.earned = (z.earned or 0) + xp
end

local function Away()
	if not UnitIsAFK then return false end
	local afk = UnitIsAFK("player")
	if issecretvalue and issecretvalue(afk) then return false end -- the game hides this at times
	return afk and true or false
end

function ns:StatsPlayed(seconds)
	AddAll("played", seconds)
	local s = self:StatsDB()
	if s and not self:IsCapped() and not Away() then
		local z = ZoneBucket(s, Zone())
		z.time = (z.time or 0) + seconds
	end
end

-- A kill: total XP it gave and the part that was rested bonus.
function ns:StatsKill(total, bonus)
	AddAll("kills", 1)
	AddAll("kill", total or 0)
	if bonus and bonus > 0 then AddAll("rested", bonus) end
end

local function Today()
	return date("%Y-%m-%d")
end

local function QuestTitle(questID)
	local title
	if C_QuestLog and C_QuestLog.GetTitleForQuestID then title = C_QuestLog.GetTitleForQuestID(questID) end
	if (not title or title == "") and ns.questTitles then title = ns.questTitles[questID] end
	if (not title or title == "") and GetTitleText then title = GetTitleText() end
	if not title or title == "" then title = format(L["Quest %d"], questID) end
	return title
end

local lastTurnIn            -- the latest turn-in, waiting for its "Experience gained" message if the event had no XP
local lastQuestXPMsg        -- { xp, time } from "Experience gained: N." that arrived before the turn-in event

local function AddQuestXP(entry, xp)
	if not xp or xp <= 0 then return end
	entry.xp = (entry.xp or 0) + xp
	AddAll("quest", xp)
	ns:LearnQuestXP(entry.id, entry.xp, entry.level)
	ns:QuestHandedIn(entry.id, xp)
	local s = ns:StatsDB()
	if s then
		local b = s.best
		if not b.quest or xp > (b.quest.xp or 0) then b.quest = { title = entry.title, xp = xp } end
	end
end

function ns:StatsTurnIn(questID, xp, money)
	local s = self:StatsDB()
	if not s then return end
	local zone = Zone()
	local entry = { id = questID, title = QuestTitle(questID), xp = 0, money = money or 0,
		zone = zone, t = time(), level = UnitLevel("player") }

	AddAll("quests", 1)
	AddAll("money", money or 0)
	local z = ZoneBucket(s, zone)
	z.quests = z.quests + 1
	z.money = z.money + (money or 0)
	local day = Today()
	s.days[day] = (s.days[day] or 0) + 1
	if money and money > 0 and (not s.best.rich or money > (s.best.rich.money or 0)) then
		s.best.rich = { title = entry.title, money = money }
	end

	if xp and xp > 0 then
		AddQuestXP(entry, xp)
	elseif lastQuestXPMsg and GetTime() - lastQuestXPMsg[2] < 2 then
		AddQuestXP(entry, lastQuestXPMsg[1])
		lastQuestXPMsg = nil
	end
	lastTurnIn = { entry = entry, t = GetTime(), hadXP = entry.xp > 0 }

	table.insert(s.recent, 1, entry)
	while #s.recent > RECENT_KEEP do table.remove(s.recent) end
	if self.lifetimeQuests then
		self.lifetimeQuests = self.lifetimeQuests + 1
		local e = self:CurrentChar()
		if e then e.lifetime = self.lifetimeQuests end
	end
end

-- "Experience gained: N." (quest XP) and "Discovered X: N experience gained" (exploration)
local questXPPattern, questXPOrder, explorePattern, exploreOrder
local function BuildSystemPatterns()
	questXPPattern, questXPOrder = ns.ToPattern(ERR_QUEST_REWARD_EXP_I or "Experience gained: %d.")
	explorePattern, exploreOrder = ns.ToPattern(ERR_ZONE_EXPLORED_XP or "Discovered %s: %d experience gained")
end

function ns:StatsSystemMessage(msg)
	if not msg then return end
	if not questXPPattern then BuildSystemPatterns() end
	local qa = ns.MatchFormat(msg, questXPPattern, questXPOrder)
	local q = qa and tonumber(qa[1])
	if q then
		if lastTurnIn and not lastTurnIn.hadXP and GetTime() - lastTurnIn.t < 2 then
			AddQuestXP(lastTurnIn.entry, q)
			lastTurnIn.hadXP = true
		else
			lastQuestXPMsg = { q, GetTime() }
		end
		return
	end
	local ea = ns.MatchFormat(msg, explorePattern, exploreOrder)
	local n = ea and tonumber(ea[2])
	if n then AddAll("explore", n) end
end

---------------------------------------------------------------------------
-- Reading
-- "who" picks the characters: nil = the logged-in one, a "Name-Realm" key = that
-- character, "ALL" = every character combined.
---------------------------------------------------------------------------
function ns:IsCurrent(who)
	return who == nil or who == self:CurrentKey()
end

-- The characters a view covers, as { key, entry }, most played first.
function ns:StatsChars(who)
	self:CurrentChar()
	local chars = self.db and self.db.chars or {}
	local out = {}
	if who == "ALL" then
		for key, e in pairs(chars) do
			if e.stats then out[#out + 1] = { key = key, e = e } end
		end
		table.sort(out, function(a, b) return (a.e.stats.total.played or 0) > (b.e.stats.total.played or 0) end)
	else
		local key = self:IsCurrent(who) and self:CurrentKey() or who
		local e = key and chars[key]
		if e and e.stats then out[1] = { key = key, e = e } end
	end
	return out
end

function ns:CharName(e)
	return e and e.name or "?"
end

-- Class-coloured name.
function ns:CharLabel(e)
	local name = self:CharName(e)
	local c = e and e.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.classFile]
	if c then return format("|cff%02x%02x%02x%s|r", floor(c.r * 255), floor(c.g * 255), floor(c.b * 255), name) end
	return name
end

local function CharLevel(self, key, e)
	if key == self:CurrentKey() then return UnitLevel("player") end
	return e.level
end

-- range: "session", "level" or "all"
function ns:StatsBucket(range, who)
	if self:IsCurrent(who) then
		if range == "session" then return self:StatsSession() or NewBucket() end
		if range == "level" then return self:StatsLevel() or NewBucket() end
	end
	local list = self:StatsChars(who)
	if range == "level" and who ~= "ALL" then
		local c = list[1]
		return c and c.e.stats.levels[c.e.level or 0] or NewBucket()
	end
	if #list == 1 then return list[1].e.stats.total end
	local sum = NewBucket()
	for _, c in ipairs(list) do
		for k, v in pairs(c.e.stats.total) do
			if type(v) == "number" then sum[k] = (sum[k] or 0) + v end
		end
	end
	return sum
end

-- Every quest the logged-in character has ever completed, according to the game.
function ns:LifetimeQuests(refresh)
	if self.lifetimeQuests and not refresh then return self.lifetimeQuests end
	local n
	if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
		local ok, ids = pcall(C_QuestLog.GetAllCompletedQuestIDs)
		if ok and type(ids) == "table" then n = #ids end
	end
	if not n and GetQuestsCompleted then
		local ok, done = pcall(GetQuestsCompleted)
		if ok and type(done) == "table" then
			n = 0
			for _ in pairs(done) do n = n + 1 end
		end
	end
	self.lifetimeQuests = n
	local e = self:CurrentChar()
	if e and n then e.lifetime = n end -- remembered, so alts can show it
	return n
end

-- Quests ever completed for a view; nil if no character has a count yet.
function ns:StatsLifetime(who)
	local total, any = 0, false
	for _, c in ipairs(self:StatsChars(who)) do
		local n = (c.key == self:CurrentKey()) and self:LifetimeQuests() or c.e.lifetime
		if n then total, any = total + n, true end
	end
	return any and total or nil
end

-- Levels with a record, oldest first: { level, bucket, current, e }. With "ALL", every
-- character's levels, grouped by character.
function ns:StatsLevels(limit, who)
	local out = {}
	for _, c in ipairs(self:StatsChars(who)) do
		local cur = CharLevel(self, c.key, c.e)
		local mine = {}
		for level, b in pairs(c.e.stats.levels) do
			if (b.played or 0) > 0 or level == cur then
				mine[#mine + 1] = { level = level, bucket = b, current = (level == cur), e = c.e }
			end
		end
		table.sort(mine, function(a, b) return a.level < b.level end)
		for _, m in ipairs(mine) do out[#out + 1] = m end
	end
	if limit and #out > limit then
		local trimmed = {}
		for i = #out - limit + 1, #out do trimmed[#trimmed + 1] = out[i] end
		out = trimmed
	end
	return out
end

-- Fastest and slowest finished level (full levels only).
function ns:StatsLevelExtremes(who)
	local fastest, slowest
	for _, e in ipairs(self:StatsLevels(nil, who)) do
		local b = e.bucket
		if not e.current and not b.partial and (b.played or 0) > 60 then
			if not fastest or b.played < fastest.bucket.played then fastest = e end
			if not slowest or b.played > slowest.bucket.played then slowest = e end
		end
	end
	return fastest, slowest
end

function ns:StatsZones(who)
	local merged = {}
	for _, c in ipairs(self:StatsChars(who)) do
		for name, z in pairs(c.e.stats.zones) do
			local m = merged[name]
			if not m then
				m = { name = name, xp = 0, quests = 0, money = 0, earned = 0, time = 0 }
				merged[name] = m
			end
			m.earned, m.time = m.earned + (z.earned or 0), m.time + (z.time or 0)
			m.xp, m.quests, m.money = m.xp + (z.xp or 0), m.quests + (z.quests or 0), m.money + (z.money or 0)
		end
	end
	local out = {}
	for _, m in pairs(merged) do
		if m.time >= ZONE_RATE_MIN and m.earned > 0 then m.rate = m.earned / m.time * 3600 end
		if m.xp > 0 or m.quests > 0 then out[#out + 1] = m end
	end
	table.sort(out, function(a, b) return a.xp > b.xp end)
	return out
end

function ns:StatsBestDay(who)
	local days = {}
	for _, c in ipairs(self:StatsChars(who)) do
		for day, n in pairs(c.e.stats.days) do days[day] = (days[day] or 0) + n end
	end
	local bestDay, bestN
	for day, n in pairs(days) do
		if not bestN or n > bestN then bestDay, bestN = day, n end
	end
	return bestDay, bestN
end

-- Most valuable and richest quest, with the character that did it.
function ns:StatsBest(who)
	local quest, rich
	for _, c in ipairs(self:StatsChars(who)) do
		local b = c.e.stats.best or {}
		if b.quest and (not quest or b.quest.xp > quest.xp) then quest = { title = b.quest.title, xp = b.quest.xp, e = c.e } end
		if b.rich and (not rich or b.rich.money > rich.money) then rich = { title = b.rich.title, money = b.rich.money, e = c.e } end
	end
	return quest, rich
end

-- Recent turn-ins, newest first, each with the character that did it.
function ns:StatsRecent(who, limit)
	local out = {}
	for _, c in ipairs(self:StatsChars(who)) do
		for _, r in ipairs(c.e.stats.recent) do
			out[#out + 1] = setmetatable({ e = c.e }, { __index = r })
		end
	end
	table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
	if limit then
		for i = #out, limit + 1, -1 do out[i] = nil end
	end
	return out
end

-- Earliest tracking start across a view.
function ns:StatsSince(who)
	local since
	for _, c in ipairs(self:StatsChars(who)) do
		local t = c.e.stats.since
		if t and (not since or t < since) then since = t end
	end
	return since
end

-- Gold, silver and copper with the game's coin icons.
function ns.Money(copper)
	copper = floor(copper or 0)
	if GetMoneyString then
		local ok, s = pcall(GetMoneyString, copper, true)
		if ok and s then return s end
	end
	if GetCoinTextureString then
		local ok, s = pcall(GetCoinTextureString, copper)
		if ok and s then return s end
	end
	local g, sv, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
	if g > 0 then return format("%dg %ds %dc", g, sv, c) end
	if sv > 0 then return format("%ds %dc", sv, c) end
	return format("%dc", c)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("QUEST_TURNED_IN")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_LEVEL_UP")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
	if not ns.char then return end
	if event == "PLAYER_ENTERING_WORLD" or event == "PLAYER_LOGOUT" then
		if ns:CurrentChar() then ns:UpdateCharInfo() end
		if event == "PLAYER_ENTERING_WORLD" then
			ns:LifetimeQuests(true)
			if not ns.seededQuestXP then
				ns.seededQuestXP = true
				ns:SeedLearnedQuestXP()
				ns:Queue(true)
			end
		end
	elseif event == "PLAYER_LEVEL_UP" then
		C_Timer.After(1, function() ns:UpdateCharInfo() end)
	elseif event == "QUEST_TURNED_IN" then
		ns:StatsTurnIn(a1, a2, a3)
	elseif event == "CHAT_MSG_SYSTEM" then
		ns:StatsSystemMessage(a1)
	end
end)
