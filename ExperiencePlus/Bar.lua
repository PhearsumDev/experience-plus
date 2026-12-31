-- ExperiencePlus: drawing
-- Adds a coloured "completed quests" segment to the experience bar and a richer tooltip with XP/hr and time to level.

local ADDON, ns = ...
local L = ns.L

local floor, max, min, format = math.floor, math.max, math.min, string.format

-- The segment uses the classic statusbar texture (a soft vertical gradient made for tinting),
-- tinted to the chosen colour (pastel mint by default), with a faint sheen on top so it reads like the other HUD fills.
local BAR_TEX   = "Interface\\TargetingFrame\\UI-StatusBar"
local SPARK_TEX = "Interface\\CastingBar\\UI-CastingBar-Spark"
local RESTED_ALPHA = 0.5 -- the rested stretch is the rested colour, see-through

local overlays, hooked = {}, {}

---------------------------------------------------------------------------
-- Tooltip
---------------------------------------------------------------------------
local function Header(tt, text)
	tt:AddLine(" ")
	tt:AddLine(text, 1, 0.82, 0)
end

local function Row(tt, left, right, r, g, b)
	tt:AddDoubleLine(left, right, 1, 1, 1, r or 1, g or 1, b or 1)
end

-- Completed quests (and ones with unknown XP) grouped by the quest log header they sit under,
-- zones with the most XP first, and each zone's quests biggest first
function ns.QuestsByZone(list, unknown)
	local groups, byZone = {}, {}
	local function Add(e)
		local zone = e.zone or L["Other"]
		local g = byZone[zone]
		if not g then
			g = { zone = zone, list = {}, xp = 0 }
			byZone[zone] = g
			groups[#groups + 1] = g
		end
		g.list[#g.list + 1] = e
		g.xp = g.xp + (e.xp or 0)
	end
	for _, e in ipairs(list or {}) do Add(e) end
	for _, e in ipairs(unknown or {}) do Add(e) end
	table.sort(groups, function(a, b)
		if a.xp ~= b.xp then return a.xp > b.xp end
		return a.zone < b.zone
	end)
	for _, g in ipairs(groups) do
		table.sort(g.list, function(a, b) return (a.xp or 0) > (b.xp or 0) end)
	end
	return groups
end

-- your level and XP, when the tooltip doesn't already say so
local function DrawTitle(tt, needTitle, footer)
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	if needTitle then
		tt:SetText(format(L["Level %d   %s / %s XP (%d%%)"], UnitLevel("player"), ns.Long(cur), ns.Long(maxXP),
			maxXP > 0 and floor(cur / maxXP * 100) or 0), 1, 1, 1)
		local exh = GetXPExhaustion and GetXPExhaustion()
		if exh and exh > 0 then
			tt:AddLine(format(L["Rested: %s XP"], ns.Long(exh)), 0.35, 0.65, 1)
		end
	elseif ns.isClassic and not ns.ModernLog() and footer ~= "dominos" then
		-- TBC Anniversary's own tooltip only shows your rest state, so add your XP
		tt:AddLine(" ")
		tt:AddLine(format(L["Level %d   %s / %s XP (%d%%)"], UnitLevel("player"), ns.Long(cur), ns.Long(maxXP),
			maxXP > 0 and floor(cur / maxXP * 100) or 0), 1, 1, 1)
		local exh = GetXPExhaustion and GetXPExhaustion()
		if exh and exh > 0 then
			tt:AddLine(format(L["Rested: %s XP"], ns.Long(exh)), 0.35, 0.65, 1)
		end
	end
end

-- What handing in your completed quests does for you: "Level 54 + 30%", or the XP still to go
local function AfterTurnIns(after, afterPct)
	return ns:LandingText() or format("%s  (%s)", ns.Long(after), ns.Pct(afterPct))
end

-- Completed quests that lose XP if you level up before handing them in are picked out in orange,
-- with the total at stake
local FADE_R, FADE_G, FADE_B = 1, 0.6, 0.2

local function QuestRow(tt, e, left, right, r, g, b)
	if e.fades then r, g, b = FADE_R, FADE_G, FADE_B end
	Row(tt, left, right, r, g, b)
end

local function FadeLine(tt)
	local q = ns.quests
	if (q.fading or 0) == 0 then return end
	tt:AddDoubleLine(format(L["Worth less at level %d"], UnitLevel("player") + 1) .. " (" .. q.fading .. ")",
		"-" .. ns.Long(q.fadeLoss), FADE_R, FADE_G, FADE_B, FADE_R, FADE_G, FADE_B)
end

-- The usual tooltip: where you are, where your quests land you, and the quests worth most
local SHORT_LIST = 5

local function DrawShort(tt, footer)
	local qr, qg, qb = ns:GetQuestColor()
	local q = ns.quests
	local need, needPct, after, afterPct = ns:XPToLevel()
	tt:AddLine(" ")
	Row(tt, L["XP needed"], format("%s  (%s)", ns.Long(need), ns.Pct(needPct)))
	if q.count > 0 then Row(tt, L["After turn-ins"], AfterTurnIns(after, afterPct), qr, qg, qb) end
	local eta, rate = ns:GetETA(), ns:GetRate()
	if eta then
		Row(tt, L["Time to level"], format("%s  (%s)", ns.Time(eta), format(L["%s XP/hr"], ns.Long(rate))))
	end

	tt:AddLine(" ")
	local total = q.count + #q.unknown
	if total == 0 then
		tt:AddLine(#q.skipped > 0 and L["None of your tracked quests are ready to turn in."] or L["Nothing ready to turn in."], 0.62, 0.62, 0.62)
	else
		tt:AddDoubleLine(format("%s (%d)", L["Completed Quests"], total), q.total > 0 and "+" .. ns.Long(q.total) or " ", 1, 0.82, 0, qr, qg, qb)
		local shown = 0
		if ns.db.groupByZone then
			for _, g in ipairs(ns.QuestsByZone(q.list, q.unknown)) do
				if shown >= SHORT_LIST then break end
				Row(tt, format("%s (%d)", g.zone, #g.list), g.xp > 0 and "+" .. ns.Long(g.xp) or L["XP unknown"], qr, qg, qb)
				shown, total = shown + 1, total - #g.list
			end
		else
			for i = 1, min(q.count, SHORT_LIST) do
				QuestRow(tt, q.list[i], q.list[i].title, "+" .. ns.Long(q.list[i].xp), qr, qg, qb)
				shown = shown + 1
			end
			for i = 1, min(#q.unknown, SHORT_LIST - shown) do
				tt:AddDoubleLine(q.unknown[i].title, L["XP unknown"], 1, 1, 1, 0.62, 0.62, 0.62)
				shown = shown + 1
			end
			total = total - shown
		end
		if total > 0 then tt:AddLine(format(L["...and %d more"], total), 0.62, 0.62, 0.62) end
		FadeLine(tt)
	end
	tt:AddLine(" ")
	tt:AddLine(L["Hold Shift for everything"], 0.5, 0.5, 0.5)
	if footer == "compartment" then
		tt:AddLine(L["Click for questing stats, right-click for options"], 0.5, 0.5, 0.5)
	end
end

local function DrawFull(tt, footer)
	local qr, qg, qb = ns:GetQuestColor()
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	local q = ns.quests
	local need, needPct, after, afterPct = ns:XPToLevel()
	Header(tt, L["To Level"])
	Row(tt, L["XP needed"], format("%s  (%s)", ns.Long(need), ns.Pct(needPct)))
	if q.count > 0 then
		Row(tt, L["After turn-ins"], AfterTurnIns(after, afterPct), qr, qg, qb)
	end

	Header(tt, L["Completed Quests"])
	local skipped = q.skipped or {}
	local unknown = q.unknown or {}
	if q.count == 0 and #skipped == 0 and #unknown == 0 then
		tt:AddLine(L["Nothing ready to turn in."], 0.62, 0.62, 0.62)
	else
		local room, shown = 10, 0
		local anyLearned = false
		if ns.db.groupByZone then
			-- under the zone they belong to, biggest zone first: a route for handing them in
			for _, g in ipairs(ns.QuestsByZone(q.list, unknown)) do
				if shown >= room then break end
				local n = #g.list
				local right = format(n == 1 and L["%d quest"] or L["%d quests"], n)
				if g.xp > 0 then right = right .. "  +" .. ns.Long(g.xp) end
				tt:AddDoubleLine(g.zone, right, 1, 0.82, 0, qr, qg, qb)
				for _, e in ipairs(g.list) do
					if shown >= room then break end
					if e.xp > 0 then
						local mark = e.source == "learned" and "*" or ""
						if mark ~= "" then anyLearned = true end
						QuestRow(tt, e, "   " .. e.title, "+" .. ns.Long(e.xp) .. mark, qr, qg, qb)
					else
						tt:AddDoubleLine("   " .. e.title, L["XP unknown"], 1, 1, 1, 0.62, 0.62, 0.62)
					end
					shown = shown + 1
				end
			end
		else
			for i = 1, min(q.count, room) do
				local mark = q.list[i].source == "learned" and "*" or ""
				if mark ~= "" then anyLearned = true end
				QuestRow(tt, q.list[i], q.list[i].title, "+" .. ns.Long(q.list[i].xp) .. mark, qr, qg, qb)
				shown = shown + 1
			end
			for i = 1, min(#unknown, room - shown) do
				tt:AddDoubleLine(unknown[i].title, L["XP unknown"], 1, 1, 1, 0.62, 0.62, 0.62)
				shown = shown + 1
			end
		end
		for i = 1, min(#skipped, room - shown) do
			local xpText = skipped[i].xp > 0 and ("+" .. ns.Long(skipped[i].xp) .. (skipped[i].source == "learned" and "*" or "")) or L["XP unknown"]
			tt:AddDoubleLine(format(L["%s (not tracked)"], skipped[i].title), xpText, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5)
			shown = shown + 1
		end
		local hidden = (q.count + #unknown + #skipped) - shown
		if hidden > 0 then
			tt:AddLine(format(L["...and %d more"], hidden), 0.62, 0.62, 0.62)
		end
		if q.count > 0 then
			local pct = maxXP > 0 and floor(q.total / maxXP * 100) or 0
			tt:AddDoubleLine(format(L["Total (%d%% of level)"], pct), "+" .. ns.Long(q.total), 1, 0.82, 0, qr, qg, qb)
			FadeLine(tt)
		elseif #unknown == 0 then
			tt:AddLine(L["None of your tracked quests are ready to turn in."], 0.62, 0.62, 0.62)
		end
		if anyLearned then
			tt:AddLine(L["* From your own turn-in of this quest, adjusted to your level."], 0.62, 0.62, 0.62, true)
		end
		if #unknown > 0 then
			if ns.gameQuestXP or ns.HasQuestieXP() then
				tt:AddLine(#unknown == 1 and L["No XP found for this quest yet. Hand it in once and Experience Plus will remember it."] or L["No XP found for these quests yet. Hand one in and Experience Plus will remember it."], 0.62, 0.62, 0.62, true)
			else
				tt:AddLine(L["This version of the game doesn't tell addons how much XP a quest gives. Install Questie and Experience Plus will use its quest XP."], 0.62, 0.62, 0.62, true)
			end
		end
		if ns.db.onlyTracked then
			tt:AddLine(L["Only tracked quests are counted."], 0.5, 0.5, 0.5)
		end
	end

	local recent, session, elapsed, gained = ns:GetRates()
	Header(tt, L["Experience Rate"])
	if recent or session then
		if recent then Row(tt, L["XP per hour"], format(L["%s / hr"], ns.Long(recent))) end
		if session then Row(tt, L["This session"], format(L["%s / hr"], ns.Long(session))) end
		local eta, etaQuests = ns:GetETA()
		Row(tt, L["Time to level"], ns.Time(eta))
		if q.count > 0 then
			if etaQuests and etaQuests <= 0 then
				Row(tt, L["After turn-ins"], L["Ready now"], qr, qg, qb)
			else
				Row(tt, L["After turn-ins"], ns.Time(etaQuests))
			end
		end
	else
		tt:AddLine(L["Gathering data - earn some XP."], 0.62, 0.62, 0.62)
	end
	if elapsed then
		Row(tt, L["Session"], format(L["%s  |  %s XP"], ns.Time(elapsed), ns.Long(gained)), 0.8, 0.8, 0.8)
	end
	local st = ns:GetLevelStats()
	if st then
		ns:TickPlayed()
		Row(tt, st.partial and L["This level (so far)"] or L["This level"],
			table.concat({ ns.Time(st.played), ns.Plural(st.kills or 0, "%s kill", "%s kills"), ns.Plural(st.quests or 0, "%s quest", "%s quests") }, "  |  "),
			0.8, 0.8, 0.8)
	end

	Header(tt, L["Kills to Level"])
	local avg, samples, sessionKills = ns:GetKillStats()
	local kills, killsAfter = ns:GetKillsToLevel()
	Row(tt, L["Kills to level"], "~" .. ns.Long(kills))
	if q.count > 0 then
		if killsAfter == 0 then
			Row(tt, L["After turn-ins"], L["None needed"], qr, qg, qb)
		else
			Row(tt, L["After turn-ins"], "~" .. ns.Long(killsAfter))
		end
	end
	local rested = (GetXPExhaustion and GetXPExhaustion()) or 0
	if rested > 0 then
		Row(tt, L["XP per kill"], format("%s  (%s)", ns.Long(avg), format(L["%s rested"], ns.Long(avg * 2))), 0.8, 0.8, 0.8)
	else
		Row(tt, L["XP per kill"], ns.Long(avg), 0.8, 0.8, 0.8)
	end
	if samples == 0 then
		tt:AddLine(L["Estimated for mobs your level until you kill something."], 0.62, 0.62, 0.62, true)
	elseif samples == 1 then
		tt:AddLine(L["Based on your last kill."], 0.62, 0.62, 0.62)
	else
		tt:AddLine(format(L["Average of your last %d kills."], samples), 0.62, 0.62, 0.62)
	end
	if sessionKills > 0 then
		Row(tt, L["Kills this session"], ns.Long(sessionKills), 0.8, 0.8, 0.8)
	end

	tt:AddLine(" ")
	if footer == "compartment" then
		tt:AddLine(L["Click for questing stats, right-click for options"], 0.5, 0.5, 0.5)
	elseif footer == "dominos" then
		tt:AddLine(L["Type /xpp stats for your questing stats, /xpp for options"], 0.5, 0.5, 0.5)
		tt:AddLine(L["/xpp reset starts a fresh session"], 0.5, 0.5, 0.5)
	else
		tt:AddLine(L["Shift-Right-Click to reset the session"], 0.5, 0.5, 0.5)
		tt:AddLine(L["Type /xpp stats for your questing stats, /xpp for options"], 0.5, 0.5, 0.5)
	end
end

-- The tooltip on screen, so pressing or letting go of Shift can redraw it. The bar's own tooltip
-- has the game's lines above ours (and perhaps another addon's below), so those are read off and
-- put back rather than asking the game to draw them again.
local tip = {}

local function ReadLines(tt, from, to)
	local out, name = {}, tt.GetName and tt:GetName()
	if type(name) ~= "string" then return out end
	for i = from, to do
		local l, r = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
		if l then
			local line = { l:GetText() or " ", { l:GetTextColor() } }
			local right = r and r:IsShown() and r:GetText()
			if right and right ~= "" then line[3], line[4] = right, { r:GetTextColor() } end
			line.wrap = l.GetNumLines and l:GetNumLines() > 1
			out[#out + 1] = line
		end
	end
	return out
end

local function WriteLines(tt, lines)
	for _, line in ipairs(lines) do
		local c, rc = line[2], line[4]
		if line[3] then
			tt:AddDoubleLine(line[1], line[3], c[1], c[2], c[3], rc[1], rc[2], rc[3])
		else
			tt:AddLine(line[1], c[1], c[2], c[3], line.wrap)
		end
	end
end

local function Draw()
	local tt = tip.tt
	DrawTitle(tt, tip.needTitle, tip.footer)
	if ns.db.fullTooltip or IsShiftKeyDown() then DrawFull(tt, tip.footer) else DrawShort(tt, tip.footer) end
	tip.last = tt:NumLines()
	tt:Show()
end

-- needTitle: nothing is in the tooltip yet, so start it with your level and XP.
-- footer: "bar" (default), "compartment" for the addons button and data broker displays (which
-- can be clicked), or "dominos" for Dominos' experience bar (its own tooltip already shows your
-- XP, and a click there switches what the bar shows, so Shift-Right-Click isn't offered)
function ns:FillTooltip(tt, needTitle, footer)
	tip.tt, tip.needTitle, tip.footer = tt, needTitle, footer
	tip.owner = tt.GetOwner and tt:GetOwner()
	tip.before = needTitle and {} or ReadLines(tt, 1, tt:NumLines())
	Draw()
end

function ns:RedrawTooltip()
	local tt = tip.tt
	if not (tt and tt:IsShown() and tip.owner and tt:GetOwner() == tip.owner) then
		tip.tt = nil
		return
	end
	local after = ReadLines(tt, tip.last + 1, tt:NumLines())
	tt:ClearLines()
	WriteLines(tt, tip.before)
	Draw()
	if #after > 0 then WriteLines(tt, after); tt:Show() end
end

local shift = CreateFrame("Frame")
shift:RegisterEvent("MODIFIER_STATE_CHANGED")
shift:SetScript("OnEvent", function(_, _, key)
	if tip.tt and ns.db and not ns.db.fullTooltip and (key == "LSHIFT" or key == "RSHIFT") then pcall(ns.RedrawTooltip, ns) end
end)

---------------------------------------------------------------------------
-- Overlay (one per experience bar we find)
---------------------------------------------------------------------------
local Overlay = {}
Overlay.__index = Overlay

-- opts (optional): noHooks = leave the host's mouse scripts alone (the caller does the tooltip),
-- active = function returning false while the bar shows something other than XP
function ns:CreateOverlay(host, sb, modern, opts)
	opts = opts or {}
	local o = setmetatable({ host = host, sb = sb, modern = modern, active = opts.active }, Overlay)

	-- The segment sits on the statusbar itself, one sublevel above the XP fill. It comes in two
	-- parts: "ov" covers the stretch that overlaps rested XP (so rested stays readable), "seg" the rest.
	o.ov = sb:CreateTexture(nil, "BORDER", nil, 3)
	o.ov:SetTexture(BAR_TEX)
	o.ov:SetAlpha(0.92)

	o.seg = sb:CreateTexture(nil, "BORDER", nil, 3)
	o.seg:SetTexture(BAR_TEX)
	o.seg:SetAlpha(0.92)

	-- faint sheen across the top half of the whole segment
	o.sheen = sb:CreateTexture(nil, "BORDER", nil, 4)
	o.sheen:SetColorTexture(1, 1, 1, 1)
	if o.sheen.SetGradient and CreateColor then
		o.sheen:SetGradient("VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.22))
	else
		o.sheen:SetAlpha(0.1)
	end

	local function Glow(anchor)
		local t = sb:CreateTexture(nil, "BORDER", nil, 5)
		t:SetTexture(BAR_TEX)
		t:SetBlendMode("ADD")
		t:SetAllPoints(anchor)
		t:SetAlpha(0)
		local ag = t:CreateAnimationGroup()
		ag:SetLooping("BOUNCE")
		local a = ag:CreateAnimation("Alpha")
		a:SetFromAlpha(0)
		a:SetSmoothing("IN_OUT")
		return t, ag, a
	end
	local g1, ag1, a1 = Glow(o.seg)
	local g2, ag2, a2 = Glow(o.ov)
	o.glow, o.ovGlow = g1, g2
	o.pulses = { { ag1, a1 }, { ag2, a2 } }

	o.edge = sb:CreateTexture(nil, "BORDER", nil, 6)
	o.edge:SetColorTexture(0, 0, 0, 0.55)
	o.edge:SetWidth(1)

	o.spark = sb:CreateTexture(nil, "OVERLAY", nil, 2)
	o.spark:SetTexture(SPARK_TEX)
	o.spark:SetBlendMode("ADD")

	if not opts.noHooks and not hooked[host] then
		hooked[host] = true
		host:HookScript("OnEnter", function(self)
			local tt = GameTooltip
			local needTitle = not tt:IsShown()
			if needTitle then
				if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(tt, UIParent)
				else tt:SetOwner(self, "ANCHOR_TOP") end
			end
			if not ns:IsCapped() then ns:FillTooltip(tt, needTitle) end
		end)
		host:HookScript("OnLeave", function()
			GameTooltip:Hide()
		end)
		host:HookScript("OnMouseUp", function(_, button)
			if button == "RightButton" and IsShiftKeyDown() then ns:ResetSession() end
		end)
		host:HookScript("OnShow", function() o:Refresh() end)
	end
	sb:HookScript("OnSizeChanged", function() o:Refresh() end)

	overlays[#overlays + 1] = o
	o:Refresh()
	return o
end

function Overlay:StopPulse()
	for _, p in ipairs(self.pulses) do
		if p[1]:IsPlaying() then p[1]:Stop() end
	end
end

function Overlay:HideSegment()
	self.seg:Hide(); self.ov:Hide(); self.sheen:Hide(); self.glow:Hide(); self.ovGlow:Hide()
	self.edge:Hide(); self.spark:Hide()
	self:StopPulse()
	self.ready = nil
end

function Overlay:SetPulse(ready)
	if not ns.db.pulse then
		self:StopPulse()
		return
	end
	if self.ready ~= ready or not self.pulses[1][1]:IsPlaying() then
		-- quicker, brighter breathing once the turn-ins would ding you
		for _, p in ipairs(self.pulses) do
			p[1]:Stop()
			p[2]:SetDuration(ready and 0.7 or 1.6)
			p[2]:SetToAlpha(ready and 0.7 or 0.35)
			p[1]:Play()
		end
	end
	self.ready = ready
end

function Overlay:ApplyColor()
	local r, g, b = ns:GetQuestColor()
	local rr, rg, rb = ns:GetRestedColor()
	if self.r == r and self.g == g and self.b == b and self.rr == rr and self.rg == rg and self.rb == rb then return end
	self.r, self.g, self.b, self.rr, self.rg, self.rb = r, g, b, rr, rg, rb
	self.seg:SetVertexColor(r, g, b)
	self.glow:SetVertexColor(r, g, b)
	self.ov:SetVertexColor(rr, rg, rb)
	self.ovGlow:SetVertexColor(rr, rg, rb)
	-- spark is the quest hue, lifted halfway to white
	self.spark:SetVertexColor(r + (1 - r) * 0.5, g + (1 - g) * 0.5, b + (1 - b) * 0.5)
end

local function Place(tex, sb, x, w)
	tex:ClearAllPoints()
	tex:SetPoint("TOPLEFT", sb, "TOPLEFT", x, 0)
	tex:SetPoint("BOTTOMLEFT", sb, "BOTTOMLEFT", x, 0)
	tex:SetWidth(w)
end

function Overlay:Refresh()
	local db, sb = ns.db, self.sb
	if not db then return end
	self:ApplyColor()
	local width = sb:GetWidth()
	local cur, maxXP = UnitXP("player"), UnitXPMax("player")
	local capped = ns:IsCapped()
	local q = ns.quests.total

	if capped or not db.showQuestXP or q <= 0 or width <= 0 or maxXP <= 0
		or (self.active and not self.active()) then
		self:HideSegment()
		return
	end

	local questEnd = min(cur + q, maxXP)
	local ready = cur + q >= maxXP
	local x = width * cur / maxXP
	local segW = max(width * (questEnd - cur) / maxXP, 1)

	-- how much of the segment sits over rested XP
	local ovW = 0
	if db.restedOverlap then
		local exh = (GetXPExhaustion and GetXPExhaustion()) or 0
		if exh > 0 then
			ovW = width * (min(questEnd, cur + exh) - cur) / maxXP
			if ovW < 1 then ovW = 0 end
		end
	end

	if ovW > 0 then
		Place(self.ov, sb, x, ovW)
		self.ov:Show(); self.ovGlow:Show()
	else
		self.ov:Hide(); self.ovGlow:Hide()
	end

	local restW = segW - ovW
	if restW >= 1 then
		Place(self.seg, sb, x + ovW, restW)
		self.seg:Show(); self.glow:Show()
	else
		self.seg:Hide(); self.glow:Hide()
	end

	local h = sb:GetHeight()
	self.sheen:ClearAllPoints()
	self.sheen:SetPoint("TOPLEFT", sb, "TOPLEFT", x, 0)
	self.sheen:SetSize(segW, max(h / 2, 1))
	self.sheen:Show()

	self.edge:ClearAllPoints()
	self.edge:SetPoint("TOP", sb, "TOPLEFT", x, 0)
	self.edge:SetPoint("BOTTOM", sb, "BOTTOMLEFT", x, 0)
	self.edge:SetShown(cur > 0)

	if ready then
		self.spark:Hide()
	else
		self.spark:SetSize(max(h * 1.1, 10), h * 2.4)
		self.spark:ClearAllPoints()
		self.spark:SetPoint("CENTER", sb, "LEFT", x + segW, 0)
		self.spark:Show()
	end
	self:SetPulse(ready)
end

---------------------------------------------------------------------------
-- Standalone bar (for UIs that hide or replace Blizzard's experience bar)
---------------------------------------------------------------------------
local function SavePosition(frame)
	local point, _, relPoint, x, y = frame:GetPoint(1)
	ns.db.pos = { point, relPoint, x, y }
end

function ns:CreateStandalone()
	if self.standaloneBar then return self.standaloneBar end
	local db = self.db

	local f = CreateFrame("Frame", "ExperiencePlusBar", UIParent, "BackdropTemplate")
	f:SetSize(db.width, 20)
	f:SetFrameStrata("LOW")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	f:SetBackdropColor(0, 0, 0, 0.8)
	f:SetBackdropBorderColor(0.65, 0.65, 0.65, 1)

	local sb = CreateFrame("StatusBar", nil, f)
	sb:SetPoint("TOPLEFT", 4, -4)
	sb:SetPoint("BOTTOMRIGHT", -4, 4)
	sb:SetStatusBarTexture(BAR_TEX)
	sb:GetStatusBarTexture():SetDrawLayer("BORDER", 0)
	f.sb = sb

	local bg = sb:CreateTexture(nil, "BACKGROUND", nil, 0)
	bg:SetAllPoints()
	bg:SetColorTexture(0.04, 0.04, 0.06, 0.9)

	-- rested prediction, drawn under the fill like Blizzard's
	f.rested = sb:CreateTexture(nil, "BACKGROUND", nil, 2)
	f.rested:SetTexture(BAR_TEX)
	f.rested:SetVertexColor(0.0, 0.39, 0.88, 0.45)
	f.rested:SetPoint("TOPLEFT")
	f.rested:SetPoint("BOTTOMLEFT")

	-- the old 20-bubble dividers
	f.ticks = {}
	for i = 1, 19 do
		local t = sb:CreateTexture(nil, "OVERLAY", nil, 1)
		t:SetColorTexture(0, 0, 0, 0.5)
		t:SetWidth(1)
		f.ticks[i] = t
	end
	local function LayoutTicks()
		local w = sb:GetWidth()
		for i, t in ipairs(f.ticks) do
			t:ClearAllPoints()
			t:SetPoint("TOP", sb, "TOPLEFT", floor(w * i / 20), 0)
			t:SetPoint("BOTTOM", sb, "BOTTOMLEFT", floor(w * i / 20), 0)
		end
	end
	sb:HookScript("OnSizeChanged", LayoutTicks)
	LayoutTicks()

	f:SetScript("OnDragStart", function(self)
		if not ns.db.locked or IsAltKeyDown() then self:StartMoving() end
	end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition(self)
	end)

	function f:Update()
		local cur, maxXP = UnitXP("player"), UnitXPMax("player")
		if maxXP <= 0 then maxXP = 1 end
		sb:SetMinMaxValues(0, maxXP)
		sb:SetValue(cur)
		local restState = GetRestState and GetRestState()
		sb:SetStatusBarColor(ns:GetColor(restState == 1 and "restedXPColor" or "xpColor"))
		local rr, rg, rb = ns:GetColor("restedXPColor")
		self.rested:SetVertexColor(rr, rg, rb, RESTED_ALPHA)
		local exh = GetXPExhaustion and GetXPExhaustion() or 0
		if exh > 0 then
			self.rested:SetWidth(max(sb:GetWidth() * min(cur + exh, maxXP) / maxXP, 1))
			self.rested:Show()
		else
			self.rested:Hide()
		end
	end

	sb:HookScript("OnSizeChanged", function() f:Update() end)

	self:PositionStandalone()
	self.standaloneBar = f
	self.standaloneOverlay = self:CreateOverlay(f, sb, false)
	pcall(self.AttachStandaloneBarText, self, f)
	return f
end

function ns:PositionStandalone()
	local f = self.standaloneBar or _G.ExperiencePlusBar
	if not f then return end
	f:ClearAllPoints()
	local p = self.db.pos
	if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 180) end
	f:SetWidth(self.db.width)
end

---------------------------------------------------------------------------
-- Finding Blizzard's bar
---------------------------------------------------------------------------
-- Bartender4 hides Blizzard's bars and builds its own from the same Blizzard templates, in
-- containers named BT4StatusTrackingBarContainer1, 2 and so on. They work the same way, so
-- they're simply added to the list when Bartender is there.
local function ContainerNames()
	local names = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }
	for i = 1, 10 do
		local name = "BT4StatusTrackingBarContainer" .. i
		if not _G[name] then break end
		names[#names + 1] = name
	end
	return names
end
ns.ContainerNames = ContainerNames

local function FindBlizzardBars()
	local found = {}
	local expIndex = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum and StatusTrackingBarInfo.BarsEnum.Experience
	for _, name in ipairs(ContainerNames()) do
		local container = _G[name]
		if container and container.bars then
			for index, bar in pairs(container.bars) do
				if (bar.isExpBar or index == expIndex) and bar.StatusBar then
					found[#found + 1] = { host = bar, sb = bar.StatusBar, modern = true }
				end
			end
		end
	end
	-- older (1.x / Classic-style) layouts
	if #found == 0 and _G.MainMenuExpBar then
		found[1] = { host = _G.MainMenuExpBar, sb = _G.MainMenuExpBar, modern = false }
	end
	return found
end

---------------------------------------------------------------------------
-- Recolouring Blizzard's bar
-- Nothing here touches Blizzard's art until the player changes a colour away from its default.
-- Same rule as Blizzard: while you're rested the whole fill uses the rested colour (Blizzard's
-- blue), otherwise the XP colour (Blizzard's purple). The rested stretch past your XP uses the
-- rested colour, see-through. Colours left at their defaults keep Blizzard's own art.
---------------------------------------------------------------------------
-- Blizzard draws its rested stretch underneath the bar's dark background, so a recoloured one
-- would come out faint. A custom rested colour gets its own texture on the bar instead, just
-- above the background and under the XP fill, and Blizzard's is hidden while it's in use.

local function IsRestedNow()
	return GetRestState and GetRestState() == 1
end

local function FillKey()
	return IsRestedNow() and "restedXPColor" or "xpColor"
end


local function ApplyRested(c, blizzRested)
	local sb = c.sb
	if ns:IsCustomColor("restedXPColor") then
		if not c.restTex then
			c.restTex = sb:CreateTexture(nil, "BACKGROUND", nil, 2)
			c.restTex:SetTexture(BAR_TEX)
			c.restTex:SetPoint("TOPLEFT", sb, "TOPLEFT")
			c.restTex:SetPoint("BOTTOMLEFT", sb, "BOTTOMLEFT")
		end
		if blizzRested then blizzRested:SetAlpha(0) end
		c.restedCustom = true

		local cur, maxXP = UnitXP("player"), UnitXPMax("player")
		local exh = (GetXPExhaustion and GetXPExhaustion()) or 0
		local width = sb:GetWidth()
		if exh > 0 and maxXP > 0 and width > 0 and not ns:IsCapped() then
			local r, g, b = ns:GetColor("restedXPColor")
			c.restTex:SetVertexColor(r, g, b, RESTED_ALPHA)
			c.restTex:SetWidth(max(width * min(cur + exh, maxXP) / maxXP, 1))
			c.restTex:Show()
		else
			c.restTex:Hide()
		end
	elseif c.restedCustom then
		c.restedCustom = false
		if c.restTex then c.restTex:Hide() end
		if blizzRested then blizzRested:SetAlpha(1) end
	end
end

-- Modern (Dragonflight-style) status tracking bar.
-- Blizzard's fill is cut from a larger atlas sheet, so swapping its texture leaves the old
-- cut-out coordinates behind and the fill comes out striped. Instead Blizzard's fill is left
-- in place but made invisible, and a clean fill of our own sits exactly on top of it.
local function ApplyModern(c)
	local sb, host = c.sb, c.host
	local key = FillKey()
	local barTex = sb:GetStatusBarTexture()

	if ns:IsCustomColor(key) and barTex then
		if not c.fillTex then
			c.fillTex = sb:CreateTexture(nil, "BORDER", nil, 1)
			c.fillTex:SetTexture(BAR_TEX)
		end
		c.fillTex:ClearAllPoints()
		c.fillTex:SetAllPoints(barTex)
		c.fillTex:SetVertexColor(ns:GetColor(key))
		c.fillTex:Show()
		barTex:SetAlpha(0)
		c.fillCustom = true
	elseif c.fillCustom then
		c.fillCustom = false
		if c.fillTex then c.fillTex:Hide() end
		if barTex then barTex:SetAlpha(1) end
	end

	ApplyRested(c, host.ExhaustionLevelFillBar)
end

-- Classic-style MainMenuExpBar: Blizzard colours it with SetStatusBarColor / SetVertexColor,
-- so remember what Blizzard asked for and put it back when a colour returns to default.
local function ApplyClassic(c)
	local sb = c.sb
	local key = FillKey()

	c.busy = true
	if ns:IsCustomColor(key) then
		sb:SetStatusBarColor(ns:GetColor(key))
		c.fillCustom = true
	elseif c.fillCustom then
		c.fillCustom = false
		if c.blizzFill then sb:SetStatusBarColor(unpack(c.blizzFill)) end
	end

	c.busy = false
	ApplyRested(c, c.pred)
end

local function HookBarColors(c)
	if c.modern then
		-- Blizzard swaps the fill art whenever you become rested or stop being rested.
		hooksecurefunc(c.sb, "SetStatusBarTexture", function()
			if ns.db then ApplyModern(c) end
		end)
	else
		c.blizzFill = { c.sb:GetStatusBarColor() }
		hooksecurefunc(c.sb, "SetStatusBarColor", function(_, ...)
			if c.busy or not ns.db then return end
			c.blizzFill = { ... }
			c.fillCustom = false
			ApplyClassic(c)
		end)
		c.pred = _G.ExhaustionLevelFillBar
	end
	c.sb:HookScript("OnSizeChanged", function()
		if ns.db then ApplyRested(c, c.modern and c.host.ExhaustionLevelFillBar or c.pred) end
	end)
end

local attached, blizzBars = {}, {}
function ns:AttachBlizzard()
	local list = FindBlizzardBars()
	for _, c in ipairs(list) do
		if not attached[c.sb] then
			attached[c.sb] = true
			self:CreateOverlay(c.host, c.sb, c.modern)
			pcall(self.AttachBlizzardBarText, self, c)
			local ok = pcall(HookBarColors, c)
			if ok then blizzBars[#blizzBars + 1] = c end
		end
	end
	self.foundBlizzard = #list > 0
	if _G.BT4StatusTrackingBarContainer1 then self.bartenderAttached = true end
end

-- Bartender4 has its own "Show Completed Quest XP" (off by default). With both on, the XP shows
-- twice, so say so once.
function ns:CheckBartenderQuestXP()
	if not self.bartenderAttached or self.db.bartenderTipShown then return end
	local ok, on = pcall(function()
		local bt = LibStub and LibStub("AceAddon-3.0", true) and LibStub("AceAddon-3.0"):GetAddon("Bartender4", true)
		local mod = bt and bt:GetModule("StatusTrackingBar", true)
		return mod and mod.db and mod.db.profile and mod.db.profile.questXP
	end)
	if ok and on then
		self.db.bartenderTipShown = true
		self:Print(L["Bartender's own |cffffffffShow Completed Quest XP|r is on as well, so your quest XP shows twice. You can turn it off under Bartender's Status Tracking Bar options."])
	end
end

function ns:ApplyBarColors()
	for _, c in ipairs(blizzBars) do
		pcall(c.modern and ApplyModern or ApplyClassic, c)
	end
end

function ns:BlizzardBarVisible()
	for sb in pairs(attached) do
		if sb:IsVisible() then return true end
	end
	return false
end

function ns:UpdateStandaloneVisibility()
	local want = self.db.standalone or not self.foundBlizzard
	if want then
		local f = self:CreateStandalone()
		f:SetShown(not self:IsCapped())
		f:Update()
	elseif self.standaloneBar then
		self.standaloneBar:Hide()
	end
end

---------------------------------------------------------------------------
-- Dominos
-- Dominos Progress hides Blizzard's experience bar and draws its own, DominosFrameexp, out of
-- a row of small status bars (one per segment). When that bar exists the quest segment and the
-- tooltip go on it as well. Nothing here runs without it, so everyone else is unaffected.
-- The segment sits on its own frame over Dominos' fill and under its border and text. Dominos'
-- own XP and rested colours, segments and spacing are left to Dominos' settings.
---------------------------------------------------------------------------
local function DominosXPBar()
	local bar = _G.DominosFrameexp
	if type(bar) == "table" and bar.segments and bar.overlay and bar.GetDesiredWidth then return bar end
end

local function DominosShowsXP(bar)
	local mode = bar.appliedMode or (bar.GetMode and bar:GetMode())
	return mode == "xp" and bar:IsVisible()
end

function ns:AttachDominos()
	if self.dominos then return true end
	local bar = DominosXPBar()
	if not bar then return false end

	local layer = CreateFrame("Frame", nil, bar)

	-- just above the fill (each segment's value bar); Dominos keeps its border and text higher still
	local function SetLevel()
		local top = bar:GetFrameLevel() + 2
		for _, segment in ipairs(bar.segments) do
			local v = segment.value
			if v and v:GetFrameLevel() > top then top = v:GetFrameLevel() end
		end
		layer:SetFrameLevel(top + 1)
	end

	-- covers the fill: from the first segment's left edge across the bar's set width
	local function Layout()
		SetLevel()
		local padW = (bar.GetPadding and bar:GetPadding()) or 0
		local w, h = bar:GetDesiredWidth() or 0, bar:GetDesiredHeight() or 0
		layer:ClearAllPoints()
		layer:SetPoint("LEFT", bar, "LEFT", padW, 0)
		layer:SetSize(max(w, 1), max(h, 1))
	end
	pcall(Layout)
	if type(bar.Layout) == "function" then hooksecurefunc(bar, "Layout", function() pcall(Layout) end) end

	local o = self:CreateOverlay(bar.overlay, layer, true, {
		noHooks = true,
		active = function() return DominosShowsXP(bar) end,
	})
	-- clicking Dominos' bar switches what it shows
	if type(bar.ApplyMode) == "function" then hooksecurefunc(bar, "ApplyMode", function() o:Refresh() end) end
	bar:HookScript("OnShow", function() o:Refresh() end)

	-- Dominos' own tooltip gets our section added; with its tooltip turned off we show ours
	if type(bar.ShowTooltip) == "function" then
		hooksecurefunc(bar, "ShowTooltip", function()
			if bar.appliedMode == "xp" and not ns:IsCapped() then ns:FillTooltip(GameTooltip, false, "dominos") end
		end)
	end
	bar.overlay:HookScript("OnEnter", function(btn)
		if bar.ShowingTooltip and bar:ShowingTooltip() then return end
		if bar.appliedMode ~= "xp" or ns:IsCapped() then return end
		local anchor = bar.GetTooltipAnchor and bar:GetTooltipAnchor() or "ANCHOR_TOP"
		GameTooltip:SetOwner(btn, anchor)
		ns:FillTooltip(GameTooltip, true, "dominos")
	end)
	bar.overlay:HookScript("OnLeave", function(btn)
		if GameTooltip:IsOwned(btn) then GameTooltip:Hide() end
	end)

	self.dominos = { bar = bar, overlay = o }
	return true
end

function ns:DominosBarVisible()
	return self.dominos ~= nil and self.dominos.bar:IsVisible()
end

---------------------------------------------------------------------------
-- Bar dividers
-- Forever (and other modern layouts) draws the 19 lines that split the bar into 20 segments as
-- separate little frames on the bar's container, rebuilt whenever the layout changes (gamepad
-- mode, for one). Hiding them only fades those frames out; Blizzard's code is left alone.
-- Older layouts use the MainMenuXPBarDiv textures instead.
---------------------------------------------------------------------------
local hookedContainers = {}

local function DividerAlpha()
	return (ns.db and ns.db.hideDividers) and 0 or 1
end

local function ApplyContainerDividers(container)
	local pool = container.HorizontalDividersPool
	if not (pool and pool.EnumerateActive) then return end
	local a = DividerAlpha()
	for divider in pool:EnumerateActive() do divider:SetAlpha(a) end
end

function ns:ApplyDividers()
	for _, name in ipairs(ContainerNames()) do
		local container = _G[name]
		if container and container.dividers then
			-- Bartender's containers keep their dividers in a plain list
			local a = DividerAlpha()
			for _, divider in ipairs(container.dividers) do divider:SetAlpha(a) end
		elseif container then
			if not hookedContainers[container] and type(container.UpdateDividers) == "function" then
				hookedContainers[container] = true
				hooksecurefunc(container, "UpdateDividers", function(c) pcall(ApplyContainerDividers, c) end)
			end
			pcall(ApplyContainerDividers, container)
		end
	end
	local a = DividerAlpha()
	for i = 1, 19 do
		local t = _G["MainMenuXPBarDiv" .. i]
		if t then t:SetAlpha(a) end
	end
	local f = self.standaloneBar
	if f and f.ticks then
		for _, t in ipairs(f.ticks) do t:SetShown(a > 0) end
	end
end

function ns:RefreshAll()
	self:ApplyBarColors()
	self:ApplyDividers()
	if self.standaloneBar and self.standaloneBar:IsShown() then self.standaloneBar:Update() end
	for _, o in ipairs(overlays) do o:Refresh() end
end

function ns:OnLogin()
	self.loggedIn = true
	self:AttachBlizzard()
	self:AttachDominos()
	self:UpdateStandaloneVisibility()
	self:ApplyDividers()
	-- in case Dominos sets up its bars after us
	if not self.dominos then
		C_Timer.After(1, function() if ns:AttachDominos() then ns:RefreshAll() end end)
	end

	-- If a UI replacement hid Blizzard's bar, point people at the standalone one once.
	C_Timer.After(4, function()
		if not ns.db.standalone and ns.foundBlizzard and not ns:IsCapped()
			and not ns:BlizzardBarVisible() and not ns:DominosBarVisible() and not ns.db.hintShown then
			ns.db.hintShown = true
			ns:Print(L["Your experience bar looks hidden (another UI addon?). Type |cffffffff/xpp standalone|r for Experience Plus's own bar."])
		end
		ns:CheckBartenderQuestXP()
	end)
end

ns:OnUpdateAll(function()
	if not ns.loggedIn then return end
	if not ns.dominos and _G.DominosFrameexp then ns:AttachDominos() end
	if not ns.bartenderAttached and _G.BT4StatusTrackingBarContainer1 then
		ns:AttachBlizzard(); ns:UpdateStandaloneVisibility(); ns:ApplyDividers()
	end
	ns:UpdateStandaloneVisibility()
	ns:RefreshAll()
end)
