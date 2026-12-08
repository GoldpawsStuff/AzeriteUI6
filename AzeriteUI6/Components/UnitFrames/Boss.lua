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

local Boss = ns:NewModule("Boss", nil, "LibMoreEvents-1.0", "LibMovableFrames-1.0")

-- Declare module defaults
local defaults = { profile = {
	enabled = true
}}

-- Custom API locals
local GetFont = ns.GetFont
local GetMedia = ns.GetMedia
local UnitIsUnit = ns.UnitIsUnit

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

-- Update targeting highlight outline
local TargetHighlight_PostUpdate = function(self, event, unit, ...)
	if (unit and unit ~= self.__unit) then return end

	local element = self.TargetHighlight
	unit = unit or self.__unit

	if (UnitIsUnit(unit, "target")) then
		element:SetVertexColor(element.colorTarget[1], element.colorTarget[2], element.colorTarget[3])
		element:Show()
	elseif (UnitIsUnit(unit, "focus")) then
		element:SetVertexColor(element.colorFocus[1], element.colorFocus[2], element.colorFocus[3])
		element:Show()
	else
		element:Hide()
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

local UnitFrame_OnEvent = function(self, event, unit, ...)
	if (unit and unit ~= self.__unit) then return end

	TargetHighlight_PostUpdate(self, event, unit, ...)
end

local style = function(self, unit)

	-- Basic secure frame setup
	self:SetSize(136, 47)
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
	health:SetPoint("CENTER", 0, 0)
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
	power:SetPoint("CENTER", 0, -9)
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
	local name = self:CreateFontString(nil, "OVERLAY", nil, 1)
	name:SetPoint("BOTTOMRIGHT", -12, 42)
	name:SetFontObject(GetFont(12, true))
	name:SetTextColor(self.colors.highlight:GetRGB())
	name:SetAlpha(.75)
	name:SetJustifyH("RIGHT")
	name:SetJustifyV("TOP")

	self:Tag(name, "[azui:name(24)][azui:level(false,true)]")

	self.Name = name

	-- RaidTarget Indicator
	--------------------------------------------
	local raidTargetIndicator = overlay:CreateTexture(nil, "OVERLAY", nil, 2)
	raidTargetIndicator:SetSize(24, 24)
	raidTargetIndicator:SetPoint("LEFT", self.Name, "RIGHT", 0, 0)
	raidTargetIndicator:SetTexture(GetMedia("raid_target_icons_small"))

	self.RaidTargetIndicator = raidTargetIndicator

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
	castName:SetPoint("BOTTOMRIGHT", -12, 42)
	castName:SetFontObject(GetFont(12, true))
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

	-- Target Highlight
	--------------------------------------------
	local targetHighlight = overlay:CreateTexture(nil, "BACKGROUND", nil, -2)
	targetHighlight:SetPoint("CENTER", health, "CENTER", 0, 1)
	targetHighlight:SetSize(152, 54)
	targetHighlight:SetTexture(GetMedia("nameplate_outline"))
	targetHighlight:SetVertexColor(255/255, 239/255, 169/255)
	targetHighlight.colorTarget = { 255/255, 239/255, 169/255 }
	targetHighlight.colorFocus = { 144/255, 195/255, 255/255 }

	self.TargetHighlight = targetHighlight

	-- Textures need an update when frame is displayed.
	self.PostUpdate = TargetHighlight_PostUpdate

	-- Register events to handle additional texture updates.
	self:RegisterEvent("PLAYER_ENTERING_WORLD", UnitFrame_OnEvent, true)
	self:RegisterEvent("PLAYER_FOCUS_CHANGED", UnitFrame_OnEvent, true)
	self:RegisterEvent("PLAYER_TARGET_CHANGED", UnitFrame_OnEvent, true)

	-- Optional: keep a reference so dummy mode can force updates
	self.__bossIndex = tonumber(unit:match("%d+"))
end

Boss.GetDefaults = function(self)
	return defaults
end

Boss.GetOptions = function(self)
	return {
		type = "group",
		name = L["Encounter Boss Unit Frames"],
		arg = { menuName = L["Encounter Bosses"] },
		order = 290,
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
Boss.UpdateSettings = function(self)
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
Boss.RefreshConfig = function(self)
	self:UpdateSettings()
end

Boss.OnInitialize = function(self)
	self.db = ns.db:RegisterNamespace("Boss", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")
end

Boss.OnEnable = function(self)
	oUF:RegisterStyle("AzeriteUnitFrameBoss", style)
	oUF:Factory(function(self)
		self:SetActiveStyle("AzeriteUnitFrameBoss")

		local anchor = CreateFrame("Frame", nil, UIParent)
		anchor:SetSize(136, 47*5 + 12*4) -- no padding?
		anchor:SetPointScaledToParent("RIGHT", -60, 0)

		local frames = {}
		local previous

		for i = 1,ns.WoWMainline and 8 or 5 do

			local unit = "boss" .. i
			local frame = oUF:Spawn(unit, "AzeriteUnitFrameBoss" .. i)

			if (i == 1) then
				frame:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)
			else
				frame:SetPoint("TOPRIGHT", previous, "BOTTOMRIGHT", 0, -12)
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

		Boss.frames = frames

		Boss:RegisterMovableFrameAnchor(anchor, "boss", "unitframes", AzeriteUI6_Positions_DB)
		Boss:UpdateSettings()
	end)

	-- Optional slash command for runtime toggle while testing
	-- Remove or comment out before shipping if you don't want it.
	if (true) then
		SLASH_AZBOSSTEST1 = "/azbosstest"
		SlashCmdList.AZBOSSTEST = function()
			local enable = not Boss.frames[1].__realunit
			for i = 1, 5 do
				ApplyDummyState(Boss.frames[i], enable)
			end
			print("|cffffcc00AzeriteUI:|r Boss dummy frames " .. (enable and "enabled" or "disabled"))
		end
	end
end
