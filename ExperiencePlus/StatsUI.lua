-- ExperiencePlus: the questing stats window (/xpp stats)

local ADDON, ns = ...
local L = ns.L

local floor, max, min, format = math.floor, math.max, math.min, string.format

local W, H = 980, 676
local PAD = 18
local INNER = W - PAD * 2

local GOLD  = { 1, 0.82, 0 }
local WHITE = { 1, 1, 1 }
local GREY  = { 0.66, 0.62, 0.55 }
local DIM   = { 0.56, 0.53, 0.47 }
local KILL_COLOR    = { 0.61, 0.31, 0.84 }
local EXPLORE_COLOR = { 0.88, 0.66, 0.19 }
local OTHER_COLOR   = { 0.5, 0.5, 0.5 }
local RESTED_TEXT   = { 0.44, 0.66, 1 }

local RANGES = {
	{ key = "session", label = L["Session"] },
	{ key = "level",   label = L["This level"] },
	{ key = "all",     label = L["All time"] },
}

local frame -- built on first open

---------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------
local function FontPath()
	if GameFontNormal and GameFontNormal.GetFont then
		local path = GameFontNormal:GetFont()
		if path then return path end
	end
	return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local function Text(parent, size, color, justify, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	fs:SetFont(FontPath(), size, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 1)
	color = color or WHITE
	fs:SetTextColor(color[1], color[2], color[3])
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

-- Make text fit: smaller, down to 9, then cut short with "..."
local function Fit(fs, width, size)
	fs:SetWidth(0)
	for s = size, 9, -1 do
		fs:SetFont(FontPath(), s, "")
		local w = fs:GetStringWidth()
		if type(w) ~= "number" or w <= width then return end
	end
	fs:SetWidth(width)
end

-- Money for a small space: silver and copper stop mattering once there's plenty of gold
local function RoundMoney(copper)
	copper = floor(copper or 0)
	if copper >= 10000000 then return ns.Money(copper - copper % 10000) end
	if copper >= 1000000 then return ns.Money(copper - copper % 100) end
	return ns.Money(copper)
end

local function Panel(parent)
	local p = CreateFrame("Frame", nil, parent, "BackdropTemplate")
	p:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = false, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	p:SetBackdropColor(0.07, 0.055, 0.035, 0.92)
	p:SetBackdropBorderColor(0.55, 0.42, 0.17, 1)
	return p
end

local function Heading(parent, text)
	local fs = Text(parent, 15, GOLD)
	fs:SetPoint("TOPLEFT", 12, -10)
	fs:SetText(text)
	return fs
end

local function Bar(parent, layer, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
	t:SetColorTexture(1, 1, 1, 1)
	return t
end

local function SetColor(tex, c, a)
	tex:SetVertexColor(c[1], c[2], c[3], a or 1)
end

local function QuestRGB()
	local r, g, b = ns:GetQuestColor()
	return { r, g, b }
end

local function Hex(c)
	return format("|cff%02x%02x%02x", floor(c[1] * 255), floor(c[2] * 255), floor(c[3] * 255))
end

-- A flat button in the window's style: dark with a gold edge; "active" fills it red.
local function FlatButton(parent, label, width, height)
	local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
	b:SetSize(width, height)
	b:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
	})
	b.text = Text(b, 12, GOLD, "CENTER")
	b.text:SetPoint("CENTER", 0, 0)
	b.text:SetText(label)
	function b:SetActive(on)
		self.active = on
		if on then
			self:SetBackdropColor(0.42, 0.11, 0.07, 1)
			self:SetBackdropBorderColor(0.79, 0.63, 0.29, 1)
			self.text:SetTextColor(1, 1, 1)
		else
			self:SetBackdropColor(0.16, 0.13, 0.09, 1)
			self:SetBackdropBorderColor(0.42, 0.32, 0.14, 1)
			self.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
		end
	end
	b:SetScript("OnEnter", function(self) if not self.active then self:SetBackdropColor(0.24, 0.19, 0.12, 1) end end)
	b:SetScript("OnLeave", function(self) self:SetActive(self.active) end)
	b:SetActive(false)
	return b
end

---------------------------------------------------------------------------
-- Overview: headline tiles
---------------------------------------------------------------------------
local function BuildTiles(parent)
	local tiles = {}
	local gap = 10
	local w = (INNER - gap * 4) / 5
	for i = 1, 5 do
		local t = Panel(parent)
		t:SetSize(w, 80)
		t:SetPoint("TOPLEFT", (i - 1) * (w + gap), 0)
		t.label = Text(t, 11, GOLD)
		t.label:SetPoint("TOPLEFT", 12, -11)
		t.value = Text(t, 22, WHITE)
		t.value:SetPoint("TOPLEFT", 12, -29)
		t.sub = Text(t, 11, GREY)
		t.sub:SetPoint("BOTTOMLEFT", 12, 11)
		t.sub:SetWidth(w - 20)
		t.innerW = w - 24
		tiles[i] = t
	end
	tiles[1].label:SetText(L["QUESTS COMPLETED"])
	tiles[2].label:SetText(L["GOLD FROM QUESTS"])
	tiles[3].label:SetText(L["XP EARNED"])
	tiles[4].label:SetText(L["TIME PLAYED"])
	tiles[5].label:SetText(L["AVERAGE XP / HOUR"])
	return tiles
end

---------------------------------------------------------------------------
-- Overview: time per level chart
---------------------------------------------------------------------------
local CHART_SLOTS = 10

local function BuildChart(parent, width, height)
	local p = Panel(parent)
	p:SetSize(width, height)
	p.title = Heading(p, L["Time per level"])

	local legend = Text(p, 11, GREY, "RIGHT")
	legend:SetPoint("TOPRIGHT", -12, -12)
	p.legend = legend

	local areaTop, areaBottom = 40, 30
	local areaH = height - areaTop - areaBottom
	local gap = 10
	local slotW = (width - 24 - gap * (CHART_SLOTS - 1)) / CHART_SLOTS
	p.maxBar = areaH - 20

	local base = Bar(p, "ARTWORK")
	base:SetColorTexture(0.29, 0.23, 0.11, 1)
	base:SetPoint("BOTTOMLEFT", 12, areaBottom)
	base:SetPoint("BOTTOMRIGHT", -12, areaBottom)
	base:SetHeight(1)

	p.slots = {}
	for i = 1, CHART_SLOTS do
		local x = 12 + (i - 1) * (slotW + gap)
		local s = {}
		s.bar = Bar(p, "ARTWORK")
		s.bar:SetPoint("BOTTOMLEFT", x, areaBottom + 1)
		s.bar:SetWidth(slotW)
		s.glow = Bar(p, "BORDER") -- gold outline for the fastest level
		s.glow:SetPoint("TOPLEFT", s.bar, "TOPLEFT", -2, 2)
		s.glow:SetPoint("BOTTOMRIGHT", s.bar, "BOTTOMRIGHT", 2, 0)
		SetColor(s.glow, GOLD)
		s.time = Text(p, 10, GREY, "CENTER")
		s.time:SetPoint("BOTTOM", s.bar, "TOP", 0, 4)
		s.time:SetWidth(slotW + gap)
		s.level = Text(p, 11, DIM, "CENTER")
		s.level:SetPoint("TOP", s.bar, "BOTTOM", 0, -8)
		s.level:SetWidth(slotW)
		p.slots[i] = s
	end

	p.empty = Text(p, 12, GREY, "CENTER")
	p.empty:SetPoint("CENTER", 0, 0)
	p.empty:SetWordWrap(true)
	p.empty:SetWidth(width - 60)
	return p
end

-- All characters: one bar per character, its total time played.
local function FillCharacterChart(p)
	local qc = QuestRGB()
	local chars = ns:StatsChars("ALL")
	p.title:SetText(L["Time played by character"])
	local top = 1
	for _, c in ipairs(chars) do top = max(top, c.e.stats.total.played or 0) end
	for i = 1, CHART_SLOTS do
		local s = p.slots[i]
		local c = chars[i]
		if c then
			local played = c.e.stats.total.played or 0
			s.bar:SetHeight(max(2, p.maxBar * played / top))
			SetColor(s.bar, qc, 0.85)
			s.glow:Hide()
			s.time:SetText(ns.Time(played))
			s.time:SetTextColor(GREY[1], GREY[2], GREY[3])
			s.level:SetText(ns:CharLabel(c.e))
			s.bar:Show(); s.time:Show(); s.level:Show()
		else
			s.bar:Hide(); s.glow:Hide(); s.time:Hide(); s.level:Hide()
		end
	end
	p.legend:SetText(Hex(qc) .. L["Time played since tracking"] .. "|r")
	if #chars == 0 then
		p.empty:SetText(L["No characters recorded yet."])
		p.empty:Show()
	else
		p.empty:Hide()
	end
end

local function FillChart(p, who)
	if who == "ALL" then return FillCharacterChart(p) end
	p.title:SetText(L["Time per level"])
	local qc = QuestRGB()
	local levels = ns:StatsLevels(CHART_SLOTS, who)
	local fastest = ns:StatsLevelExtremes(who)
	local top = 1
	for _, e in ipairs(levels) do top = max(top, e.bucket.played or 0) end

	local shown = 0
	for i = 1, CHART_SLOTS do
		local s = p.slots[i]
		local e = levels[i]
		if e then
			shown = shown + 1
			local played = e.bucket.played or 0
			s.bar:SetHeight(max(2, p.maxBar * played / top))
			local timeText = ns.Time(played)
			if e.current then
				SetColor(s.bar, qc, 0.4)
				s.time:SetText(timeText) -- the faded bar says it isn't finished
				s.time:SetTextColor(qc[1], qc[2], qc[3])
				s.level:SetTextColor(qc[1], qc[2], qc[3])
			elseif e.bucket.partial then
				SetColor(s.bar, qc, 0.4)
				s.time:SetText(timeText .. "*")
				s.time:SetTextColor(GREY[1], GREY[2], GREY[3])
				s.level:SetTextColor(DIM[1], DIM[2], DIM[3])
			else
				SetColor(s.bar, qc, 0.85)
				s.time:SetText(timeText)
				s.time:SetTextColor(GREY[1], GREY[2], GREY[3])
				s.level:SetTextColor(DIM[1], DIM[2], DIM[3])
			end
			if fastest and fastest.level == e.level then
				s.glow:Show()
				s.time:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
			else
				s.glow:Hide()
			end
			s.level:SetText(e.level)
			s.level:SetTextColor(e.current and qc[1] or DIM[1], e.current and qc[2] or DIM[2], e.current and qc[3] or DIM[3])
			s.bar:Show(); s.time:Show(); s.level:Show()
		else
			s.bar:Hide(); s.glow:Hide(); s.time:Hide(); s.level:Hide()
		end
	end

	p.legend:SetText(Hex(qc) .. L["Time played"] .. "|r   " .. Hex(GREY) .. L["gold: fastest   faded: current level   *: part-tracked"] .. "|r")
	Fit(p.legend, 420, 11)
	if shown == 0 then
		p.empty:SetText(L["Play a little and your time at each level shows up here."])
		p.empty:Show()
	else
		p.empty:Hide()
	end
end

---------------------------------------------------------------------------
-- Overview: XP sources
---------------------------------------------------------------------------
local function BuildSources(parent, width, height)
	local p = Panel(parent)
	p:SetSize(width, height)
	Heading(p, L["Where your XP came from"])
	local barW = width - 24

	p.stack = {}
	for i = 1, 4 do
		local t = Bar(p, "ARTWORK")
		t:SetHeight(18)
		p.stack[i] = t
	end
	local frameEdge = Bar(p, "BORDER")
	frameEdge:SetColorTexture(0, 0, 0, 1)
	frameEdge:SetPoint("TOPLEFT", 11, -39)
	frameEdge:SetSize(barW + 2, 20)
	p.barW, p.barX = barW, 12

	p.rows = {}
	for i = 1, 4 do
		local y = -74 - (i - 1) * 24
		local r = {}
		r.swatch = Bar(p, "ARTWORK")
		r.swatch:SetSize(11, 11)
		r.swatch:SetPoint("TOPLEFT", 12, y - 2)
		r.name = Text(p, 13, WHITE)
		r.name:SetPoint("TOPLEFT", 30, y)
		r.value = Text(p, 13, GREY, "RIGHT")
		r.value:SetPoint("TOPRIGHT", -58, y)
		r.pct = Text(p, 13, WHITE, "RIGHT")
		r.pct:SetPoint("TOPRIGHT", -12, y)
		p.rows[i] = r
	end

	local line = Bar(p, "ARTWORK")
	line:SetColorTexture(0.23, 0.18, 0.09, 1)
	line:SetPoint("BOTTOMLEFT", 12, 60)
	line:SetPoint("BOTTOMRIGHT", -12, 60)
	line:SetHeight(1)

	p.killsLabel = Text(p, 12, GREY)
	p.killsLabel:SetPoint("BOTTOMLEFT", 12, 36)
	p.killsLabel:SetText(L["Kills"])
	p.killsValue = Text(p, 12, WHITE, "RIGHT")
	p.killsValue:SetPoint("BOTTOMRIGHT", -12, 36)
	p.restedLabel = Text(p, 12, GREY)
	p.restedLabel:SetPoint("BOTTOMLEFT", 12, 14)
	p.restedLabel:SetText(L["Rested bonus"])
	p.restedValue = Text(p, 12, RESTED_TEXT, "RIGHT")
	p.restedValue:SetPoint("BOTTOMRIGHT", -12, 14)
	return p
end

local function FillSources(p, b)
	local qc = QuestRGB()
	local other = max((b.xp or 0) - (b.quest or 0) - (b.kill or 0) - (b.explore or 0), 0)
	local parts = {
		{ L["Quests"], b.quest or 0, qc },
		{ L["Kills"], b.kill or 0, KILL_COLOR },
		{ L["Exploration"], b.explore or 0, EXPLORE_COLOR },
		{ L["Other"], other, OTHER_COLOR },
	}
	local total = 0
	for _, part in ipairs(parts) do total = total + part[2] end

	local x = p.barX
	for i, part in ipairs(parts) do
		local t = p.stack[i]
		local w = total > 0 and p.barW * part[2] / total or 0
		if w >= 1 then
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", x, -40)
			t:SetWidth(w)
			SetColor(t, part[3])
			t:Show()
			x = x + w
		else
			t:Hide()
		end
		local r = p.rows[i]
		local showRow = i <= 3 or part[2] > 0
		r.swatch:SetShown(showRow); r.name:SetShown(showRow); r.value:SetShown(showRow); r.pct:SetShown(showRow)
		if showRow then
			SetColor(r.swatch, part[3])
			r.name:SetText(part[1])
			r.value:SetText(ns.Long(part[2]))
			r.pct:SetText(total > 0 and format("%d%%", floor(part[2] / total * 100 + 0.5)) or "-")
		end
	end
	if total == 0 then
		local t = p.stack[1]
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", p.barX, -40)
		t:SetWidth(p.barW)
		t:SetVertexColor(0.18, 0.15, 0.10, 1)
		t:Show()
	end

	local kills = b.kills or 0
	p.killsValue:SetText(kills > 0 and format(L["%s · %s XP each"], ns.Long(kills), ns.Long((b.kill or 0) / kills)) or L["none yet"])
	p.restedValue:SetText((b.rested or 0) > 0 and format(L["+%s XP"], ns.Long(b.rested)) or L["none"])
end

---------------------------------------------------------------------------
-- Overview: bottom panels
---------------------------------------------------------------------------
local function BuildZones(parent, width, height)
	local p = Panel(parent)
	p:SetSize(width, height)
	Heading(p, L["Top zones"])
	p.rows = {}
	for i = 1, 4 do
		local y = -36 - (i - 1) * 32
		local r = {}
		r.name = Text(p, 12, WHITE)
		r.name:SetPoint("TOPLEFT", 12, y)
		r.value = Text(p, 12, GREY, "RIGHT")
		r.value:SetPoint("TOPRIGHT", -12, y)
		r.name:SetPoint("RIGHT", r.value, "LEFT", -8, 0)
		r.track = Bar(p, "ARTWORK")
		r.track:SetColorTexture(0.18, 0.15, 0.09, 1)
		r.track:SetPoint("TOPLEFT", 12, y - 17)
		r.track:SetSize(width - 24, 5)
		r.fill = Bar(p, "ARTWORK", 1)
		r.fill:SetPoint("TOPLEFT", r.track, "TOPLEFT")
		r.fill:SetHeight(5)
		p.rows[i] = r
	end
	p.empty = Text(p, 12, GREY)
	p.empty:SetPoint("TOPLEFT", 12, -38)
	p.empty:SetText(L["No zones yet."])
	p.trackW = width - 24
	return p
end

local function FillZones(p, who)
	local qc = QuestRGB()
	local zones = ns:StatsZones(who)
	local top = zones[1] and zones[1].xp or 1
	for i, r in ipairs(p.rows) do
		local z = zones[i]
		local show = z ~= nil
		r.name:SetShown(show); r.value:SetShown(show); r.track:SetShown(show); r.fill:SetShown(show)
		if show then
			r.name:SetText(z.name)
			r.value:SetText(format(L["%s XP"], ns.Long(z.xp)) .. " · " .. ns.Plural(z.quests, "%s quest", "%s quests"))
			r.fill:SetWidth(max(1, p.trackW * z.xp / max(top, 1)))
			SetColor(r.fill, qc)
		end
	end
	p.empty:SetShown(#zones == 0)
end

local function Row(p, i, step, width)
	local y = -36 - (i - 1) * step
	local r = {}
	r.left = Text(p, 12, GREY)
	r.left:SetPoint("TOPLEFT", 12, y)
	r.right = Text(p, 12, WHITE, "RIGHT")
	r.right:SetPoint("TOPRIGHT", -12, y)
	return r
end

local function BuildHighlights(parent, width, height)
	local p = Panel(parent)
	p:SetSize(width, height)
	Heading(p, L["Highlights"])
	p.rows = {}
	for i = 1, 5 do
		p.rows[i] = Row(p, i, 24, width)
		-- the number keeps its place on the right; a long quest name gives way, not the label
		local r = p.rows[i]
		if i <= 2 then
			r.amount = Text(p, 12, WHITE, "RIGHT")
			r.amount:SetPoint("TOPRIGHT", -12, -36 - (i - 1) * 24)
			r.right:ClearAllPoints()
			r.right:SetPoint("RIGHT", r.amount, "LEFT", 0, 0)
		end
		r.right:SetPoint("LEFT", r.left, "RIGHT", 10, 0)
	end
	p.rows[1].left:SetText(L["Most valuable quest"])
	p.rows[2].left:SetText(L["Richest quest"])
	p.rows[3].left:SetText(L["Fastest level"])
	p.rows[4].left:SetText(L["Slowest level"])
	p.rows[5].left:SetText(L["Most quests in a day"])
	return p
end

local function FillHighlights(p, who)
	local qc = QuestRGB()
	local all = who == "ALL"
	-- with every character shown, say whose it was
	local function By(e) return all and e and ("  " .. ns:CharLabel(e)) or "" end
	local quest, rich = ns:StatsBest(who)
	p.rows[1].right:SetText(quest and quest.title .. By(quest.e) or "-")
	p.rows[1].amount:SetText(quest and "  " .. Hex(qc) .. "+" .. ns.Long(quest.xp) .. "|r" or " ")
	p.rows[2].right:SetText(rich and rich.title .. By(rich.e) or "-")
	p.rows[2].amount:SetText(rich and "  " .. RoundMoney(rich.money) or " ")
	local fastest, slowest = ns:StatsLevelExtremes(who)
	p.rows[3].right:SetText(fastest and format(L["%d in %s"], fastest.level, ns.Time(fastest.bucket.played)) .. By(fastest.e) or "-")
	p.rows[4].right:SetText(slowest and slowest ~= fastest and format(L["%d in %s"], slowest.level, ns.Time(slowest.bucket.played)) .. By(slowest.e) or "-")
	local day, n = ns:StatsBestDay(who)
	local dayText = "-"
	if day then
		local y, m, d = day:match("(%d+)-(%d+)-(%d+)")
		local ok, label = pcall(date, L["%d %b"], time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 12 }))
		dayText = format("%d · %s", n, ok and label or day)
	end
	p.rows[5].right:SetText(dayText)
end

local function BuildRecent(parent, width, height)
	local p = Panel(parent)
	p:SetSize(width, height)
	Heading(p, L["Recent turn-ins"])
	p.rows = {}
	for i = 1, 5 do
		local y = -36 - (i - 1) * 24
		local r = {}
		r.title = Text(p, 12, WHITE)
		r.title:SetPoint("TOPLEFT", 12, y)
		r.xp = Text(p, 12, WHITE, "RIGHT")
		r.xp:SetPoint("TOPRIGHT", -74, y)
		r.money = Text(p, 12, GREY, "RIGHT")
		r.money:SetPoint("TOPRIGHT", -12, y)
		p.rows[i] = r
	end
	p.empty = Text(p, 12, GREY)
	p.empty:SetPoint("TOPLEFT", 12, -38)
	p.empty:SetText(L["No quests handed in yet."])
	p.textW = width - 24
	return p
end

local function ShortMoney(copper)
	copper = floor(copper or 0)
	if copper <= 0 then return "" end
	local g, s, c = floor(copper / 10000), floor(copper / 100) % 100, copper % 100
	local G, S, C = GOLD_AMOUNT_SYMBOL or "g", SILVER_AMOUNT_SYMBOL or "s", COPPER_AMOUNT_SYMBOL or "c"
	if g > 0 then return s > 0 and format("%d%s %d%s", g, G, s, S) or format("%d%s", g, G) end
	if s > 0 then return format("%d%s", s, S) end
	return format("%d%s", c, C)
end

local function FillRecent(p, who)
	local qc = QuestRGB()
	local recent = ns:StatsRecent(who, 5)
	for i, r in ipairs(p.rows) do
		local e = recent[i]
		r.title:SetShown(e ~= nil); r.xp:SetShown(e ~= nil); r.money:SetShown(e ~= nil)
		if e then
			r.title:SetText(who == "ALL" and format("%s  %s", e.title, ns:CharLabel(e.e)) or e.title)
			r.xp:SetText((e.xp or 0) > 0 and ("+" .. ns.Long(e.xp)) or "")
			r.xp:SetTextColor(qc[1], qc[2], qc[3])
			local money = ShortMoney(e.money)
			r.money:SetText(money)
			-- the name gets whatever room the XP and money leave
			r.title:SetWidth(p.textW - ((e.xp or 0) > 0 and 126 or money ~= "" and 62 or 0))
		end
	end
	p.empty:SetShown(#recent == 0)
end

---------------------------------------------------------------------------
-- List tabs (Levels, Zones, Quests)
---------------------------------------------------------------------------
local ROW_H = 22

local function BuildList(parent, columns, emptyText)
	local p = Panel(parent)
	p:SetAllPoints(parent)
	p.columns = columns

	local x = 14
	for _, col in ipairs(columns) do
		col.x = x
		local h = Text(p, 12, GOLD, col.justify)
		h:SetPoint("TOPLEFT", x, -12)
		h:SetWidth(col.width)
		h:SetText(col.label)
		x = x + col.width + 12
	end
	local line = Bar(p, "ARTWORK")
	line:SetColorTexture(0.29, 0.23, 0.11, 1)
	line:SetPoint("TOPLEFT", 10, -32)
	line:SetPoint("TOPRIGHT", -10, -32)
	line:SetHeight(1)

	local sf = CreateFrame("ScrollFrame", nil, p, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 4, -36)
	sf:SetPoint("BOTTOMRIGHT", -30, 8)
	local child = CreateFrame("Frame", nil, sf)
	child:SetSize(INNER - 40, 1)
	sf:SetScrollChild(child)
	p.scroll, p.child, p.rows = sf, child, {}

	p.empty = Text(p, 13, GREY, "CENTER")
	p.empty:SetPoint("CENTER", 0, 0)
	p.empty:SetText(emptyText)

	function p:SetData(data)
		for i, values in ipairs(data) do
			local r = self.rows[i]
			if not r then
				r = { cells = {} }
				r.bg = self.child:CreateTexture(nil, "BACKGROUND")
				r.bg:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
				r.bg:SetSize(INNER - 40, ROW_H)
				r.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.03 or 0)
				for c, col in ipairs(self.columns) do
					local fs = Text(self.child, 12, col.color or WHITE, col.justify)
					fs:SetPoint("TOPLEFT", col.x - 4, -(i - 1) * ROW_H - 5)
					fs:SetWidth(col.width)
					r.cells[c] = fs
				end
				self.rows[i] = r
			end
			r.bg:Show()
			for c, fs in ipairs(r.cells) do
				fs:SetText(values[c] or "")
				fs:Show()
			end
		end
		for i = #data + 1, #self.rows do
			local r = self.rows[i]
			r.bg:Hide()
			for _, fs in ipairs(r.cells) do fs:Hide() end
		end
		self.child:SetHeight(max(1, #data * ROW_H))
		self.empty:SetShown(#data == 0)
	end
	return p
end

local function LevelsData(who)
	local out = {}
	local levels = ns:StatsLevels(nil, who)
	for i = #levels, 1, -1 do
		local e = levels[i]
		local b = e.bucket
		local played = b.played or 0
		local timeText = ns.Time(played)
		if e.current then timeText = format(L["%s so far"], timeText) elseif b.partial then timeText = timeText .. "*" end
		out[#out + 1] = {
			who == "ALL" and format("%s  %d", ns:CharLabel(e.e), e.level) or tostring(e.level),
			timeText,
			played >= 60 and ns.Long((b.xp or 0) / played * 3600) or "-",
			ns.Long(b.quests or 0),
			ns.Long(b.kills or 0),
			ns.Long(b.quest or 0),
			ns.Money(b.money or 0),
		}
	end
	return out
end

local function ZonesData(who)
	local out = {}
	for _, z in ipairs(ns:StatsZones(who)) do
		out[#out + 1] = { z.name, ns.Long(z.xp), z.rate and ns.Long(z.rate) or "-", ns.Long(z.quests), ns.Money(z.money) }
	end
	return out
end

local function QuestsData(who)
	local out = {}
	for _, e in ipairs(ns:StatsRecent(who, 200)) do
		out[#out + 1] = {
			who == "ALL" and format("%s  %s", e.title, ns:CharLabel(e.e)) or e.title,
			e.zone or "",
			tostring(e.level or ""),
			(e.xp or 0) > 0 and ("+" .. ns.Long(e.xp)) or "-",
			ns.Money(e.money or 0),
			e.t and date(L["%d %b %H:%M"], e.t) or "",
		}
	end
	return out
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local function Build()
	local f = CreateFrame("Frame", "ExperiencePlusStatsFrame", UIParent, "BackdropTemplate")
	f:SetSize(W, H)
	f:SetPoint("CENTER", 0, 20)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	f:Hide()
	if UISpecialFrames then table.insert(UISpecialFrames, "ExperiencePlusStatsFrame") end -- Escape closes it

	-- header
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(48, 48)
	icon:SetPoint("TOPLEFT", PAD + 2, -16)
	icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
	if icon.SetMask then pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end

	local title = Text(f, 19, GOLD)
	title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 12, -5)
	title:SetText(L["Experience Plus: Questing Stats"])
	f.subtitle = Text(f, 12, GREY)
	f.subtitle:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -6, -6)

	f.rangeButtons = {}
	local bx = -48
	for i = #RANGES, 1, -1 do
		local r = RANGES[i]
		local b = FlatButton(f, r.label, r.key == "level" and 84 or 74, 24)
		b:SetPoint("TOPRIGHT", bx, -26)
		bx = bx - (r.key == "level" and 84 or 74) - 4
		b:SetScript("OnClick", function()
			ns.db.statsRange = r.key
			ns:RefreshStats()
		end)
		f.rangeButtons[r.key] = b
	end

	-- character picker: this character, an alt, or all of them
	f.charButton = FlatButton(f, L["This character"], 176, 24)
	f.charButton:SetPoint("TOPRIGHT", bx - 6, -26)
	f.subtitleW = W + (bx - 6 - 176) - (PAD + 62) - 12 -- the line under the title stops short of it
	-- a down arrow from the game's own scroll buttons (the font has no arrow character)
	local arrow = f.charButton:CreateTexture(nil, "OVERLAY")
	arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up")
	arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
	arrow:SetSize(14, 12)
	arrow:SetPoint("RIGHT", -8, 0)
	f.charButton.text:ClearAllPoints()
	f.charButton.text:SetPoint("CENTER", -8, 0)
	f.charMenu = Panel(f)
	f.charMenu:SetFrameStrata("DIALOG")
	f.charMenu:SetPoint("TOPLEFT", f.charButton, "BOTTOMLEFT", 0, -2)
	f.charMenu:SetWidth(240)
	f.charMenu:Hide()
	f.charMenu.items = {}
	f.charButton:SetScript("OnClick", function()
		if f.charMenu:IsShown() then f.charMenu:Hide() else ns:OpenCharMenu() end
	end)

	-- content area
	local content = CreateFrame("Frame", nil, f)
	content:SetPoint("TOPLEFT", PAD, -78)
	content:SetSize(INNER, H - 78 - 46)
	f.content = content

	local overview = CreateFrame("Frame", nil, content)
	overview:SetAllPoints(content)
	f.overview = overview

	local tilesRow = CreateFrame("Frame", nil, overview)
	tilesRow:SetPoint("TOPLEFT")
	tilesRow:SetSize(INNER, 80)
	f.tiles = BuildTiles(tilesRow)

	local midH = 246
	f.chart = BuildChart(overview, 620, midH)
	f.chart:SetPoint("TOPLEFT", 0, -90)
	f.sources = BuildSources(overview, INNER - 630, midH)
	f.sources:SetPoint("TOPLEFT", 630, -90)

	local botY, botH = -90 - midH - 10, 166
	local colW = (INNER - 20) / 3
	f.zones = BuildZones(overview, colW, botH)
	f.zones:SetPoint("TOPLEFT", 0, botY)
	f.highlights = BuildHighlights(overview, colW, botH)
	f.highlights:SetPoint("TOPLEFT", colW + 10, botY)
	f.recent = BuildRecent(overview, colW, botH)
	f.recent:SetPoint("TOPLEFT", (colW + 10) * 2, botY)

	f.note = Text(overview, 11, DIM)
	f.note:SetPoint("TOPLEFT", 0, botY - botH - 8)
	f.note:SetWidth(INNER)
	f.note:SetWordWrap(true)

	-- list tabs
	local function ListHolder()
		local h = CreateFrame("Frame", nil, content)
		h:SetAllPoints(content)
		h:Hide()
		return h
	end
	f.levelsTab = ListHolder()
	f.levelsList = BuildList(f.levelsTab, {
		{ label = L["Level"], width = 150 },
		{ label = L["Time played"], width = 120 },
		{ label = L["XP / hour"], width = 100, justify = "RIGHT" },
		{ label = L["Quests"], width = 70, justify = "RIGHT" },
		{ label = L["Kills"], width = 70, justify = "RIGHT" },
		{ label = L["Quest XP"], width = 100, justify = "RIGHT" },
		{ label = L["Gold from quests"], width = 200, justify = "RIGHT" },
	}, L["Nothing recorded yet. Your levels appear here as you play."])
	f.zonesTab = ListHolder()
	f.zonesList = BuildList(f.zonesTab, {
		{ label = L["Zone"], width = 290 },
		{ label = L["XP"], width = 120, justify = "RIGHT" },
		{ label = L["XP / hour"], width = 120, justify = "RIGHT" },
		{ label = L["Quests"], width = 90, justify = "RIGHT" },
		{ label = L["Gold from quests"], width = 208, justify = "RIGHT" },
	}, L["Nothing recorded yet. Zones appear here as you earn XP in them."])
	f.zonesList:ClearAllPoints()
	f.zonesList:SetPoint("TOPLEFT")
	f.zonesList:SetPoint("BOTTOMRIGHT", 0, 22)
	local zoneNote = Text(f.zonesTab, 11, DIM)
	zoneNote:SetPoint("BOTTOMLEFT", 2, 3)
	zoneNote:SetWidth(INNER)
	zoneNote:SetText(L["XP per hour is counted from version 1.22 on, after 10 minutes in a zone. Quests count in the zone you finished them in."])
	f.questsTab = ListHolder()
	f.questsList = BuildList(f.questsTab, {
		{ label = L["Quest"], width = 290 },
		{ label = L["Zone"], width = 170 },
		{ label = L["Level"], width = 50, justify = "RIGHT" },
		{ label = L["XP"], width = 80, justify = "RIGHT" },
		{ label = L["Gold"], width = 140, justify = "RIGHT" },
		{ label = L["Handed in"], width = 110, justify = "RIGHT" },
	}, L["No quests handed in yet. Your last 100 turn-ins per character appear here."])

	-- bottom tabs, hanging off the frame like the game's own windows
	local tabs = {
		{ key = "overview", label = L["Overview"], holder = overview },
		{ key = "levels", label = L["Levels"], holder = f.levelsTab },
		{ key = "zones", label = L["Zones"], holder = f.zonesTab },
		{ key = "quests", label = L["Quests"], holder = f.questsTab },
	}
	f.tabs = {}
	local tx = 16
	for _, t in ipairs(tabs) do
		local b = FlatButton(f, t.label, 104, 30)
		b.text:SetFont(FontPath(), 13, "")
		b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", tx, 6)
		tx = tx + 108
		b:SetScript("OnClick", function()
			ns.db.statsTab = t.key
			ns:RefreshStats()
		end)
		b.key, b.holder = t.key, t.holder
		f.tabs[#f.tabs + 1] = b
	end

	f:SetScript("OnHide", function() f.charMenu:Hide() end)
	f:SetScript("OnShow", function()
		ns:LifetimeQuests(true)
		ns:RefreshStats()
	end)
	return f
end

---------------------------------------------------------------------------
-- Filling it in
---------------------------------------------------------------------------
local function RangeWord(range)
	if range == "session" then return L["this session"] end
	if range == "level" then return L["this level"] end
	return L["since tracking"]
end

-- Which characters the window shows: nil (logged-in character), a key, or "ALL".
local function SelectedWho()
	local who = ns.db.statsWho
	if who == nil or who == "ALL" then return who end
	if who == ns:CurrentKey() then return nil end
	if not (ns.db.chars and ns.db.chars[who]) then
		ns.db.statsWho = nil
		return nil
	end
	return who
end

-- Session only exists for the logged-in character, and "This level" for one character.
local function RangeAllowed(range, who)
	if who == "ALL" then return range == "all" end
	if who ~= nil then return range ~= "session" end
	return true
end

function ns:OpenCharMenu()
	local f = frame
	local menu = f.charMenu
	local entries = { { who = nil, text = L["This character"] }, { who = "ALL", text = L["All characters"] } }
	local realm = GetRealmName and GetRealmName() or ""
	for _, c in ipairs(self:StatsChars("ALL")) do
		if c.key ~= self:CurrentKey() then
			local e = c.e
			local where = (e.realm and e.realm ~= realm) and (" - " .. e.realm) or ""
			entries[#entries + 1] = { who = c.key, text = format("%s%s  |cff9d9d9d%s|r", self:CharLabel(e), where, format(L["level %s"], tostring(e.level or "?"))) }
		end
	end
	local current = SelectedWho()
	local widest = 204
	for i, entry in ipairs(entries) do
		local b = menu.items[i]
		if not b then
			b = FlatButton(menu, "", 224, 22)
			b.text:ClearAllPoints()
			b.text:SetPoint("LEFT", 10, 0)
			b.text:SetJustifyH("LEFT")
			b:SetPoint("TOPLEFT", 8, -8 - (i - 1) * 24)
			menu.items[i] = b
		end
		b.text:SetText(entry.text)
		local w = b.text:GetStringWidth()
		if type(w) == "number" then widest = max(widest, w) end
		b:SetActive(entry.who == current)
		b:SetScript("OnClick", function()
			ns.db.statsWho = entry.who
			menu:Hide()
			ns:RefreshStats()
		end)
		b:Show()
	end
	for i = #entries + 1, #menu.items do menu.items[i]:Hide() end
	-- as wide as the longest name and realm
	for i = 1, #entries do menu.items[i]:SetWidth(widest + 20) end
	menu:SetWidth(widest + 36)
	menu:SetHeight(16 + #entries * 24 - 2)
	menu:Show()
end

local function FillTiles(f, range, b, who)
	local t = f.tiles
	local sinceT = ns:StatsSince(who)
	local since = sinceT and date(L["%d %b"], sinceT) or "-"

	-- Quests completed
	if range == "all" then
		local lifetime = ns:StatsLifetime(who)
		if lifetime then
			t[1].value:SetText(ns.Long(lifetime))
			t[1].sub:SetText(format(L["ever · %s since tracking"], ns.Long(b.quests or 0)))
		else
			t[1].value:SetText(ns.Long(b.quests or 0))
			t[1].sub:SetText(L["since tracking"])
		end
	else
		t[1].value:SetText(ns.Long(b.quests or 0))
		t[1].sub:SetText(RangeWord(range))
	end

	-- Gold
	t[2].value:SetText(RoundMoney(b.money))
	t[2].sub:SetText((b.quests or 0) > 0 and format(L["%s per quest"], ShortMoney((b.money or 0) / b.quests)) or RangeWord(range))

	-- XP
	t[3].value:SetText(ns.Long(b.xp or 0))
	t[3].sub:SetText(range == "all" and format(L["since %s"], since) or RangeWord(range))

	-- Time played
	t[4].value:SetText((b.played or 0) > 0 and ns.Time(b.played) or "-")
	if range == "all" and who == "ALL" then
		local n = #ns:StatsChars("ALL")
		t[4].sub:SetText(format(n == 1 and L["%d character"] or L["%d characters"], n))
	elseif range == "all" then
		local n, sum = 0, 0
		for _, e in ipairs(ns:StatsLevels(nil, who)) do
			if not e.current and not e.bucket.partial and (e.bucket.played or 0) > 60 then
				n, sum = n + 1, sum + e.bucket.played
			end
		end
		t[4].sub:SetText(n > 0 and format(L["%s per level"], ns.Time(sum / n)) or format(L["since %s"], since))
	else
		t[4].sub:SetText(RangeWord(range))
	end

	-- XP / hour
	local played = b.played or 0
	t[5].value:SetText(played >= 60 and ns.Long((b.xp or 0) / played * 3600) or "-")
	local bestRate, bestLevel
	for _, e in ipairs(ns:StatsLevels(nil, who)) do
		local eb = e.bucket
		if not e.current and not eb.partial and (eb.played or 0) > 300 then
			local rate = eb.xp / eb.played * 3600
			if not bestRate or rate > bestRate then bestRate, bestLevel = rate, e.level end
		end
	end
	t[5].sub:SetText(bestRate and format(L["best: %s at level %d"], ns.Long(bestRate), bestLevel) or RangeWord(range))
end

local refreshPending
function ns:RefreshStats()
	local f = frame
	if not f or not f:IsShown() or not self.db then return end
	local who = SelectedWho()
	local range = self.db.statsRange or "all"
	if not RangeAllowed(range, who) then range = "all" end
	local tab = self.db.statsTab or "overview"
	local b = self:StatsBucket(range, who)

	for key, btn in pairs(f.rangeButtons) do
		btn:SetActive(key == range)
		-- the range only applies to the overview's totals
		btn:SetShown(tab == "overview" and RangeAllowed(key, who))
	end
	for _, t in ipairs(f.tabs) do
		t:SetActive(t.key == tab)
		t.holder:SetShown(t.key == tab)
	end

	local sinceT = self:StatsSince(who)
	local since = sinceT and date(L["%d %b"], sinceT) or "-"
	if who == "ALL" then
		local n = #self:StatsChars("ALL")
		f.charButton.text:SetText(L["All characters"])
		f.subtitle:SetText(format(n == 1 and L["%d character · tracking since %s"] or L["%d characters · tracking since %s"], n, since))
	elseif who then
		local e = self.db.chars[who]
		f.charButton.text:SetText(self:CharName(e))
		f.subtitle:SetText(format(L["%s · level %s %s · last played %s · tracking since %s"], self:CharLabel(e),
			tostring(e.level or "?"), e.class or "", e.lastSeen and date(L["%d %b"], e.lastSeen) or "-", since))
	else
		f.charButton.text:SetText(L["This character"])
		f.subtitle:SetText(format(L["Level %d · %s · tracking since %s"], UnitLevel("player"),
			(GetRealZoneText and GetRealZoneText()) or "", since))
	end

	Fit(f.subtitle, f.subtitleW, 12)
	Fit(f.charButton.text, 144, 12)

	if tab == "overview" then
		FillTiles(f, range, b, who)
		for _, t in ipairs(f.tiles) do Fit(t.value, t.innerW, 22) end
		FillChart(f.chart, who)
		FillSources(f.sources, b)
		FillZones(f.zones, who)
		FillHighlights(f.highlights, who)
		FillRecent(f.recent, who)
		if who == "ALL" then
			f.note:SetText(L["\"Quests completed\" adds up every quest each character has ever finished, as of when you last played them. Everything else is recorded since Experience Plus started tracking.\nTop zones, highlights and recent turn-ins always cover all time."])
		else
			f.note:SetText(L["\"Quests completed\" counts every quest this character has ever finished. Everything else is recorded since Experience Plus started tracking.\nTop zones, highlights and recent turn-ins always cover all time."])
		end
	elseif tab == "levels" then
		f.levelsList:SetData(LevelsData(who))
	elseif tab == "zones" then
		f.zonesList:SetData(ZonesData(who))
	elseif tab == "quests" then
		f.questsList:SetData(QuestsData(who))
	end
end

function ns:ToggleStats()
	if not frame then frame = Build() end
	frame:SetShown(not frame:IsShown())
end

-- Keep it live while open, at most once a second.
ns:OnUpdateAll(function()
	if not frame or not frame:IsShown() or refreshPending then return end
	refreshPending = true
	C_Timer.After(1, function()
		refreshPending = false
		ns:RefreshStats()
	end)
end)
