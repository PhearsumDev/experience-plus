local function Rate(name) for _, z in ipairs(ns:StatsZones()) do if z.name == name then return z.rate, z end end end
TEST["zone XP per hour: quests count where they were finished, not handed in"] = function()
	G.xpMax = 10000000; Start(); G.zone = "Westfall"
	Quest(1, 6000, false); for _ = 1, 30 do Wait(59); Gain(100) end; Finish(1); Wait(20)
	G.zone = "Stormwind"; Wait(6); HandIn(1); for _ = 1, 15 do Wait(60) end
	near(Rate("Westfall"), 18000, 700, "Westfall"); local rate, z = Rate("Stormwind")
	eq(rate, nil, "Stormwind"); eq(z.earned, 0, "handing in earns nothing here"); eq(z.xp, 6000, "total XP is as before")
end
TEST["zone XP per hour: accept, finish and hand in at once counts here"] = function()
	G.xpMax = 10000000; Start(); G.zone = "Duskwood"; for _ = 1, 20 do Wait(60) end
	Quest(1, 3000, true); HandIn(1); Wait(10); local _, z = Rate("Duskwood"); eq(z.earned, 3000)
end
TEST["zone XP per hour: needs ten minutes, and skips time away and the level cap"] = function()
	G.xpMax = 10000000; Start(); G.zone = "Redridge"; Gain(500); for _ = 1, 5 do Wait(60) end; eq(Rate("Redridge"), nil, "too soon")
	for _ = 1, 10 do Wait(60) end; local r, z = Rate("Redridge"); near(r, 2000, 150, "after 15 minutes")
	local t = z.time; UnitIsAFK = function() return true end; Wait(600); eq(select(2, Rate("Redridge")).time, t, "away")
	UnitIsAFK = function() return "hidden" end; issecretvalue = function(v) return v == "hidden" end; Wait(600)
	near(select(2, Rate("Redridge")).time, t + 600, 10, "can't tell"); t = select(2, Rate("Redridge")).time
	G.level = 60; Wait(600); eq(select(2, Rate("Redridge")).time, t, "at the cap")
end
TEST["zones recorded before this version still show, without a rate"] = function()
	Start(); ns:StatsDB().zones["Elwynn Forest"] = { xp = 5000, quests = 9, money = 10 }
	Gain(100); Wait(60); local r, z = Rate("Elwynn Forest"); eq(r, nil); eq(z.xp, 5000)
end
