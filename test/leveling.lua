local function Kill(xp, minutes) Wait(minutes * 60 - 1) Gain(xp) end
TEST["quests land you at Level 54 + 30%"] = function()
	G.level, G.xp, G.xpMax = 53, 77210, 167100; Start()
	Quest(1, 89890, true); eq(ns:LandingText(), ns.L["Level %d"]:format(54), "exactly 54")
	Quest(2, 52170, true); eq(ns:LandingText(), ns.L["Level %d + %s"]:format(54, "30%"), "54 and 30%")
	Quest(3, 200000, true); local level = ns:Landing(); eq(level, 55, "two levels")
end
TEST["not enough to level says nothing"] = function()
	G.level, G.xp, G.xpMax = 53, 0, 167100; Start(); Quest(1, 5000, true); eq(ns:LandingText(), nil)
end
TEST["the level cap has nothing after it"] = function()
	G.level, G.xp, G.xpMax = 59, 200000, 209800; Start(); Quest(1, 50000, true)
	eq(ns:LandingText(), ns.L["Level %d"]:format(60))
end
TEST["a different levelling table falls back to what's been seen, then to a number"] = function()
	G.level, G.xp, G.xpMax = 40, 60000, 70000; Start(); Quest(1, 30000, true)
	eq(ns:LandingText(), ns.L["Level %d + %s"]:format(41, ns.L["%s XP"]:format("20,000")), "number")
	ns.db.levelXP[41] = 80000; eq(ns:LandingText(), ns.L["Level %d + %s"]:format(41, "25%"), "seen")
end
TEST["handing in a pile of quests doesn't change time to level's pace"] = function()
	G.xpMax = 10000000; Start()
	for i = 1, 10 do Quest(i, 5000, false) end
	for i = 1, 10 do Kill(1000, 6); Finish(i) end  -- an hour: 10,000 from kills, 50,000 in finished quests
	Wait(10); local before = ns:GetRate(); near(before, 60000, 6000, "before")
	for i = 1, 10 do HandIn(i) end
	near(ns:GetRate(), before, before * 0.05, "after handing in")
end
TEST["quests finished yesterday don't count as today's pace"] = function()
	G.xpMax = 10000000; for i = 1, 10 do G.log[i] = { questID = i, xp = 6000, done = true, title = "Old " .. i, level = 30 } end
	Start(); for i = 1, 10 do HandIn(i) end; Wait(120)
	eq(ns:GetRate(), nil, "no pace yet"); Kill(500, 10); near(ns:GetRate(), 2300, 400, "kills only")
end
TEST["a finished quest is only counted once, and not on a flicker"] = function()
	G.xpMax = 10000000; Start(); Quest(1, 6000, true); G.log[1].done = false; Fire("QUEST_LOG_UPDATE"); Wait(20)
	eq(#(ns.session.earnedQuests or {}), 0, "flicker"); Finish(1); Wait(20); HandIn(1); Wait(20)
	eq(#ns.session.earnedQuests, 1, "once")
end
TEST["repeatable quests count each time"] = function()
	G.xpMax = 10000000; Start(); Quest(1, 600, true); Wait(20); HandIn(1); Wait(60); Quest(1, 600, true); Wait(20); HandIn(1)
	eq(#ns.session.earnedQuests, 2)
end
