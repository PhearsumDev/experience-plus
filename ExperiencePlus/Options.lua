-- ExperiencePlus: options panel and slash commands

local ADDON, ns = ...
local L = ns.L
local format = string.format

function ns:ApplySettings()
	if self.standaloneBar then self:PositionStandalone() end
	self:FireUpdate()
end

-- The main page holds the few choices most people want. The rest sits on pages of its own under it.
local function RegisterSettings()
	local S = Settings
	if not (S and S.RegisterVerticalLayoutCategory and S.RegisterAddOnSetting and S.CreateCheckbox) then return end

	local main, mainLayout = S.RegisterVerticalLayoutCategory("Experience Plus")
	local BOOL = (S.VarType and S.VarType.Boolean) or "boolean"
	local NUM  = (S.VarType and S.VarType.Number) or "number"
	local STR  = (S.VarType and S.VarType.String) or "string"
	local canChoose = S.CreateDropdown and S.CreateControlTextContainer

	local page = main -- the page being filled in
	local pages = {}
	local function Page(name, tip)
		if not S.RegisterVerticalLayoutSubcategory then return end -- everything stays on one page
		page = S.RegisterVerticalLayoutSubcategory(main, name)
		pages[#pages + 1] = { name = name, tip = tip, category = page }
	end

	local function Register(key, varType, name, onChange)
		local setting = S.RegisterAddOnSetting(page, "ExperiencePlus_" .. key, key, ns.db, varType, name, ns.defaults[key])
		setting:SetValueChangedCallback(function(_, value)
			if onChange then onChange(value) end
			ns:ApplySettings()
		end)
		return setting
	end

	local function Check(key, name, tip, onChange)
		S.CreateCheckbox(page, Register(key, BOOL, name, onChange), tip)
	end

	local function Slider(key, name, tip, lo, hi, step, suffix)
		local setting = Register(key, NUM, name)
		local opts = S.CreateSliderOptions(lo, hi, step)
		if MinimalSliderWithSteppersMixin and opts.SetLabelFormatter then
			opts:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function(v) return v .. suffix end)
		end
		S.CreateSlider(page, setting, opts, tip)
	end

	-- choices: { { value = ..., name = ... }, ... }
	local function Choose(key, name, tip, choices, onChange)
		if not canChoose then return end
		local setting = Register(key, STR, name, onChange)
		S.CreateDropdown(page, setting, function()
			local container = S.CreateControlTextContainer()
			for _, c in ipairs(choices) do container:Add(c.value, c.name) end
			return container:GetData()
		end, tip)
		return setting
	end

	local function Swatch(key, name, tip, onChange)
		if not S.CreateColorSwatch then return end
		local setting = Register(key, STR, name, onChange)
		S.CreateColorSwatch(page, setting, tip)
		ns.colorSettings[key] = setting
		return setting
	end

	-- Two pairs of options follow each other: the colour list and its swatch, and the bar text
	-- layout and its seven parts. This stops one side's change from bouncing back off the other.
	local syncing = false
	local function Sync(fn)
		if syncing then return end
		syncing = true
		fn()
		syncing = false
	end

	-----------------------------------------------------------------------
	Check("showQuestXP", L["Show completed quest XP"],
		L["Adds a coloured segment to the experience bar for the XP waiting in quests you can turn in."])

	local colours = {}
	for _, p in ipairs(ns.COLOR_PRESETS) do colours[#colours + 1] = { value = p.key, name = "|c" .. p.hex .. L[p.name] .. "|r" } end
	colours[#colours + 1] = { value = "custom", name = L["Custom"] }
	local presetSetting, colorSetting
	presetSetting = Choose("colorPreset", L["Quest XP colour"], L["Pick a colour for the completed quest segment."], colours, function(key)
		local preset = ns.PresetByKey(key)
		if not preset then return end
		Sync(function()
			if colorSetting then colorSetting:SetValue(preset.hex) else ns.db.questColor = preset.hex end
		end)
	end)

	ns.db.barTextPreset = ns:BarTextPreset()
	local layoutSetting
	local partSettings = {}
	layoutSetting = Choose("barTextPreset", L["Bar Text"],
		L["What the experience bar's text shows. Pick a ready-made layout here, or place each part yourself on the Bar Text page."],
		ns.BAR_TEXT_PRESETS, function(value)
			for _, p in ipairs(ns.BAR_TEXT_PRESETS) do
				if p.value == value and p.parts then
					Sync(function()
						for _, item in ipairs(ns.BAR_TEXT_ITEMS) do
							local pos = p.parts[item.key] or "off"
							if partSettings[item.key] then partSettings[item.key]:SetValue(pos) else ns.db[item.key] = pos end
						end
					end)
				end
			end
		end)

	Check("onlyTracked", L["Only count tracked quests"],
		L["Only completed quests you're tracking count towards the quest segment, and towards time and kills to level after turn-ins. Untracked ones still show in the tooltip, greyed out."],
		function() ns:Queue(true) end)
	Check("readyAlert", L["Hand-in alert"],
		L["When finishing a quest means your completed quests are enough to level up, you get a message and a soft ping. Only you see and hear it."])
	Choose("dungeonSummaryMode", L["Dungeon summary"],
		L["When you leave a dungeon: a pop-up card with your time, XP, XP per hour, kills, quests and deaths, the same as a line in chat, both, or nothing. Only you see it. Type /xpp dungeon to see your last run again."],
		{ { value = "popup", name = L["Pop-up"] }, { value = "chat", name = L["Chat"] },
			{ value = "both", name = L["Pop-up and chat"] }, { value = "off", name = L["Off"] } })

	-----------------------------------------------------------------------
	Page(L["Bar and colours"], L["The quest segment's glow and colours, the XP bar's own colours, and its divider lines."])
	colorSetting = Swatch("questColor", L["Custom colour"], L["Click to pick any colour for the completed quest segment."], function(hex)
		if presetSetting then Sync(function() presetSetting:SetValue(ns.PresetForHex(hex) or "custom") end) end
	end)
	Check("pulse", L["Pulse the quest segment"],
		L["A soft glow that breathes on the quest segment, and quickens when your turn-ins would level you."])
	Check("restedOverlap", L["Colour the rested overlap"],
		L["Where your completed quest XP overlaps your rested XP, draw that part in its own colour so you can still see your rested XP."])
	Swatch("restedColor", L["Rested overlap colour"], L["Click to pick the colour for the part of the quest segment that overlaps your rested XP."])
	Swatch("xpColor", L["XP colour"],
		L["The colour of your experience when you're not rested. Blizzard's own purple bar is used until you change it."])
	Swatch("restedXPColor", L["Rested XP colour"],
		L["While you're rested, the whole bar turns this colour (Blizzard uses blue), and the rested XP past it is shown in the same colour, see-through. Blizzard's own art is used until you change it."])
	local function Button(category, layout, name, text, onClick, tip)
		layout = layout or (SettingsPanel and SettingsPanel.GetLayout and SettingsPanel:GetLayout(category))
		if layout and CreateSettingsButtonInitializer then
			layout:AddInitializer(CreateSettingsButtonInitializer(name, text, onClick, tip, false))
		end
	end
	pcall(Button, page, nil, " ", L["Use Blizzard's colours"], function() ns:ResetBarColors() end,
		L["Puts the XP and rested XP colours back to Blizzard's defaults."])
	Check("hideDividers", L["Hide bar dividers"],
		L["Hides the vertical lines that split the experience bar into 20 segments, for one smooth bar. A reputation bar shown in the same place loses its lines too. Using Dominos? Set its experience bar to 1 segment in Dominos' own settings instead."])

	-----------------------------------------------------------------------
	Page(L["Bar Text"], L["Choose exactly what the bar's text shows, and where each part sits."])
	for _, item in ipairs(ns.BAR_TEXT_ITEMS) do
		partSettings[item.key] = Choose(item.key, item.name,
			item.tip .. "\n\n" .. L["Pick where it sits on the bar, or Off. Parts in the same spot are joined with a |cffffffff||r. The text shows when you hover the bar, or all the time if the game's own option to always show XP text is on."],
			ns.BAR_TEXT_POSITIONS, function()
				if layoutSetting then Sync(function() layoutSetting:SetValue(ns:BarTextPreset()) end) end
			end)
	end

	-----------------------------------------------------------------------
	local modern = ns.ModernLog() and QuestScrollFrame
	Page(modern and L["Tooltip and quest log"] or L["Tooltip"], L["How much the bar's tooltip shows, and quest XP in the quest log and tracker."])
	Check("fullTooltip", L["Always full tooltip"],
		L["Shows everything in the bar's tooltip all the time. Off, you get the short version, and holding Shift shows the rest."])
	Check("groupByZone", L["Group quests by zone"],
		L["In the tooltip, completed quests are listed under the zone they belong to, with each zone's total XP, so you can plan where to hand them in."])
	if modern then
		local function Dirty() ns.questLogDirty = true end
		Check("questLogXP", L["Quest XP in the quest log"],
			L["Shows how much XP each quest gives beside its name in the quest log. Quests ready to hand in are shown in your quest segment colour."], Dirty)
		Check("trackerXP", L["Quest XP in the tracker"],
			L["Shows how much XP each tracked quest gives beside its name in the quest tracker, when the name leaves room for it."])
		if ns.isForever then
			Check("outlevelWarning", L["Outlevel warning"],
				L["Shows a quest's XP in orange when it will give less once you level up, and adds up what your completed quests would lose in the bar's tooltip. Quests give full XP until you're more than 5 levels above them."], Dirty)
		end
		Check("completedOnly", L["Completed quests only"],
			L["Filters the quest log to quests that are ready to hand in. Also in the quest log itself: click the yellow ? beside its settings button."], Dirty)
	end

	-----------------------------------------------------------------------
	Page(L["Other"], L["Level-up summary, XP per hour, data broker displays and the standalone bar."])
	Check("levelSummary", L["Level-up summary in chat"],
		L["When you level up, print how long the level took, your kills, quests and XP per hour. Only you see it."])
	Slider("rateWindow", L["XP rate window"],
		L["How many minutes of recent kills are averaged for XP per hour. Quests are averaged over the last hour, counted from when you finish them, so handing in a pile of them doesn't throw off time to level."], 5, 60, 5, L[" min"])
	if ns.BROKER_CHOICES then
		Choose("brokerText", L["Data broker text"],
			L["What Experience Plus shows on Titan Panel, ElvUI data texts, Bazooka and other data broker displays. Hover it there for the full tooltip, click it for your questing stats, right-click for options."],
			ns.BROKER_CHOICES, function() if ns.UpdateBroker then ns:UpdateBroker() end end)
	end
	Check("standalone", L["Use a standalone bar"],
		L["Shows Experience Plus's own experience bar. Useful if another UI addon hides Blizzard's bar."])
	Check("locked", L["Lock standalone bar"],
		L["When unlocked, drag the standalone bar to move it. Alt-drag always works."])
	Slider("width", L["Standalone bar width"],
		L["Width of the standalone bar."], 200, 1400, 20, L[" px"])

	-- the other pages are easy to miss in the list on the left, so the main one links to them
	for i, p in ipairs(pages) do
		pcall(Button, main, mainLayout, i == 1 and L["More options"] or " ", p.name,
			function() S.OpenToCategory(p.category:GetID()) end, p.tip)
	end

	S.RegisterAddOnCategory(main)
	ns.settingsCategory = main
end

function ns:OnLoaded()
	local ok, err = pcall(RegisterSettings)
	if not ok then self.settingsError = err end
end

local function OpenSettings()
	local cat = ns.settingsCategory
	if cat and Settings and Settings.OpenToCategory then
		Settings.OpenToCategory(cat:GetID())
		return true
	end
end
ns.OpenSettings = OpenSettings

-- Addons button by the minimap (registered in the TOC)
-- Left-click: questing stats. Right-click: options.
function ExperiencePlus_OnAddonCompartmentClick(_, button)
	if button == "RightButton" then
		if not OpenSettings() then SlashCmdList.EXPERIENCEPLUS("report") end
	else
		ns:ToggleStats()
	end
end

function ExperiencePlus_OnAddonCompartmentEnter(_, button)
	local tt = GameTooltip
	tt:SetOwner(button or UIParent, "ANCHOR_LEFT")
	if ns.db and not ns:IsCapped() then
		ns:FillTooltip(tt, true, "compartment")
	else
		tt:SetText("Experience Plus", 1, 1, 1)
		tt:AddLine(L["Click for questing stats, right-click for options"], 0.5, 0.5, 0.5)
		tt:Show()
	end
end

function ExperiencePlus_OnAddonCompartmentLeave()
	GameTooltip:Hide()
end

local function Report()
	local q = ns.quests
	local recent, session, elapsed, gained = ns:GetRates()
	local eta, etaQ = ns:GetETA()
	local unknown = q.unknown and #q.unknown or 0
	local need, needPct, after, afterPct = ns:XPToLevel()
	local line = format(L["%s XP to level (%s)."], ns.Long(need), ns.Pct(needPct))
	if q.count > 0 then
		line = line .. " " .. (ns:Landing() and format(L["After turn-ins: %s."], ns:LandingText())
			or format(L["%s (%s) after turn-ins."], ns.Long(after), ns.Pct(afterPct)))
	end
	ns:Print(line)
	if q.count > 0 or unknown == 0 then
		local fmt
		if ns.db.onlyTracked then
			fmt = q.count == 1 and L["%d completed tracked quest worth %s XP."] or L["%d completed tracked quests worth %s XP."]
		else
			fmt = q.count == 1 and L["%d completed quest worth %s XP."] or L["%d completed quests worth %s XP."]
		end
		ns:Print(format(fmt, q.count, ns.Long(q.total)))
	end
	if unknown > 0 then
		local text = format(unknown == 1 and L["%d completed quest with XP unknown."] or L["%d completed quests with XP unknown."], unknown)
		if not ns.HasQuestieXP() and not ns.gameQuestXP then
			text = text .. " " .. L["Install Questie to see quest XP on this version of the game."]
		end
		ns:Print(text)
	end
	if q.skipped and #q.skipped > 0 then
		ns:Print(format(L["%d more completed but not tracked."], #q.skipped))
	end
	if recent or session then
		local text = format(L["%s XP/hr, %s XP/hr this session. Level in %s."],
			ns.Long(ns:GetRate() or 0), ns.Long(session or 0), ns.Time(eta))
		if q.count > 0 and etaQ then
			text = text .. " " .. (etaQ <= 0 and L["Right now with turn-ins."] or format(L["%s after turn-ins."], ns.Time(etaQ)))
		end
		ns:Print(text)
	else
		ns:Print(L["Not enough XP gained yet to work out a rate."])
	end
	ns:Print(format(L["Session: %s, %s XP gained."], ns.Time(elapsed), ns.Long(gained or 0)))
	local avg, samples, sessionKills = ns:GetKillStats()
	local kills, killsAfter = ns:GetKillsToLevel()
	local basis = samples == 0 and L["estimated for mobs your level"]
		or format(samples == 1 and L["based on your last kill"] or L["average of your last %d kills"], samples)
	local text = format(L["About %s kills to level (%s XP per kill, %s)."], ns.Long(kills), ns.Long(avg), basis)
	if q.count > 0 and killsAfter then
		text = text .. " " .. (killsAfter == 0 and L["None after turn-ins."] or format(L["%s after turn-ins."], ns.Long(killsAfter)))
	end
	ns:Print(text .. " " .. format(L["%s kills this session."], ns.Long(sessionKills)))
end

local function Help()
	ns:Print(L["commands:"])
	local function Cmd(cmd, text) print("  |cffffffff" .. cmd .. "|r  " .. text) end
	Cmd("/xpp", L["open options"])
	Cmd("/xpp stats", L["open your questing stats"])
	Cmd("/xpp dungeon", L["show your last dungeon run"])
	Cmd("/xpp report", L["print XP to level, quest XP, XP/hr, time to level and kills to level"])
	Cmd("/xpp reset", L["reset the XP/hr session"])
	Cmd("/xpp color", L["pick the quest segment colour"])
	Cmd("/xpp color overlap", L["pick the rested overlap colour"])
	Cmd("/xpp color xp", L["pick the XP bar colour"])
	Cmd("/xpp color restedxp", L["pick the rested XP colour"])
	Cmd("/xpp color blizzard", L["put the bar colours back to Blizzard's"])
	Cmd("/xpp standalone", L["toggle the standalone bar"])
	Cmd("/xpp lock | unlock", L["lock or unlock the standalone bar"])
end

-- One-time notice when the game can't tell us a completed quest's XP and Questie isn't installed.
function ns:MaybeShowQuestieNotice()
	if self.gameQuestXP or not self.db or self.db.questieNoticeShown or self.HasQuestieXP() then return end
	if not (self.quests.unknown and #self.quests.unknown > 0) then return end
	if not (StaticPopupDialogs and StaticPopup_Show) then return end
	self.db.questieNoticeShown = true
	StaticPopupDialogs.EXPERIENCEPLUS_QUESTIE = {
		text = L["|cffffd100Experience Plus|r\n\nThis version of WoW doesn't tell addons how much XP quests give.\n\nInstall |cffffd100Questie|r to see your completed quest XP on the experience bar. Everything else works without it."],
		button1 = OKAY or "Okay",
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}
	StaticPopup_Show("EXPERIENCEPLUS_QUESTIE")
end

SLASH_EXPERIENCEPLUS1 = "/xpp"
SLASH_EXPERIENCEPLUS2 = "/experienceplus"
SlashCmdList.EXPERIENCEPLUS = function(msg)
	msg = strtrim((msg or ""):lower())
	if msg == "" then
		if not OpenSettings() then Help() end
	elseif msg == "stats" then
		ns:ToggleStats()
	elseif msg == "report" then
		Report()
	elseif msg == "dungeon" or msg == "run" then
		ns:ShowLastRun()
	elseif msg:match("^colou?r") then
		local which = msg:match("^colou?r%s+(%S+)")
		if which == "blizzard" or which == "reset" then
			ns:ResetBarColors()
			ns:Print(L["XP and rested XP colours are back to Blizzard's."])
		elseif not which or ns.COLOR_TARGETS[which] then
			ns:OpenColorPicker(which)
		else
			Help()
		end
	elseif msg == "reset" then
		ns:ResetSession()
	elseif msg == "standalone" then
		ns.db.standalone = not ns.db.standalone
		ns:Print(ns.db.standalone and L["Standalone bar on."] or L["Standalone bar off."])
		ns:ApplySettings()
	elseif msg == "lock" or msg == "unlock" then
		ns.db.locked = (msg == "lock")
		ns:Print(ns.db.locked and L["Standalone bar locked."] or L["Standalone bar unlocked - drag to move."])
	else
		Help()
	end
end
