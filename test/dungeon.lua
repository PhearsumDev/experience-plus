local function Kill(xp, minutes) Wait(minutes * 60 - 1) Gain(xp) end
TEST["quests finished inside count for the run, and the rest of the session is measured the same way"] = function()
	G.xpMax = 1000000; Start()
	Quest(1, 6000, false); Quest(2, 6000, false)
	for i = 1, 4 do Kill(2500, 15) end       -- an hour outside at 10,000 an hour
	Enter(); Kill(4000, 30); Finish(1); Leave()
	local s = ns.char.lastRun
	eq(s.xp, 4000, "xp"); eq(s.waitingXP, 6000, "waiting"); eq(s.waiting, 1, "quests waiting")
	near(s.rate, 20000, 300, "rate"); near(s.pace, 2, 0.05, "pace")
	-- hand it in outside, quest for a while, then the same run again
	HandIn(1); for i = 1, 4 do Kill(2500, 15) end
	Enter(); Kill(4000, 30); Finish(2); Leave()
	near(ns.char.lastRun.pace, 2, 0.05, "second pace")
end
TEST["quests finished before going in aren't credited to the dungeon"] = function()
	G.xpMax = 1000000; Start(); Quest(1, 9000, true); Kill(2500, 20)
	Enter(); Kill(4000, 30); HandIn(1); Leave()
	local s = ns.char.lastRun
	eq(s.xp, 13000, "xp gained"); near(s.rate, 8000, 200, "rate"); eq(s.waiting, 0, "waiting")
end
TEST["dying and running back is one run"] = function()
	Start(); Enter(); Kill(500, 5); G.dead = true; Fire("PLAYER_DEAD"); Leave(); eq(ns.char.run ~= nil, true, "kept")
	Enter(); G.dead = false; Kill(500, 5); Leave()
	eq(ns.char.lastRun.xp, 1000, "xp"); eq(ns.char.lastRun.deaths, 1, "deaths"); eq(ns.char.lastRun.runs, 1, "runs")
end
TEST["a session reset during a run gives no comparison instead of a wrong one"] = function()
	G.xpMax = 1000000; Start(); Kill(2500, 30); Enter(); Kill(4000, 10); ns:ResetSession(); Kill(4000, 60); Leave()
	eq(ns.char.lastRun.pace, nil, "pace")
end
TEST["the card and chat line draw"] = function()
	Start(); ns:ShowLastRun(); ns.db.dungeonSummaryMode = "both"; Enter(); Kill(500, 5); Leave()
	has(table.concat(G.chat, "\n"), "500")
end
