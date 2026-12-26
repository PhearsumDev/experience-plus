TEST["three finished quests worth the same XP all count (1.20.1)"] = function()
	Start()
	for i = 1, 3 do Quest(i, 6600, true) end
	eq(ns.quests.total, 19800, "total"); eq(#ns.quests.unknown, 0, "unknown"); eq(#G.popups, 0, "Questie popup")
end
TEST["TBC never trusts the selected-quest answer"] = function()
	G.toc = 20505; RELOAD(); Start()
	Quest(1, 500, true); Quest(2, 700, true)
	eq(ns.quests.total, 0, "total"); eq(#ns.quests.unknown, 2, "unknown")
end
TEST["the bar and the quest log agree on what's ready"] = function()
	Start()
	G.log[1] = { questID = 9, xp = 300, done = true, report = true, title = "Report to Sentinel Hill", level = 30 }
	Fire("QUEST_LOG_UPDATE"); Wait(1)
	eq(ns.quests.count, 1, "bar"); eq(ns.IsReady(9), true, "quest log filter")
end
TEST["other addons' settings are left alone"] = function()
	local wrote = false
	Polestar = { L = {}, Get = function() return true end, Set = function() wrote = true end }
	Start(); Wait(30); eq(wrote, false, "Polestar.Set called")
end
TEST["only tracked quests"] = function()
	Start(); ns.db.onlyTracked = true
	Quest(1, 1000, true); G.log[1].untracked = true; Quest(2, 500, true)
	eq(ns.quests.total, 500, "total"); eq(#ns.quests.skipped, 1, "skipped"); eq((ns:ReadyPool()), 1500, "pool")
end
