TEST["everything opens without errors"] = function()
	Start(); Quest(1, 1000, true); G.rested = 500; Gain(400)
	ns:ToggleStats()
	for _, tab in ipairs({ "overview", "levels", "zones", "quests" }) do ns.db.statsTab = tab; ns:RefreshStats() end
	for _, cmd in ipairs({ "", "report", "help", "stats", "dungeon", "color blizzard", "reset", "standalone", "unlock", "lock" }) do SlashCmdList.EXPERIENCEPLUS(cmd) end
	ns:FillTooltip(NewTooltip(), true)
	ns:UpdateBroker()
end
TEST["no text falls back to English"] = function()
	if LOCALE == "enUS" then return end
	local misses, mt = {}, getmetatable(ns.L); local old = mt.__index
	mt.__index = function(t, k) misses[#misses + 1] = tostring(k); return old(t, k) end
	Start(); Quest(1, 1000, true); G.rested = 500; Gain(400); HandIn(1); Quest(2, 700, true)
	ns:ToggleStats(); ns.db.statsTab = "overview"; ns:RefreshStats()
	G.shift = true; ns:FillTooltip(NewTooltip(), true); G.shift = false; ns:FillTooltip(NewTooltip(), true)
	SlashCmdList.EXPERIENCEPLUS("report"); SlashCmdList.EXPERIENCEPLUS("help"); ns:ShowLastRun()
	eq(#misses, 0, table.concat(misses, " / "))
end
