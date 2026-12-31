-- Forever: 100% up to 5 levels below you, then 80%, 60%, and 50% from 8 on
local function Set(i, level, xp) G.log[i].level = level; G.log[i].xp = xp; Fire("QUEST_LOG_UPDATE"); Wait(1) end
TEST["quests about to lose XP are picked out, with the right amount"] = function()
	G.level = 35; Start()
	-- { quest level, XP now at 35, XP at 36 (nil: no change) }
	local cases = { { 35, 3000 }, { 31, 2500 }, { 30, 2450, 1950 }, { 29, 1950, 1450 }, { 28, 1300, 1100 }, { 27, 1100 }, { 21, 825 } }
	for i, c in ipairs(cases) do Quest(i, c[2], true); Set(i, c[1], c[2]) end
	for i, c in ipairs(cases) do eq(ns.NextLevelXP(i, c[2]), c[3], "quest level " .. c[1]) end
	eq(ns.quests.fading, 3, "how many"); eq(ns.quests.fadeLoss, 500 + 500 + 200, "how much")
	for _, shift in ipairs({ false, true }) do
		G.shift = shift; GameTooltip:ClearLines(); ns:FillTooltip(GameTooltip, true)
		has(GameTooltip:Dump(), ns.L["Worth less at level %d"]:format(36) .. " (3) || -1,200")
	end
end
TEST["real turn-ins from the live game come out right"] = function()
	Start() -- full XP, levels above the quest after levelling, XP really given
	for _, c in ipairs({ { 700, 8, 350 }, { 2200, 8, 1100 }, { 1050, 10, 525 }, { 1550, 10, 775 }, { 1350, 9, 675 }, { 165, 14, 80 }, { 1650, 14, 825 } }) do
		G.log = {}; Quest(1, 0, false); G.log[1].level = 20
		local xp = c[1]
		for level = 25, 20 + c[2] - 1 do G.level = level; xp = ns.NextLevelXP(1, xp) or xp end
		near(xp, c[3], 25, c[1] .. " at " .. c[2] .. " above")
	end
end
TEST["no warning when it doesn't apply"] = function()
	G.level = 35; Start(); Quest(1, 2450, true); Set(1, 30, 2450); eq(ns.NextLevelXP(1, 2450), 1950, "applies")
	G.log[1].isScaling = true; eq(ns.NextLevelXP(1, 2450), nil, "scales with you"); G.log[1].isScaling = nil
	G.log[1].level = 0; eq(ns.NextLevelXP(1, 2450), nil, "no level"); G.log[1].level = 30
	eq(ns.NextLevelXP(99, 500), nil, "not in the log")
	ns.db.outlevelWarning = false; eq(ns.NextLevelXP(1, 2450), nil, "turned off"); ns.db.outlevelWarning = true
	G.level = 59; G.log[1].level = 54; eq(ns.NextLevelXP(1, 5000), nil, "next level is the cap")
end
TEST["only on Forever"] = function()
	G.toc = 20505; RELOAD(); G.level = 35; Start(); Quest(1, 2450, true); eq(ns.NextLevelXP(1, 2450), nil)
	eq(SETTINGS.ExperiencePlus_outlevelWarning, nil, "option")
end
TEST["hovering a quest in the log explains it"] = function()
	G.level = 35; Start(); Quest(1, 2450, false); Set(1, 30, 2450)
	GameTooltip:ClearLines(); ns.AddLogTooltip({ questID = 1, info = G.log[1] })
	has(GameTooltip:Dump(), ns.L["Drops to about %s XP at level %d."]:format("1,950", 36))
end
