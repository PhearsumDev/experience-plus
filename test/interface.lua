local function Fill(n) G.level, G.xp, G.xpMax = 53, 77210, 167100; Start(); for i = 1, n do Quest(i, 9000 + i, true) end; Gain(500); Wait(120) end
TEST["the tooltip is short, and Shift shows the rest while it's open"] = function()
	Fill(12); local tt = GameTooltip; tt:SetOwner("bar"); ns:FillTooltip(tt, true)
	local short = tt:Dump(); if tt:NumLines() > 16 then error("too long:\n" .. short) end
	has(short, "Quest number 12"); hasnt(short, "Quest number 3"); has(short, ns.L["...and %d more"]:format(7))
	hasnt(short, ns.L["Kills to Level"]); has(short, ns:LandingText())
	G.shift = true; Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1); has(tt:Dump(), ns.L["Kills to Level"]); has(tt:Dump(), "Quest number 3")
	G.shift = false; Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 0); eq(tt:Dump(), short, "back to the short one")
	ns.db.fullTooltip = true; ns:FillTooltip(tt, true); has(tt:Dump(), ns.L["Kills to Level"])
end
TEST["Shift keeps the game's own lines and other addons' lines"] = function()
	Fill(3); local tt = GameTooltip; tt:SetOwner("bar"); tt:AddLine("From the game"); tt:AddDoubleLine("Left", "Right")
	ns:FillTooltip(tt, false); tt:AddLine("Another addon")
	G.shift = true; Fire("MODIFIER_STATE_CHANGED", "RSHIFT", 1); local d = tt:Dump()
	eq(d:sub(1, 27), "From the game\nLeft || Right"); has(d, "Another addon"); has(d, ns.L["Kills to Level"])
	local _, n = d:gsub("From the game", ""); eq(n, 1, "copies")
end
TEST["Shift leaves someone else's tooltip alone"] = function()
	Fill(1); local tt = GameTooltip; tt:SetOwner("bar"); ns:FillTooltip(tt, true); tt:SetOwner("item"); tt:AddLine("Sword")
	Fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1); eq(tt:Dump(), "Sword")
end
TEST["options: a short main page and every setting still there"] = function()
	Start(); local main = 0
	for _, c in ipairs(CONTROLS) do if c.page == "Experience Plus" and c.setting then main = main + 1 end end
	eq(main, 6, "main page"); eq(#PAGES, 5, "pages")
	for key, value in pairs(ns.defaults) do
		local internal = { statsRange = 1, statsTab = 1, questLogXP = 1, trackerXP = 1, completedOnly = 1, outlevelWarning = 1 }
		if value ~= nil and not internal[key] and not SETTINGS["ExperiencePlus_" .. key] then error("no option for " .. key) end
	end
end
TEST["option labels fit"] = function()
	Start(); local function Len(s) return select(2, s:gsub("[^\128-\191]", "")) end
	for _, s in pairs(SETTINGS) do if Len(s.name) > 27 then error(s.name .. " is " .. Len(s.name)) end end
end
TEST["bar text layouts and parts stay in step"] = function()
	Start(); local function S(k) return SETTINGS["ExperiencePlus_" .. k] end
	eq(S("barTextPreset"):GetValue(), "default"); S("barTextPreset"):SetValue("leveling")
	eq(ns.db.barTextPercent, "left"); eq(ns.db.barTextTime, "right"); eq(ns.db.barTextPreset, "leveling")
	S("barTextRested"):SetValue("left"); eq(ns.db.barTextPreset, "custom"); eq(ns.db.barTextPercent, "left")
	S("barTextPreset"):SetValue("default"); eq(ns:BarTextIsDefault(), true)
end
TEST["your bar text from before the update is kept"] = function()
	ExperiencePlusDB = { barTextCurrent = "center", barTextPercent = "left", barTextToGo = "right", barTextTime = "center", barTextRate = "center", barTextQuests = "left", barTextRested = "off" }
	Start(); eq(ns.db.barTextPreset, "custom"); eq(ns.db.barTextPercent, "left"); eq(ns.db.barTextToGo, "right")
end
TEST["colour list and swatch stay in step"] = function()
	Start(); SETTINGS.ExperiencePlus_colorPreset:SetValue("gold"); eq(ns.db.questColor, "ffffc21f")
	SETTINGS.ExperiencePlus_questColor:SetValue("ff123456"); eq(ns.db.colorPreset, "custom")
end
TEST["the tooltip counts one kill as one kill"] = function()
	Start(); ns.char.levelStats = { level = G.level, played = 60, kills = 1, quests = 1, xp = 0 }
	Gain(100); G.shift = true; ns:FillTooltip(GameTooltip, true)
	if LOCALE == "enUS" then hasnt(GameTooltip:Dump(), "1 kills"); hasnt(GameTooltip:Dump(), "1 quests") end
end
