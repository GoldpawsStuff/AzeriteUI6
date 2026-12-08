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

local L = LibStub("AceLocale-3.0"):GetLocale((...))

local Arena = ns:NewModule("Arena", nil, "LibMoreEvents-1.0", "LibMovableFrames-1.0")

-- In-code testing switch.
-- Set to true to force all arena frames onto the player unit for layout work.
-- Must be false (or removed) before shipping.
local USE_DUMMY_FRAMES = true -- oops

-- Declare module defaults
local defaults = { profile = {
	enabled = true
}}

-- Custom API locals
local GetFont = ns.GetFont
local GetMedia = ns.GetMedia

-- Apply or clear dummy unit override
local ApplyDummyState = function(frame, enable)
	if (InCombatLockdown()) then return end

	if (enable) then
		if (not frame.__realunit) then
			frame.__realunit = frame:GetAttribute("unit") or frame.unit
		end
		frame:SetAttribute("unit", "player")
		frame.unit = "player"
		frame:Show()
		frame:UpdateAllElements("Dummy")
	else
		if (frame.__realunit) then
			frame:SetAttribute("unit", frame.__realunit)
			frame.unit = frame.__realunit
			frame.__realunit = nil
		end
		-- Let oUF visibility handle the rest
		frame:Hide()
	end
end

-- Add an aura filter group and apply styling
local Auras_AddGroup = function(element, filter, data)
	if (string.find(filter, "HARM")) then
		data.initializeFrame = ns.AuraButton_GetInitializer(24, 24, 11, 12, false, true, true, "ANCHOR_BOTTOMRIGHT", 0, 4)
	else
		data.initializeFrame = ns.AuraButton_GetInitializer(24, 24, 11, 12, false, true, true, "ANCHOR_BOTTOMRIGHT", 0, 4)
	end
	return element:AddGroup(filter, data)
end

-- Set the index of an aura group.
local Auras_SetGroupIndex = function(element, groupKey, index)
	element:SetAuraGroupLayout(groupKey, {
		layoutIndex = index, -- the only actual change
		elementSpacing = element.elementSpacing,
		forceNewLine = element.forceNewLine,
		groupLineSpacing = element.groupLineSpacing,
		groupSpacing = element.groupSpacing,
		lineSpacing = element.lineSpacing
	})
end

-- Toggle cast text color on protected casts.
local Castbar_PostCastInterruptible = function(element, unit)
	if (element.notInterruptible) then
		element.Text:SetTextColor(element.__owner.colors.normal:GetRGB())
		element.Text:SetAlpha(.75)
	else
		element.Text:SetTextColor(element.__owner.colors.highlight:GetRGB())
		element.Text:SetAlpha(.5)
	end
end

-- Toggle cast info and health info when castbar is visible.
local Castbar_PostUpdateTexts = function(element)
	if (element:IsShown()) then
		element.Text:Show()
		--element.Time:Show()
		element.__owner.Name:Hide()
	else
		element.Text:Hide()
		--element.Time:Hide()
		element.__owner.Name:Show()
	end
end

-- Custom castbar update to get our flipped textures
local Castbar_OnUpdate = function(element, elapsed)
	if (not element.__owner:IsEnabled()) then return end

	local name = UnitCastingInfo(element.__owner.__unit)
	if (name) then
		local durationObject = element:GetTimerDuration()
		local perc = durationObject:GetElapsedPercent(0)

		element.Texture:SetTexCoord(perc, 0, 0, 1)
		element.Texture:Show()
	else
		name = UnitChannelInfo(element.__owner.__unit)
		if (name) then
			local durationObject = element:GetTimerDuration()
			local perc = durationObject:GetRemainingPercent(0)

			element.Texture:SetTexCoord(perc, 0, 0, 1)
			element.Texture:Show()
		else
			return element.Texture:Hide()
		end
	end
end

if (not ns.WoWCamelot and not ns.WoWMainline) then
	Castbar_OnUpdate = function(self, elapsed)

		local duration
		if(self.casting or self.channeling or self.empowering) then

			local isCasting = self.casting or self.empowering
			if(isCasting) then

				duration = self.duration + elapsed

				self.duration = duration

				if(duration >= self.max) then
					local spellID = self.spellID

					self.castID = nil
					self.casting = nil
					self.channeling = nil
					self.empowering = nil
					self.isTradeSkill = nil
					self.notInterruptible = nil
					self.spellID = nil
					self.spellName = nil
					self.tradeSkillCastID = nil

					for _, pip in next, self.Pips do
						pip:Hide()
					end

					self:Hide()

					if(self.PostCastStop) then
						self:PostCastStop(self.__owner.__unit, spellID)
					end

					return
				end

				local name, text, texture, startTime, endTime, isTradeSkill, castID, notInterruptible = UnitCastingInfo(self.__owner.__unit, spellID)
				if (ns.WoWVanilla) then
					notInterruptible = false
				end

				endTime = endTime * 0.001
				startTime = startTime * 0.001

				local delta
				if(self.channeling) then
					delta = self.startTime - startTime

					self.duration = endTime - GetTime()
				else
					delta = startTime - self.startTime

					self.duration = GetTime() - startTime
				end

				if(delta < 0) then
					delta = 0
				end

				local perc = self.duration / (endTime - startTime) -- cast

				self.Texture:SetTexCoord(perc, 0, 0, 1)
			else

				duration = self.duration - elapsed

				self.duration = duration

				if(duration <= 0) then
					local spellID = self.spellID

					self.castID = nil
					self.casting = nil
					self.channeling = nil
					self.empowering = nil
					self.isTradeSkill = nil
					self.notInterruptible = nil
					self.spellID = nil
					self.spellName = nil
					self.tradeSkillCastID = nil

					for _, pip in next, self.Pips do
						pip:Hide()
					end

					self:Hide()

					if(self.PostCastStop) then
						self:PostCastStop(self.__owner.__unit, spellID)
					end

					return
				end

				local name, text, texture, startTime, endTime, isTradeSkill, notInterruptible, spellID = UnitChannelInfo(self.__owner.__unit, spellID)
				if (ns.WoWVanilla) then
					notInterruptible = false
				end

				endTime = endTime * 0.001
				startTime = startTime * 0.001

				local delta
				if(self.channeling) then
					delta = self.startTime - startTime

					self.duration = endTime - GetTime()
				else
					delta = startTime - self.startTime

					self.duration = GetTime() - startTime
				end

				if(delta < 0) then
					delta = 0
				end

				local perc = self.duration / (endTime - startTime)

				self.Texture:SetTexCoord(perc, 0, 0, 1)
			end

		elseif(self.holdTime > 0) then
			self.holdTime = self.holdTime - elapsed

			self:SetMinMaxValues(0, 1)
			self:SetValue(1)

			if(self.Time) then
				self.Time:SetText('')
			end
		else
			self.castID = nil
			self.casting = nil
			self.channeling = nil
			self.empowering = nil
			self.isTradeSkill = nil
			self.notInterruptible = nil
			self.spellID = nil
			self.spellName = nil
			self.tradeSkillCastID = nil

			for _, pip in next, self.Pips do
				pip:Hide()
			end

			self:Hide()
		end
	end
end

-- API magic to reverse the bar texture.
local Health_OnValueChanged = function(element, val) 
	if (val) then
		-- This returns the health as a value from 0 to 1. 
		local perc = UnitHealthPercent(element.__owner.__unit, true, CurveConstants.ZeroToOne)
		element.Texture:SetTexCoord(perc, 0, 0, 1)
	else
		element.Texture:SetTexCoord(1, 0, 0, 1)
	end
end

-- Forward color updates to our flipped health bar texture
local Health_PostUpdateColor = function(element, unit, color)
	if (color) then
		element.Texture:SetVertexColor(color:GetRGB())
	end
end

local UnitFrame_OnEnter = function(self)
	if (GameTooltip:IsForbidden()) then return end

	local unit = self.__unit or self:GetAttribute("unit")
	if (not unit or not UnitExists(unit)) then return end

	GameTooltip_SetDefaultAnchor(GameTooltip, self)

	if (GameTooltip:SetUnit(unit)) then
		GameTooltip:Show()
	end
end

local UnitFrame_OnLeave = function(self)
	if (GameTooltip:IsForbidden()) then return end
	GameTooltip:Hide()
end

-- Style function
local style = function(self, unit)

	-- Basic secure frame setup
	self:SetSize(210, 86)
	self:SetFrameLevel(self:GetFrameLevel() + 10)
	self:RegisterForClicks("AnyUp")
	self:EnableMouse(true)
	self:SetScript("OnEnter", UnitFrame_OnEnter)
	self:SetScript("OnLeave", UnitFrame_OnLeave)

	if (not ns.WoWMainline and not ns.WoWCamelot) then
		self:SetAllParentPoints(UIParent)
	end

	-- Frame for font Overlays
	local overlay = CreateFrame("Frame", nil, self)
	overlay:SetFrameLevel(self:GetFrameLevel() + 7)
	overlay:SetAllPoints()

	-- Health
	--------------------------------------------
	local health = CreateFrame("StatusBar", nil, self)
	health:SetSize(113, 14)
	health:SetPoint("LEFT", 26, -13)
	health:SetStatusBarTexture(GetMedia("cast_bar"))
	health:GetStatusBarTexture():SetAlpha(0) -- hide the bar tex, not the bar
	health:SetStatusBarColor(.2, .8, .2)
	health:SetReverseFill(true)

	health.colorDisconnected = true
	health.colorClass = true
	health.colorReaction = true
	health.colorHealth = true
	health.frequentUpdates = true

	local healthBg = health:CreateTexture(nil, "BACKGROUND", nil, -1)
	healthBg:SetPoint("CENTER", 1, -2)
	healthBg:SetSize(193,93)
	healthBg:SetTexture(GetMedia("cast_back"))
	healthBg:SetVertexColor(self.colors.ui:GetRGB())

	local healthTex = health:CreateTexture(nil, "ARTWORK", nil, 0)
	healthTex:SetSize(113, 14)
	healthTex:SetAllPoints(health:GetStatusBarTexture())
	healthTex:SetTexture(GetMedia("cast_bar"))
	healthTex:SetTexCoord(1, 0, 0, 1)

	self.Health = health
	self.Health.Backdrop = healthBg
	self.Health.Texture = healthTex
	self.Health.UpdateColor = ns.Health_UpdateColor
	self.Health.PostUpdateColor = Health_PostUpdateColor

	-- Apply scripts that update our reversed bar texture.
	self.Health:SetScript("OnValueChanged", Health_OnValueChanged)

	-- Power
	--------------------------------------------
	local power = CreateFrame("StatusBar", nil, self)
	power:SetSize(98, .75)
	power:SetPoint("LEFT", 34, -22)
	power:SetStatusBarTexture([[Interface\ChatFrame\ChatFrameBackground]])
	power:SetReverseFill(true)
	power:SetAlpha(.65)
	power.colorPower = true
	power.frequentUpdates = true

	local powerBg = power:CreateTexture(nil, "BACKGROUND", nil, -1)
	powerBg:SetPoint("CENTER", 0, 0)
	powerBg:SetSize(102.4, 2.4)
	powerBg:SetTexture([[Interface\ChatFrame\ChatFrameBackground]])
	powerBg:SetVertexColor(0, 0, 0, 1)
	
	self.Power = power
	self.Power.Backdrop = powerBg

	-- Unit Name
	--------------------------------------------
	local name = overlay:CreateFontString(nil, "OVERLAY")
	name:SetPoint("RIGHT", -82, 13)
	name:SetFontObject(GetFont(11, true))
	name:SetJustifyH("RIGHT")
	name:SetJustifyV("BOTTOM")
	name:SetTextColor(self.colors.highlight:GetRGB())
	name:SetAlpha(.75)
	
	self:Tag(name, "[name]")
	
	self.Name = name

	-- RaidTarget Indicator
	--------------------------------------------
	local raidTargetIndicator = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
	raidTargetIndicator:SetSize(24, 24)
	raidTargetIndicator:SetPoint("LEFT", self.Name, "RIGHT", 0, 0)
	raidTargetIndicator:SetTexture(GetMedia("raid_target_icons_small"))

	self.RaidTargetIndicator = raidTargetIndicator

	-- Portrait
	--------------------------------------------
	local portraitFrame = CreateFrame("Frame", nil, self)
	portraitFrame:SetFrameLevel(self:GetFrameLevel() - 2)
	portraitFrame:SetAllPoints()

	local portrait = portraitFrame:CreateTexture(nil, "ARTWORK", nil, 1)
	portrait:SetPoint("LEFT", 146, 0)
	portrait:SetSize(46, 46)
	portrait:SetAlpha(.85)
	portrait.showClass = true -- class icons instead of portraits

	local portraitBg = portraitFrame:CreateTexture(nil, "BACKGROUND", nil, 0)
	--portraitBg:SetPoint("LEFT", 128, 0)
	portraitBg:SetPoint("CENTER", portrait, "CENTER", 0, 0)
	portraitBg:SetSize(87, 87)
	portraitBg:SetTexture(GetMedia("party_portrait_back"))
	portraitBg:SetVertexColor(.5, .5, .5, .75)

	local portraitOverlayFrame = CreateFrame("Frame", nil, self)
	portraitOverlayFrame:SetFrameLevel(self:GetFrameLevel())
	portraitOverlayFrame:SetAllPoints()

	local portraitShade = portraitOverlayFrame:CreateTexture(nil, "BACKGROUND", nil, -1)
	portraitShade:SetPoint("CENTER", portrait, "CENTER", 0, 0)
	portraitShade:SetSize(58, 58)
	portraitShade:SetTexture(GetMedia("shade-circle"))

	local portraitBorder = portraitOverlayFrame:CreateTexture(nil, "ARTWORK", nil, 5)
	portraitBorder:SetPoint("CENTER", portrait, "CENTER", 0, 0)
	portraitBorder:SetSize(130, 130)
	portraitBorder:SetTexture(GetMedia("party_portrait_border"))
	portraitBorder:SetVertexColor(self.colors.ui:GetRGB())

	local pingFrame = nil
	pingFrame = CreateFrame("Frame", nil, self, "PingReceiverAttributeTemplate")
	pingFrame.GetContextualPingType = function(self) return PingUtil:GetContextualPingTypeForUnit(self:GetTargetPingGUID()) end
	pingFrame.GetTargetPingGUID = function(self) return UnitGUID(unit) end
	pingFrame:SetAllPoints(portraitOverlayFrame)

	if (ns.WoWMainline or ns.WoWCamelot) then
		Mixin(pingFrame, PingableTypeMixin)
	end

	self.Portrait = portrait
	self.Portrait.Bg = portraitBg
	self.Portrait.Shade = portraitShade
	self.Portrait.Border = portraitBorder

	-- CombatFeedback
	--------------------------------------------
	local combatFeedback = overlay:CreateFontString(nil, "OVERLAY", nil, 7)
	combatFeedback:SetPoint("CENTER", health, "CENTER", 0, 0)
	combatFeedback:SetJustifyH("CENTER")
	combatFeedback:SetJustifyV("MIDDLE")

	-- Options
	combatFeedback.feedbackFont = GetFont(20-2, true)
	combatFeedback.feedbackFontLarge = GetFont(24-2, true)
	combatFeedback.feedbackFontSmall = GetFont(18-2, true)
	combatFeedback.colors = oUF.colors.combatfeedback 
	combatFeedback.maxAlpha = .9

	self.CombatFeedback = combatFeedback

	-- Overlayed Castbar
	--------------------------------------------
	local castbar = CreateFrame("StatusBar", nil, self)
	castbar:SetFrameLevel(self:GetFrameLevel() + 5)
	castbar:SetStatusBarTexture(GetMedia("blank"))
	castbar:GetStatusBarTexture():SetVertexColor(0, 0, 0, 0)
	castbar:SetReverseFill(true)
	castbar:SetAllPoints(self.Health)
	castbar:SetSize(self.Health:GetSize())

	local castbarTex = castbar:CreateTexture(nil, "ARTWORK", nil, 0)
	castbarTex:SetTexture(GetMedia("cast_bar"))
	castbarTex:SetVertexColor(1, 1, 1, .35)
	castbarTex:SetTexCoord(1, 0, 0, 1)
	castbarTex:SetBlendMode("ADD")
	castbarTex:SetAllPoints(castbar:GetStatusBarTexture()) -- this is the trick to avoiding math on secret values

	-- Cast Name
	local castName = overlay:CreateFontString(nil, "OVERLAY", nil, 1)
	castName:SetPoint("RIGHT", -82, 13)
	castName:SetFontObject(GetFont(11, true))
	castName:SetTextColor(self.colors.highlight:GetRGB())
	castName:SetAlpha(.9)
	castName:SetJustifyH("RIGHT")
	castName:SetJustifyV("MIDDLE")
	castName:Hide()

	-- Attach scripts
	castbar:HookScript("OnShow", Castbar_PostUpdateTexts)
	castbar:HookScript("OnHide", Castbar_PostUpdateTexts)

	-- Register it with oUF
	self.Castbar = castbar
	self.Castbar.Texture = castbarTex
	self.Castbar.Text = castName
	--self.Castbar.Time = castbarTime
	self.Castbar.PostCastInterruptible = Castbar_PostCastInterruptible

	if (ns.WoWMainline or ns.WoWCamelot) then

		-- Little hack to avoid "stuck" numbers on auras with no duration
		local binding = C_DurationUtil.CreateDurationTextBinding()
		binding:SetZeroDurationText("") -- clears the stuck number
		binding:SetExpiredText("")

		local auras = self:CreateAurasElement({
			layoutLimit = 24*3 + 4*2 + 2,
			initialAnchor = "BOTTOMRIGHT",
			growthX = "LEFT",
			growthY = "UP",
		})
		auras:SetFrameLevel(self:GetFrameLevel() + 15)
		auras:SetSize(24*3 + 4*2, 24*2 + 4)
		auras:SetPoint("BOTTOMRIGHT", health, "LEFT", -22, -12)
		auras:EnableMouse(true)
		auras:SetPropagateMouseClicks(false)

		-- Enable some sub-widgets
		auras.durationBinding = binding
		auras.showCount = true
		auras.showDuration = true
		auras.showBuffBorder = false

		-- Group options (Blizzard arena: debuffs only, max 5)
		auras.size = 24
		auras.elementSpacing = 4 -- Spacing between each button (number)
		auras.forceNewLine = false -- Whether to force a new row or column between each group (boolean)
		auras.groupSpacing = 0 -- Spacing between each group (number)
		auras.groupLineSpacing = 0 -- Spacing between each group row or column
		auras.lineSpacing = 4 -- Spacing between each button row or column (number)
		auras.maxFrameCount = 6 -- Number of buttons to display. Defaults to an infinite number (number)
		auras.sortDirection = AuraContainerSortDirection.Reverse
		auras.sortMethod = AuraContainerSortMethod.ExpirationOnly

		-- Aura Groups
		-- *named and referenced for easy enabling/disabling
		-- Blizzard CompactUnitFrame arena shows only harmful auras (no buffs)
		auras.Groups = {

			-- Test
			--HelpfulPlayer = Auras_AddGroup(auras, "HELPFUL|PLAYER", { layoutIndex = 12, candidateFilters = {}}),

			-- Boss / important harmful (top priority)
			HarmfulBoss = Auras_AddGroup(auras, "HARMFUL|!CROWD_CONTROL", {
				layoutIndex = 1,
				candidateFilters = { isBossAura = true },
			}),

			-- Whitelisted harmful (CC, trinket, important arena auras)
			-- Limited to auras marked NotSecretEnum.SecrecyLevel.NeverSecret
			HarmfulAllWhitelist = Auras_AddGroup(auras, "HARMFUL|!CROWD_CONTROL", {
				layoutIndex = 10,
				candidateFilters = { includeSpellIDs = {
					-- example arena-relevant IDs (fill in as needed)
					-- [12345] = true, -- some CC / important debuff
				}},
			}),

			-- Regular harmful auras (short–medium duration)
			HarmfulAll = Auras_AddGroup(auras, "HARMFUL|!CROWD_CONTROL", {
				layoutIndex = 100,
				candidateFilters = { maxDuration = 60, excludeSpellIDs = {
					-- optional blacklist
				}},
			}),

			-- No-duration harmful (rare, but keep for completeness)
			HarmfulDurationless = Auras_AddGroup(auras, "HARMFUL|!CROWD_CONTROL", {
				layoutIndex = 101,
				candidateFilters = { maxDuration = 0 },
			})
		}

		self.Auras = auras
		self.Auras.SetGroupIndex = Auras_SetGroupIndex

		local aurasCC = self:CreateAurasElement({
			layoutLimit = 46
		})
		aurasCC:SetFrameLevel(portraitFrame:GetFrameLevel())
		aurasCC:SetFrameStrata(portraitFrame:GetFrameStrata())
		aurasCC:SetSize(portraitFrame:GetSize())
		aurasCC:SetAllPoints(portrait)
		--aurasCC:EnableMouse(true)
		--aurasCC:SetPropagateMouseClicks(false)

		-- Enable some sub-widgets
		aurasCC.durationBinding = binding
		aurasCC.showCount = true
		aurasCC.showDuration = true
		aurasCC.showBuffBorder = false

		-- Group options (Blizzard arena: debuffs only, max 5)
		aurasCC.size = 46
		aurasCC.elementSpacing = 4 -- Spacing between each button (number)
		aurasCC.forceNewLine = false -- Whether to force a new row or column between each group (boolean)
		aurasCC.groupSpacing = 0 -- Spacing between each group (number)
		aurasCC.groupLineSpacing = 0 -- Spacing between each group row or column
		aurasCC.lineSpacing = 4 -- Spacing between each button row or column (number)
		aurasCC.maxFrameCount = 6 -- Number of buttons to display. Defaults to an infinite number (number)
		aurasCC.sortDirection = AuraContainerSortDirection.Reverse
		aurasCC.sortMethod = AuraContainerSortMethod.ExpirationOnly

		aurasCC:AddGroup("HARMFUL|CROWD_CONTROL", {
			candidateFilters = {
				maxDuration = ns.WoWCamelot and 60 or 15, -- excessive, but in Forever, it can get up to and sometimes above 50 seconds. Lame.
				excludeSpellIDs = {
				}
			},
			maxFrameCount = 1,
			initializeFrame = ns.AuraButton_GetInitializerCircular(46, 46, 12, 22),
			layout = {
			},
		})

		self.Auras = auras
		self.Auras.SetGroupIndex = Auras_SetGroupIndex
		self.AurasCC = aurasCC
	end

	-- Called when prep starts (and when the frame is force-shown)
	self.PreUpdate = function(self, event)
		if (event == "ARENA_PREP_OPPONENT_SPECIALIZATIONS") then
			-- Can't really think of anything?
		end
	end

	-- Called when prep ends / real unit appears
	self.PostUpdate = function(self, event)
		if (event == "ARENA_OPPONENT_UPDATE") then
			-- Nope. Can't think of anything here.
		end
	end

	-- Optional: keep a reference so dummy mode can force updates
	self.__arenaIndex = tonumber(unit:match("%d+"))
end

Arena.GetDefaults = function(self)
	return defaults
end

Arena.GetOptions = function(self)
	return {
		type = "group",
		name = ns.WoWCamelot and L["Battleground Flag Carrier Unit Frames"] or L["Arena Enemy Unit Frames"],
		arg = { menuName = ns.WoWCamelot and L["Flag Carriers"] or L["Arena Enemies"] },
		order = 300,
		args = {
			enable = {
				type = "toggle", width = "full",
				name = L["Enable"],
				desc = L["Toggle the usage of these Unit Frames. Note that disabling this does not re-enable the game's default Unit Frames."],
				disabled = function() return InCombatLockdown() end,
				get = function(info) return self.db.profile.enabled end,
				set = function(info, val)
					if InCombatLockdown() then return end
					self.db.profile.enabled = val
					self:UpdateSettings()
				end,
				order = 2
			}

		}
	}
end

-- This is called by the options menu on settings changes,
-- and by the modules themselves on enabling and combat end.
Arena.UpdateSettings = function(self)
	if (InCombatLockdown()) then return end
	if (not self.frames) then return end

	if (self.db.profile.enabled) then
		for i,frame in next,self.frames do
			if (not frame:IsEnabled()) then
				frame:Enable()
			end
		end
	else
		for i,frame in next,self.frames do
			if (frame:IsEnabled()) then
				frame:Disable()
			end
		end
		return
	end
end

-- This is called by the addon on full profile changes,
-- and should call a full settings update.
Arena.RefreshConfig = function(self)
	self:UpdateSettings()
end

Arena.OnInitialize = function(self)
	self.db = ns.db:RegisterNamespace("Arena", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")

	-- Clean obsolete keys
	for key in next, self.db.profile do
		if (defaults.profile[key] == nil) then
			self.db.profile[key] = nil
		end
	end
end

Arena.OnEnable = function(self)
	oUF:RegisterStyle("AzeriteUnitFrameArena", style)

	oUF:Factory(function(oUF)
		oUF:SetActiveStyle("AzeriteUnitFrameArena")

		local anchor = CreateFrame("Frame", nil, UIParent)
		anchor:SetSize(210, 86*5 + 12*4)
		anchor:SetPointScaledToParent("RIGHT", -60, 0)

		local frames = {}
		local previous

		for i = 1, 5 do
			local unit = "arena" .. i
			local frame = oUF:Spawn(unit, "AzeriteUnitFrameArena" .. i)

			if (i == 1) then
				frame:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
			else
				frame:SetPoint("TOP", previous, "BOTTOM", 0, -12)
			end

			frames[i] = frame
			previous = frame

			-- It's gotten increasingly hard to track a cast or update a castbar,
			-- and oUF have restricted external access to a lot of information.
			frames[i].Castbar:HookScript("OnUpdate", Castbar_OnUpdate) -- hook it after creation
		end

		local SetScale = anchor.SetScale
		anchor.SetScale = function(self, scale)
			if (InCombatLockdown()) then return end
			SetScale(self, scale)
			for i,frame in next,frames do
				frame:SetScale(scale)
			end
		end
		anchor:SetScale(.9)

		Arena.frames = frames

		Arena:RegisterMovableFrameAnchor(anchor, "arena", "unitframes", AzeriteUI6_Positions_DB)
		Arena:UpdateSettings()
	end)

	-- Optional slash command for runtime toggle while testing
	-- Remove or comment out before shipping if you don't want it.
	if (USE_DUMMY_FRAMES) then
		SLASH_AZARENATEST1 = "/azarenatest"
		SlashCmdList.AZARENATEST = function()
			local enable = not Arena.frames[1].__realunit
			for i = 1, 5 do
				ApplyDummyState(Arena.frames[i], enable)
			end
			print("|cffffcc00AzeriteUI:|r Arena dummy frames " .. (enable and "enabled" or "disabled"))
		end
	end
end

