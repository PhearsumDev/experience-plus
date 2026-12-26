-- ExperiencePlus: dungeon runs
-- Tracks each dungeon (or raid) run: time inside, XP, kills, quests, deaths and levels. When you
-- leave, the run is summed up on a pop-up card (RunCard.lua), in chat, or both, as set in the
-- options. Only you see it.
-- A run survives a /reload or relog inside, and dying: released ghosts walk back in, so the run
-- only ends once you're outside and alive. A run left untouched for half an hour (logged out
-- inside overnight) is dropped rather than reported with a silly time.
-- Each dungeon keeps your run count and best XP/hr, so the card can tell you about a new best.

local ADDON, ns = ...
local L = ns.L
local format = string.format

local STALE = 30 * 60
local PACE_MIN = 15 * 60 -- outside time needed before comparing against your usual pace

local function CurrentInstance()
	local inside, kind = IsInInstance()
	if not inside or (kind ~= "party" and kind ~= "raid") then return end
	local name, _, _, _, _, _, _, id = GetInstanceInfo()
	if not name or name == "" then return end
	return name, id
end

-- What the card and the chat line show, worked out once when the run ends.
-- XP per hour counts what the run earned: the XP you gained plus quests you finished inside and
-- still have to hand in, less any you'd finished beforehand and handed in during the run. The rest of
-- the session is measured the same way with every dungeon run taken out, so dungeons aren't marked
-- down for quests that pay out later, and questing isn't credited with them.
local function Summarise(run, took)
	local pool, ready = ns:ReadyPool()
	local earned = run.xp
	local waitingXP, waiting = 0, 0
	if run.startPool then
		earned = math.max(run.xp + pool - run.startPool, 0)
		for id, xp in pairs(ready) do
			if not (run.startReady and run.startReady[id]) then
				waitingXP, waiting = waitingXP + xp, waiting + 1
			end
		end
	end
	local rate = earned / took * 3600
	local s = {
		name = run.name, took = took, xp = run.xp, rate = rate, waitingXP = waitingXP, waiting = waiting,
		kills = run.kills, quests = run.quests, deaths = run.deaths or 0,
		startLevel = run.startLevel, startXP = run.startXP, startMax = run.startMax,
		endLevel = UnitLevel("player"), endXP = UnitXP("player"), endMax = UnitXPMax("player"),
		at = ns.Now(),
	}
	-- against the rest of this session, outside dungeons
	local session = ns.session
	if session and session.startPool and run.start >= session.start and not session.noPace then
		local outsideTime = (ns.Now() - session.start) - took - (session.runTime or 0)
		local outside = session.total + pool - session.startPool - earned - (session.runEarned or 0)
		if outsideTime >= PACE_MIN and outside > 0 then
			s.pace = rate / (outside / outsideTime * 3600)
		end
		session.runTime = (session.runTime or 0) + took
		session.runEarned = (session.runEarned or 0) + earned
	elseif session then
		session.noPace = true -- the session began part-way through a run, so the two can't be told apart
	end
	-- this dungeon's record
	local all = ns.char.dungeons or {}
	ns.char.dungeons = all
	local rec = all[run.name] or { runs = 0 }
	all[run.name] = rec
	s.best = rec.runs > 0 and rate > (rec.bestRate or 0)
	rec.runs = rec.runs + 1
	if rate > (rec.bestRate or 0) then rec.bestRate = rate end
	if not rec.fastest or took < rec.fastest then rec.fastest = took end
	s.runs = rec.runs
	return s
end

function ns:PrintRunSummary(s)
	self:Print(format(L["%s: %s, %s XP (%s XP/hr), %s, %s."],
		"|cffffd100" .. s.name .. "|r", ns.Time(s.took), ns.Long(s.xp), ns.Long(s.rate),
		ns.Plural(s.kills, "%s kill", "%s kills"), ns.Plural(s.quests, "%s quest", "%s quests"))
		.. ((s.waitingXP or 0) > 0 and " " .. ns.WaitingText(s) .. "." or ""))
end

function ns.WaitingText(s)
	return format(L["+%s XP more to hand in (%s)"], ns.Long(s.waitingXP), ns.Plural(s.waiting, "%s quest", "%s quests"))
end

function ns:FinishRun(silent)
	local run = self.char and self.char.run
	if not run then return end
	self.char.run = nil
	if silent then return end
	local took = (run.ended or ns.Now()) - run.start
	if took < 60 or run.xp <= 0 then return end
	self:ScanQuests() -- the last quest may have been finished moments ago
	local s = Summarise(run, took)
	self.char.lastRun = s
	local mode = self.db.dungeonSummaryMode or "popup"
	if (mode == "popup" or mode == "both") and self.ShowRunCard then self:ShowRunCard(s) end
	if mode == "chat" or mode == "both" or (mode == "popup" and not self.ShowRunCard) then self:PrintRunSummary(s) end
end

function ns:CheckRun()
	if not self.char then return end
	local now = ns.Now()
	local run = self.char.run
	if run and now - (run.lastSeen or run.start) > STALE then
		self:FinishRun(true)
		run = nil
	end
	local name, id = CurrentInstance()
	if name then
		if run and run.name == name and run.id == id then
			run.lastSeen, run.ended = now, nil -- back in: a reload, relog or corpse run
			return
		end
		if run then self:FinishRun() end
		self.char.run = {
			name = name, id = id, start = now, lastSeen = now, xp = 0, kills = 0, quests = 0, deaths = 0,
			startLevel = UnitLevel("player"), startXP = UnitXP("player"), startMax = UnitXPMax("player"),
		}
		-- just logged in? the quest rewards aren't in yet, so MarkReadyPool fills this in shortly
		if self.session and self.session.startPool then self:MarkReadyPool() end
	elseif run then
		if UnitIsDeadOrGhost("player") then
			-- released outside: the clock keeps running while you walk back
			run.ended = run.ended or now
		else
			self:FinishRun()
		end
	end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_ALIVE")
ev:RegisterEvent("PLAYER_UNGHOST")
ev:RegisterEvent("PLAYER_DEAD")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:SetScript("OnEvent", function(_, event)
	if not ns.char then return end
	local run = ns.char.run
	if event == "PLAYER_LOGOUT" then
		if run then run.lastSeen = ns.Now() end
		return
	elseif event == "PLAYER_DEAD" then
		if run and not run.ended then run.deaths = (run.deaths or 0) + 1 end
		return
	end
	-- 1.20.0's on/off setting became a choice of pop-up, chat, both or off
	if ns.db and ns.db.dungeonSummary ~= nil then
		if ns.db.dungeonSummary == false then ns.db.dungeonSummaryMode = "off" end
		ns.db.dungeonSummary = nil
	end
	-- a moment later: instance info can lag the loading screen
	C_Timer.After(1, function() pcall(ns.CheckRun, ns) end)
end)

-- keep the run fresh while you're inside, so a long pull with no XP isn't mistaken for stale
C_Timer.NewTicker(60, function()
	local run = ns.char and ns.char.run
	if run and not run.ended and CurrentInstance() then run.lastSeen = ns.Now() end
end)
