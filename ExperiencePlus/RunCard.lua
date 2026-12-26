-- ExperiencePlus: the dungeon run card
-- A card that slides in when you leave a dungeon: the dungeon's name, the XP you got counting
-- up, a little XP bar showing where you went in and where you came out, your time, XP/hr,
-- kills, quests and deaths, and how the run stacks up against the rest of your session and
-- your best run there. Drag it to move it, Esc or the X to close it. It fades by itself after
-- half a minute unless the mouse is on it. /xpp dungeon shows your last run again.
-- Built only from textures and fonts every supported client has.

local ADDON, ns = ...
local L = ns.L
local format, floor, min, max = string.format, math.floor, math.min, math.max

local WIDTH, BAR_W, BAR_H = 400, 340, 12
local COUNT_TIME = 1.4 -- seconds the XP counts up for
local HOLD = 30        -- seconds before it fades on its own
local WHITE = "Interface\\Buttons\\WHITE8x8"

local card

local function Decimal(n)
	return (format("%.1f", n):gsub("%.", DECIMAL_SEPERATOR or "."))
end

local function Pct(xp, maxXP)
	if not maxXP or maxXP <= 0 then return "" end
	return ns.Pct(xp / maxXP * 100)
end

local function SavePosition(f)
	local cx, cy = f:GetCenter()
	local ux, uy = UIParent:GetCenter()
	if not (cx and ux) then return end
	local scale = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
	ns.db.runCardPos = { x = cx * scale - ux, y = cy * scale - uy }
end

local function Place(f)
	f:ClearAllPoints()
	local p = ns.db.runCardPos
	if p and p.x and p.y then
		f:SetPoint("CENTER", UIParent, "CENTER", p.x, p.y)
	else
		f:SetPoint("TOP", UIParent, "TOP", 0, -150)
	end
end

local function Stat(f, i, label)
	local colW = BAR_W / 5
	local x = (WIDTH - BAR_W) / 2 + (i - 0.5) * colW
	local value = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	value:SetPoint("TOP", f, "TOPLEFT", x, -154)
	value:SetWidth(colW)
	value:SetWordWrap(false)
	local name = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	name:SetPoint("TOP", value, "BOTTOM", 0, -3)
	name:SetWidth(colW)
	name:SetWordWrap(false)
	name:SetText(label)
	return value
end

local function Build()
	local f = CreateFrame("Frame", "ExperiencePlusRunCard", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
	f:SetSize(WIDTH, 230)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		SavePosition(self)
	end)
	if f.SetBackdrop then
		f:SetBackdrop({
			bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
			edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
		})
		f:SetBackdropColor(0.04, 0.04, 0.06, 0.94)
		f:SetBackdropBorderColor(1, 0.82, 0.2, 0.9)
	end
	f:Hide()

	-- a warm glow across the top
	local glow = f:CreateTexture(nil, "BORDER")
	glow:SetTexture(WHITE)
	glow:SetPoint("TOPLEFT", 4, -4)
	glow:SetPoint("TOPRIGHT", -4, -4)
	glow:SetHeight(80)
	if not (CreateColor and pcall(glow.SetGradient, glow, "VERTICAL", CreateColor(1, 0.7, 0.1, 0), CreateColor(1, 0.7, 0.1, 0.2))) then
		glow:SetColorTexture(1, 0.7, 0.1, 0.07)
	end

	f.kicker = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	f.kicker:SetPoint("TOP", 0, -16)
	f.kicker:SetTextColor(0.85, 0.75, 0.5)

	f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
	f.name:SetPoint("TOP", f.kicker, "BOTTOM", 0, -4)
	f.name:SetWidth(WIDTH - 40)
	f.name:SetWordWrap(false)

	f.xp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	local font = GameFontNormal and GameFontNormal:GetFont()
	if font then f.xp:SetFont(font, 30, "OUTLINE") end
	f.xp:SetPoint("TOP", f.name, "BOTTOM", 0, -8)
	f.xp:SetTextColor(1, 1, 1)

	-- the little XP bar: where you went in (dim) and what the run added (bright)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetSize(BAR_W, BAR_H)
	bar:SetPoint("TOP", 0, -108)
	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)
	local edge = bar:CreateTexture(nil, "BORDER")
	edge:SetPoint("TOPLEFT", -1, 1)
	edge:SetPoint("BOTTOMRIGHT", 1, -1)
	edge:SetColorTexture(0.35, 0.3, 0.2, 0.9)
	bg:SetDrawLayer("BORDER", 1)
	f.before = bar:CreateTexture(nil, "ARTWORK")
	f.before:SetPoint("TOPLEFT")
	f.before:SetPoint("BOTTOMLEFT")
	f.before:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.gain = bar:CreateTexture(nil, "ARTWORK", nil, 1)
	f.gain:SetPoint("TOPLEFT", f.before, "TOPRIGHT")
	f.gain:SetPoint("BOTTOMLEFT", f.before, "BOTTOMRIGHT")
	f.gain:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
	f.spark = bar:CreateTexture(nil, "OVERLAY")
	f.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
	f.spark:SetBlendMode("ADD")
	f.spark:SetSize(16, BAR_H * 2.6)
	f.spark:SetPoint("CENTER", f.gain, "RIGHT", 0, 0)
	f.bar = bar

	f.from = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.from:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -4)
	f.to = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.to:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -4)

	f.time   = Stat(f, 1, L["Time"])
	f.rate   = Stat(f, 2, L["XP/hr"])
	f.kills  = Stat(f, 3, L["Kills"])
	f.quests = Stat(f, 4, L["Quests"])
	f.deaths = Stat(f, 5, L["Deaths"])

	f.note = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	f.note:SetPoint("TOP", 0, -200)
	f.note:SetWidth(WIDTH - 40)
	f.note:SetSpacing(3)

	local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", -2, -2)

	-- fade in and out
	f.fadeIn = f:CreateAnimationGroup()
	local a = f.fadeIn:CreateAnimation("Alpha")
	a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.35)
	f.fadeIn:SetScript("OnPlay", function() f:SetAlpha(0) end)
	f.fadeIn:SetScript("OnFinished", function() f:SetAlpha(1) end)
	f.fadeOut = f:CreateAnimationGroup()
	local b = f.fadeOut:CreateAnimation("Alpha")
	b:SetFromAlpha(1); b:SetToAlpha(0); b:SetDuration(0.8)
	f.fadeOut:SetScript("OnFinished", function() f:Hide(); f:SetAlpha(1) end)

	f:SetScript("OnHide", function(self)
		self:SetScript("OnUpdate", nil)
		self.fadeOut:Stop()
	end)

	if UISpecialFrames then table.insert(UISpecialFrames, "ExperiencePlusRunCard") end
	Place(f)
	return f
end

-- p: 0..1 through the count-up
local function Draw(f, s, p)
	local e = 1 - (1 - p) ^ 3 -- ease out
	f.xp:SetText(format(L["+%s XP"], ns.Long(s.xp * e)))
	local leveled = s.endLevel and s.startLevel and s.endLevel > s.startLevel
	local beforeFrac = (not leveled and s.startMax and s.startMax > 0) and s.startXP / s.startMax or 0
	local afterFrac = (s.endMax and s.endMax > 0) and s.endXP / s.endMax or 0
	if not leveled then afterFrac = max(afterFrac, beforeFrac) end
	local beforeW = max(BAR_W * beforeFrac, 0.001)
	f.before:SetWidth(beforeW)
	f.before:SetShown(beforeFrac > 0)
	local gainW = (BAR_W * afterFrac - (beforeFrac > 0 and beforeW or 0)) * e
	f.gain:SetWidth(max(gainW, 0.001))
	f.spark:SetShown(p < 1 or gainW > 2)
	f.spark:SetAlpha(p < 1 and 1 or 0.5)
end

function ns:ShowRunCard(s)
	if not s then return end
	card = card or Build()
	local f = card
	f.fadeIn:Stop(); f.fadeOut:Stop()

	f.kicker:SetText(s.runs and s.runs > 1 and (L["Run complete"] .. "   |cff999999" .. format(L["run %d"], s.runs) .. "|r") or L["Run complete"])
	f.name:SetText(s.name)

	local xr, xg, xb = self:GetColor("xpColor")
	f.before:SetVertexColor(xr * 0.6, xg * 0.6, xb * 0.6, 0.9)
	local qr, qg, qb = self:GetQuestColor()
	f.gain:SetVertexColor(qr, qg, qb, 1)
	f.spark:SetVertexColor(qr, qg, qb)

	local leveled = s.endLevel and s.startLevel and s.endLevel > s.startLevel
	f.from:SetText(format(L["Level %d"], s.startLevel or s.endLevel or 0) .. "  |cffaaaaaa" .. Pct(s.startXP, s.startMax) .. "|r")
	if leveled then
		f.to:SetText("|cff40ff40" .. format(L["Level %d!"], s.endLevel) .. "|r  |cffaaaaaa" .. Pct(s.endXP, s.endMax) .. "|r")
	else
		f.to:SetText("|cffaaaaaa" .. Pct(s.endXP, s.endMax) .. "|r")
	end

	f.time:SetText(ns.Time(s.took))
	f.rate:SetText(ns.Short(s.rate))
	f.kills:SetText(ns.Long(s.kills or 0))
	f.quests:SetText(ns.Long(s.quests or 0))
	f.deaths:SetText((s.deaths or 0) == 0 and "|cff40ff400|r" or ns.Long(s.deaths))

	local lines = {}
	if (s.waitingXP or 0) > 0 then
		lines[#lines + 1] = format("|cff%02x%02x%02x%s|r", floor(qr * 255), floor(qg * 255), floor(qb * 255), ns.WaitingText(s))
	end
	if s.best then
		lines[#lines + 1] = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:14:14:0:0|t |cffffd100" .. L["New best XP/hr for this dungeon"] .. "|r"
	end
	if s.pace then
		if s.pace >= 1.1 then
			lines[#lines + 1] = "|cff40ff40" .. format(L["%sx faster than the rest of your session"], Decimal(s.pace)) .. "|r"
		elseif s.pace <= 0.9 then
			lines[#lines + 1] = "|cffff9a5a" .. format(L["%s slower than the rest of your session"], ns.Pct((1 - s.pace) * 100)) .. "|r"
		else
			lines[#lines + 1] = "|cffcccccc" .. L["About the same pace as the rest of your session"] .. "|r"
		end
	end
	f.note:SetText(table.concat(lines, "\n"))
	f:SetHeight(#lines > 0 and (206 + #lines * 16) or 200)

	Draw(f, s, 0)
	f:Show()
	f.fadeIn:Play()
	if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then
		pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE, "SFX")
	end

	local elapsed = 0
	f:SetScript("OnUpdate", function(self, dt)
		elapsed = elapsed + dt
		if elapsed <= COUNT_TIME + 0.05 then
			Draw(self, s, min(elapsed / COUNT_TIME, 1))
		end
		if elapsed > HOLD and not self.fadeOut:IsPlaying() then
			if self:IsMouseOver() then
				elapsed = HOLD - 5 -- look again in a few seconds
			else
				self.fadeOut:Play()
			end
		end
	end)
end

-- /xpp dungeon: your last run again, or an example if you haven't done one yet
function ns:ShowLastRun()
	local s = self.char and self.char.lastRun
	if s then return self:ShowRunCard(s) end
	local level, cur, maxXP = UnitLevel("player"), UnitXP("player"), UnitXPMax("player")
	self:Print(L["No dungeon runs yet, so here's an example."])
	self:ShowRunCard({
		name = L["Example dungeon"], took = 2340, xp = floor(maxXP * 0.35), rate = maxXP * 0.35 / 2340 * 3600,
		kills = 87, quests = 2, deaths = 1,
		startLevel = level, startXP = floor(maxXP * 0.2), startMax = maxXP,
		endLevel = level, endXP = floor(maxXP * 0.55), endMax = maxXP,
		waitingXP = floor(maxXP * 0.08), waiting = 2, pace = 1.8, best = true, runs = 3,
	})
end
