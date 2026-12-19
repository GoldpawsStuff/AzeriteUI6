--[[

	The MIT License (MIT)

	Copyright (c) 2026 Lars Norberg

	Permission is hereby granted, free of charge, to any person obtaining a copy
	of this software and associated documentation files (the "Software"), to deal
	in the Software without restriction, including without limitation the rights
	to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
	copies of the Software, and to permit persons to whom the Software is
	furnished to do so, subject to the following conditions:

	The above copyright notice and this permission notice shall be included in all
	copies or substantial portions of the Software.

	THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
	IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
	FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
	AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
	LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
	OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
	SOFTWARE.

--]]
local _, ns = ...
local oUF = ns.oUF or oUF

-- Custom API locals
local GetFont = ns.GetFont
local GetMedia = ns.GetMedia

-- Set the tooltip anchor with blizzard's highly illogical anchor point names.
--
-- 	ANCHOR_TOPLEFT 		Above the icon, growing right
-- 	ANCHOR_TOP			Centered above
-- 	ANCHOR_TOPRIGHT		Above, aligned to the icon's right edge
-- 	ANCHOR_RIGHT		Up and to the right of the icon's top-right
-- 	ANCHOR_BOTTOM		RIGHTBelow, growing right
-- 	ANCHOR_BOTTOM		Centered below
-- 	ANCHOR_BOTTOMLEFT	Below and to the left
-- 	ANCHOR_LEFT			Up and to the left
-- 	ANCHOR_CURSOR		At the mouse

-- Auras
-----------------------------------------
local Auras_CreateFourSlice = function(button, showWhenHarmful, showWhenHelpful)

	local edge = 12
	local file = GetMedia("border-aura")

	-- left, right, top, bottom. Same cuts BackdropTemplate uses on an edge file.
	local slices = {
		{ "TOPLEFT",     .5078125, .6171875, .0625, .9375, "TOPLEFT",     0,  0 },
		{ "TOPRIGHT",    .6328125, .7421875, .0625, .9375, "TOPRIGHT",    0,  0 },
		{ "BOTTOMLEFT",  .7578125, .8671875, .0625, .9375, "BOTTOMLEFT",  0,  0 },
		{ "BOTTOMRIGHT", .8828125, .9921875, .0625, .9375, "BOTTOMRIGHT", 0,  0 },
	}

	local holder = button.Border

	local dispelOptions = {
		style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset,
		showWhenHarmful = showWhenHarmful,
		showWhenHelpful = showWhenHelpful,
		showWithoutDispelType = true,
		customDispelColorMap = {
			None = oUF.colors.debuff.none,
			Magic = oUF.colors.debuff.Magic,
			Curse = oUF.colors.debuff.Curse,
			Disease = oUF.colors.debuff.Disease,
			Poison = oUF.colors.debuff.Poison,
			Bleed = oUF.colors.debuff.none,
		}
	}

	local ring = {}

	for i = 1, 4 do
		local piece = slices[i]
		local tex = holder:CreateTexture(nil, "OVERLAY", nil, -2)
		tex:SetTexture(file)
		tex:SetTexCoord(piece[2], piece[3], piece[4], piece[5])
		tex:SetSize(edge, edge)
		tex:SetPoint(piece[6], holder, piece[6], piece[7], piece[8])
		tex:Hide()
		button:AddDispelTypeTexture(tex, dispelOptions)
		ring[i] = tex
	end

	-- edges are stored sideways in the file, so these need the 8-argument form
	local Edge = function(name, u1, v1, u2, v2, u3, v3, u4, v4, point, rel, x, y)
		local tex = holder:CreateTexture(nil, "OVERLAY", nil, -2)
		tex:SetTexture(file)
		tex:SetTexCoord(u1, v1, u2, v2, u3, v3, u4, v4)
		tex:SetPoint(point, holder, rel, x, y)
		tex:Hide()
		button:AddDispelTypeTexture(tex, dispelOptions)
		ring[#ring + 1] = tex
		return tex
	end

	local top = Edge("top",
		0.2578125, 1, 0.3671875, 1, 0.2578125, 0.0625, 0.3671875, 0.0625,
		"TOPLEFT", "TOPLEFT", edge, 0)
	top:SetPoint("TOPRIGHT", holder, "TOPRIGHT", -edge, 0)
	top:SetHeight(edge)

	local bottom = Edge("bottom",
		0.3828125, 1, 0.4921875, 1, 0.3828125, 0.0625, 0.4921875, 0.0625,
		"BOTTOMLEFT", "BOTTOMLEFT", edge, 0)
	bottom:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -edge, 0)
	bottom:SetHeight(edge)

	local left = Edge("left",
		0.0078125, 0.0625, 0.0078125, 1, 0.1171875, 0.0625, 0.1171875, 1,
		"TOPLEFT", "TOPLEFT", 0, -edge)
	left:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, edge)
	left:SetWidth(edge)

	local right = Edge("right",
		0.1328125, 0.0625, 0.1328125, 1, 0.2421875, 0.0625, 0.2421875, 1,
		"TOPRIGHT", "TOPRIGHT", 0, -edge)
	right:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, edge)
	right:SetWidth(edge)

	button.DispelRing = ring
end

ns.AuraButton_GetInitializer = function(width, height, countSize, timeSize, allowCancel, colorHarmful, colorHelpful, anchor, offsetX, offsetY, centerTime)
	return function(button)
		local icon = button:CreateTexture(nil, "BORDER")
		icon:SetMask(GetMedia("actionbutton-mask-square"))
		icon:SetPoint("TOPLEFT", 2, -2)
		icon:SetPoint("BOTTOMRIGHT", -2, 2)
		icon:SetTexCoord(5/64, 59/64, 5/64, 59/64)
		button.Icon = icon

		-- Use a custom four-slice border when custom coloring is needed
		local border = CreateFrame("Frame", nil, button, not(colorHarmful or colorHelpful) and "BackdropTemplate" or nil)
		if not(colorHarmful or colorHelpful) then
			border:SetBackdrop({ edgeFile = GetMedia("border-aura"), edgeSize = 12 })
			border:SetBackdropBorderColor(oUF.colors.verydarkgray:GetRGB())
		end
		border:SetPoint("TOPLEFT", -6, 6)
		border:SetPoint("BOTTOMRIGHT", 6, -6)
		border:SetFrameLevel(button:GetFrameLevel() + 2)
		button.Border = border

		-- adjust the stack count
		local count = border:CreateFontString(nil, "OVERLAY")
		count:SetFontObject(GetFont(countSize,true))
		count:SetTextColor(oUF.colors.offwhite:GetRGB())
		count:ClearAllPoints()
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 5, -2)
		button.Count = count

		local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
		cooldown:SetAllPoints(icon)
		cooldown:SetHideCountdownNumbers(true)
		cooldown:SetDrawBling(false)
		cooldown:SetFrameLevel(button:GetFrameLevel() + 1)
		button.Cooldown = cooldown

		local time = border:CreateFontString(nil, "OVERLAY")
		time:SetFontObject(GetFont(timeSize, true))
		if (centerTime) then
			time:SetPoint("CENTER", button, "CENTER", 0, 0)
		else
			time:SetPoint("TOPLEFT", button, "TOPLEFT", -5, 5)
		end
		time:SetTextColor(oUF.colors.offwhite:GetRGB())
		button.Time = time

		button:SetSize(width, height)
		button:SetIcon(icon)
		button:SetApplicationCount(count)
		button:SetDurationCooldown(cooldown)
		button:SetDurationText(time, { textFormatter = ns:GetCountdownFormatter() })

		-- Allow right-click cancel of Helpful auras
		if (allowCancel) then
			button:EnableMouse(true)
			button:SetCancelAuraButtons("RightButtonUp")
		end

		-- Use our custom border supporting coloring
		if (colorHarmful or colorHelpful) then
			Auras_CreateFourSlice(button, colorHarmful, colorHelpful)
		end

		-- Tooltip anchor point
		if (anchor) then
			button:SetTooltipAnchorPoint(anchor, offsetX or 0, offsetY or 0)
		else
			button:SetTooltipAnchorPoint("ANCHOR_BOTTOMLEFT", 0, -4)
		end
	end
end

ns.AuraButton_GetInitializerCircular = function(width, height, countSize, timeSize, anchor, offsetX, offsetY)
	return function(button)
		local icon = button:CreateTexture(nil, "BORDER")
		icon:SetMask(GetMedia("actionbutton-mask-circular"))
		icon:SetPoint("TOPLEFT", -4, 4)
		icon:SetPoint("BOTTOMRIGHT", 4, -4)
		button.Icon = icon

		local border = CreateFrame("Frame", nil, button)
		border:SetPoint("TOPLEFT")
		border:SetPoint("BOTTOMRIGHT")
		border:SetFrameLevel(button:GetFrameLevel() + 2)
		button.Border = border

		-- adjust the stack count
		local count = border:CreateFontString(nil, "OVERLAY")
		count:SetFontObject(GetFont(countSize,true))
		count:SetTextColor(oUF.colors.offwhite:GetRGB())
		count:ClearAllPoints()
		count:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 3)
		button.Count = count

		local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
		cooldown:SetSwipeTexture(GetMedia("minimap-mask-opaque"))
		cooldown:SetSwipeColor(0, 0, 0, .5)
		cooldown:SetDrawSwipe(true)
		cooldown:SetAllPoints(button)
		cooldown:SetHideCountdownNumbers(true)
		cooldown:SetDrawBling(false)
		cooldown:SetFrameLevel(button:GetFrameLevel() + 1)
		button.Cooldown = cooldown

		local time = border:CreateFontString(nil, "OVERLAY")
		time:SetFontObject(GetFont(timeSize, true))
		time:SetPoint("CENTER", button, "CENTER", 0, 0)
		time:SetTextColor(oUF.colors.offwhite:GetRGB())
		button.Time = time

		button:SetSize(width, height)
		button:SetIcon(icon)
		button:SetDurationCooldown(cooldown)
		button:SetDurationText(time, { textFormatter = ns:GetCountdownFormatter() })

		-- Tooltip anchor point
		if (anchor) then
			button:SetTooltipAnchorPoint(anchor, offsetX or 0, offsetY or 0)
		else
			button:SetTooltipAnchorPoint("ANCHOR_BOTTOMLEFT", 0, -4)
		end
	end
end

-- Note that we still need to replace this method because of our  
-- slightly adjusted threat coloring which is incompatible with secret values.
-- *code formatting matching oUF, since we took their original method
ns.Health_UpdateColor = function(self, event, unit)
	if(not unit or self.__unit ~= unit) then return end
	local element = self.Health

	local color
	if(element.colorDisconnected and not UnitIsConnected(unit)) then
		color = self.colors.disconnected
	-- We added UnitCanAttack here, as it makes no sense to color unattackable units as tap denied.
	elseif(element.colorTapping and not UnitPlayerControlled(unit) and UnitCanAttack('player', unit) and UnitIsTapDenied(unit)) then
		color = self.colors.tapped
	elseif(element.colorThreat and not UnitPlayerControlled(unit) and not issecretvalue(UnitThreatSituation('player', unit)) and UnitThreatSituation('player', unit)) then
		color = self.colors.reaction[4 - UnitThreatSituation('player', unit)] -- prettier, but not secret
	elseif(element.colorClass and (UnitIsPlayer(unit) or UnitInPartyIsAI(unit)))
		or (element.colorClassNPC and not (UnitIsPlayer(unit) or UnitInPartyIsAI(unit)))
		or (element.colorClassPet and UnitPlayerControlled(unit) and not UnitIsPlayer(unit)) then
		local _, class = UnitClass(unit)
		if(issecretvalue(class)) then
			-- BUG: we can't use custom colors if the class is secret
			-- https://github.com/oUF-wow/oUF/issues/873
			color = C_ClassColor.GetClassColor(class)
		else
			color = self.colors.class[class]
		end
	elseif(element.colorSelection and unitSelectionType(unit, element.considerSelectionInCombatHostile)) then
		color = self.colors.selection[unitSelectionType(unit, element.considerSelectionInCombatHostile)]
	elseif(element.colorReaction and UnitReaction(unit, 'player')) then
		color = self.colors.reaction[UnitReaction(unit, 'player')]
	elseif(element.colorSmooth and self.colors.health:GetCurve()) then
		color = element.values:EvaluateCurrentHealthPercent(self.colors.health:GetCurve())
	elseif(element.colorHealth) then
		color = self.colors.health
	end

	if(color) then
		element:SetStatusBarColor(color:GetRGB())
	end

	--[[ Callback: Health:PostUpdateColor(unit, color)
	Called after the element color has been updated.

	* self  - the Health element
	* unit  - the unit for which the update has been triggered (string)
	* color - the used ColorMixin-based object (table?)
	--]]
	if(element.PostUpdateColor) then
		element:PostUpdateColor(unit, color)
	end
end

-- Partly sourced from oUF's power element's coloring function
ns.Power_UpdateColor = function(self, event, unit)
	if(self.__unit ~= unit) then return end
	local element = self.Power

	local powerType = UnitPowerType(unit)
	if (Player.db.profile.useIceCrystal or zeroPowerTypes[powerType]) then
		element:SetStatusBarColor(1, 1, 1)
	else
		local r, g, b, color
		if(element.colorPower) then
			if(not color) then
				local pType, pToken, altR, altG, altB = UnitPowerType(unit)

				color = self.colors.power[pToken]

				if(not color) then
					if(altR) then
						r, g, b = altR, altG, altB
						if(r > 1 or g > 1 or b > 1) then
							-- BUG: As of 7.0.3, altR, altG, altB may be in 0-1 or 0-255 range.
							r, g, b = r / 255, g / 255, b / 255
						end
					else
						-- Check for our custom power crystal colors first, then regular power, then fall back to standard mana color.
						color = pToken and self.colors.power[pToken.."_CRYSTAL"] or self.colors.power[pType] or self.colors.power.MANA
					end
				end
			end
		end

		-- it's done this way so that only non-standard powers have r, g, b values
		if(b) then
			element:SetStatusBarColor(r, g, b)
		elseif(color) then
			element:SetStatusBarColor(color:GetRGB())
		end
	end

	--[[ Callback: Power:PostUpdateColor(unit, color, altR, altG, altB)
	Called after the element color has been updated.

	* self  - the Power element
	* unit  - the unit for which the update has been triggered (string)
	* color - the used ColorMixin-based object (table?)
	* altR  - the red component of the used alternative color (number?)[0-1]
	* altG  - the green component of the used alternative color (number?)[0-1]
	* altB  - the blue component of the used alternative color (number?)[0-1]
	--]]
	if(element.PostUpdateColor) then
		element:PostUpdateColor(unit, color, r, g, b)
	end
end

-- Too many restrictions to bother
-----------------------------------------
local whitelist = {
	buffs = {}, -- General whitelisted buffs on anybody
	debuffs = {}, -- General whitelisted debuffs on anybody
	playerbuffs = {}, -- Whitelisted buffs on the Player unit frame
	playerdebuffs = {}, -- Whitelisted debuffs on the Player unit frame
	targetbuffs = {}, -- Whitelisted buffs on the Target unit frame
	targetdebuffs = {}, -- Whitelisted debuffs on the Target unit frame
	nameplateccs = {}, -- Whitelisted CC on the nameplates
	nameplatebuffs = {}, -- Whitelisted self buffs on the nameplates
	nameplatedebuffs = {} -- Whitelisted debuffs on the nameplates
}

local cache, list = {}, {}

local clear = function()
	for i in next,cache do
		cache[i] = nil
	end
end

local copy = function(source)
	for auraID in next,source do
		cache[auraID] = true
	end
end

-- Generates a sorted list of whitelisted auras by keywords, with no duplicates
-- *accepted keywords are the whitelist table indices
ns.GetAuraWhitelistByKeywords = function(...)
	clear()
	for i = 1,select("#", ...) do
		local key = select(i, ...)
		local source = whitelist[(string.lower(key))]
		if (source) then
			copy(source)
		end
	end
	for i in next,list do list[i] = nil end
	for auraID in next,cache do
		list[#list + 1] = auraID
	end
	table.sort(list)
	return unpack(list)
end
