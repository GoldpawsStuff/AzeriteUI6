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
local addonName, ns = ...
local oUF = ns.oUF or oUF

local L = LibStub("AceLocale-3.0"):GetLocale((...))
local LibSpinBar = LibStub("LibSpinBar-1.0")
local MinimapModule = ns:NewModule("Minimap", nil, "AceHook-3.0", "LibMoreEvents-1.0", "LibFadingFrames-1.0")

-- Declare module defaults
local defaults = { profile = {
	fadeClutter = true,
	showXP = true
}}

-- Custom API locals
local GetFont = ns.GetFont
local GetMedia = ns.GetMedia

local safecall = function(obj, method, ...)
    local f = obj and obj[method]
    if (type(f) == "function") then
        pcall(f, obj, ...)
    end
end

local GetTooltipStatusBar = function()
	if (not AzeriteUI6_CustomTooltipBar) then

		local statusbar = CreateFrame("StatusBar", "AzeriteUI6_CustomTooltipBar", GameTooltip)
		statusbar:SetHeight(2)
		statusbar:SetPoint("BOTTOMLEFT", GameTooltip, "BOTTOMLEFT", 6, 5)
		statusbar:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", -6, 5)
		statusbar:SetStatusBarTexture([[Interface\TargetingFrame\UI-StatusBar]])
		statusbar:SetMinMaxValues(0, 1)
		statusbar:SetValue(0)
		statusbar:Hide()

		local bg = statusbar:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints()
		bg:SetColorTexture(0, 0, 0, .5)

		hooksecurefunc(GameTooltipStatusBar, "Show", function() statusbar:Hide() end)
		hooksecurefunc(GameTooltipStatusBar, "Hide", function() statusbar:Hide() end)

		AzeriteUI6_CustomTooltipBar = statusbar
	end

	return AzeriteUI6_CustomTooltipBar
end

local GetTrackedStanding = function()
    local data

    -- Prefer the modern API
    if (C_Reputation and C_Reputation.GetWatchedFactionData) then
        data = C_Reputation.GetWatchedFactionData()
    end

    -- Known incompleteness bug: name (and other fields) can be empty/wrong.
    -- Fall back to scanning the list for the watched flag.
    if ((not data or not data.name or data.name == "") and C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex) then
        for i = 1, C_Reputation.GetNumFactions() do
            local fd = C_Reputation.GetFactionDataByIndex(i)
            if fd and fd.isWatched and fd.name and fd.name ~= "" then
                data = fd
                break
            end
        end
    end

    -- Legacy fallback (Classic Era / older clients)
    if ((not data or not data.name) and GetWatchedFactionInfo) then
        local name, standingID, min, max, value, factionID = GetWatchedFactionInfo()
        if (name) then
            data = {
                name = name,
                reaction = standingID,
                currentReactionThreshold = min,
                nextReactionThreshold = max,
                currentStanding = value,
                factionID = factionID,
            }
        end
    end

    if (not data or not data.name or data.name == "") then
        return nil
    end

    -- GetFactionDataByID usually has the correct currentStanding / thresholds
    -- (GetWatchedFactionData often lies about currentStanding)
    if (data.factionID and C_Reputation.GetFactionDataByID) then
        local accurate = C_Reputation.GetFactionDataByID(data.factionID)
        if accurate and accurate.name then
            data = accurate
        end
    end

    local name = data.name
    local standingID = data.reaction or data.currentStanding
    local min = data.currentReactionThreshold or 0
    local max = data.nextReactionThreshold or 1
    local value = data.currentStanding or 0
    local factionID = data.factionID

    local standingText, standingNext
    local isFriendship, isParagon, isMajor, hasRewardPending = false, false, false, false
    local colorIndex = standingID

    -- Friendship (Retail / where the API exists)
    if (factionID and C_GossipInfo and C_GossipInfo.GetFriendshipReputation) then
        local friendInfo = C_GossipInfo.GetFriendshipReputation(factionID)
        if (friendInfo and friendInfo.friendshipFactionID and friendInfo.friendshipFactionID > 0) then
            isFriendship = true
            standingText = friendInfo.reaction or friendInfo.text
            min = friendInfo.reactionThreshold or 0
            max = friendInfo.nextThreshold or math.huge
            value = friendInfo.standing or value
            colorIndex = 5
        end
    end

    -- Paragon
    if (not isFriendship and factionID and C_Reputation) then
        local isParagonFaction = C_Reputation.IsFactionParagonForCurrentPlayer or C_Reputation.IsFactionParagon
        if (isParagonFaction and isParagonFaction(factionID)) then
            local pValue, pThreshold, _, pReward = C_Reputation.GetFactionParagonInfo(factionID)
            if (pValue and pThreshold) then
                isParagon = true
                hasRewardPending = pReward
                standingText = PARAGON or "Paragon"
                min = 0
                max = pThreshold
                value = pValue % pThreshold
                colorIndex = (MAX_REPUTATION_REACTION or 8) + 1
            end
        end
    end

    -- Major / Renown (Retail)
    if (not isFriendship and not isParagon and factionID and C_Reputation.IsMajorFaction and C_Reputation.IsMajorFaction(factionID)) then
        if (C_MajorFactions and C_MajorFactions.GetMajorFactionData) then
            local majorData = C_MajorFactions.GetMajorFactionData(factionID)
            if (majorData) then
                isMajor = true
                standingText = "Renown " .. (majorData.renownLevel or "")
                min = 0
                max = majorData.renownLevelThreshold or 1
                value = majorData.renownReputationEarned or 0
                colorIndex = 5
            end
        end
    end

    if (not standingText) then
        standingText = _G["FACTION_STANDING_LABEL" .. (colorIndex or standingID)] or ""
		standingNext = _G["FACTION_STANDING_LABEL" .. ((colorIndex or standingID) + 1)]
    end

   	-- Description (when available)
	local description
	if (factionID) then
		if C_Reputation and C_Reputation.GetFactionDataByID then
			local data = C_Reputation.GetFactionDataByID(factionID)
			description = data and data.description
		elseif GetFactionInfoByID then
			description = select(2, GetFactionInfoByID(factionID))
		end
		if (description == "") then description = nil end
	end

    -- Normalize to 0 .. range for a StatusBar
    local barMin = 0
    local barMax = (max or 1) - (min or 0)
    local barValue = (value or 0) - (min or 0)

	if (barMax <= 0) then barMax = 1 end
    if (barValue < 0) then barValue = 0 end
    if (barValue > barMax) then barValue = barMax end

    local color = colorIndex and oUF.colors.reaction[colorIndex] or oUF.colors.reaction[4]
    if (isParagon) then
        color = oUF.colors.selection[oUF.Enum.SelectionType.Friend]
    end

    return {
        name = name,
        standingID = standingID,
        standingText = standingText,
		standingNext = standingNext,
        min = barMin,
        max = barMax,
        value = barValue,
        rawMin = min,
        rawMax = max,
        rawValue = value,
        color = color,
        factionID = factionID,
		factionDescription = description,
        isFriendship = isFriendship,
        isParagon = isParagon,
        isMajor = isMajor,
        hasRewardPending = hasRewardPending
    }
end

local ShowReputationTooltip = function(self)

	local info = GetTrackedStanding()
	if not info then
		return
	end

	GameTooltip_SetDefaultAnchor(GameTooltip, self)
	GameTooltip:ClearLines()

	-- Title (colored by standing)
	local color = info.color or oUF.colors.highlight
	GameTooltip:SetText(info.name, color:GetRGB())

	-- Description (when available)
	if (info.factionDescription) then
		local r, g, b = oUF.colors.offwhite:GetRGB()
		GameTooltip:AddLine(info.factionDescription, r, g, b, true)
		GameTooltip:AddLine(" ")
	end

	-- Friendship (Retail / where the API exists)
	if info.isFriendship and info.factionID and C_GossipInfo and C_GossipInfo.GetFriendshipReputation then
		local friendInfo = C_GossipInfo.GetFriendshipReputation(info.factionID)
		if friendInfo and friendInfo.friendshipFactionID and friendInfo.friendshipFactionID > 0 then
			local rankInfo = C_GossipInfo.GetFriendshipReputationRanks and C_GossipInfo.GetFriendshipReputationRanks(friendInfo.friendshipFactionID)
			if rankInfo and rankInfo.maxLevel and rankInfo.maxLevel > 0 then
				GameTooltip:SetText(info.name .. " (" .. (rankInfo.currentLevel or 0) .. " / " .. rankInfo.maxLevel .. ")", 1, 1, 1)
			end
			if friendInfo.text and friendInfo.text ~= "" then
				GameTooltip:AddLine(friendInfo.text, 1, 1, 1, true)
			end
			if friendInfo.nextThreshold then
				local current = (friendInfo.standing or 0) - (friendInfo.reactionThreshold or 0)
				local max = (friendInfo.nextThreshold or 0) - (friendInfo.reactionThreshold or 0)
				GameTooltip:AddLine((friendInfo.reaction or info.standingText) .. " (" .. BreakUpLargeNumbers(current) .. " / " .. BreakUpLargeNumbers(max) .. ")", 1, 1, 1)
				GameTooltip:AddLine(" ")
			else
				GameTooltip:AddLine(friendInfo.reaction or info.standingText, 1, 1, 1)
				GameTooltip:AddLine(" ")
			end
		end

	-- Paragon
	elseif info.isParagon then
		local progress = string.format("%s (%s / %s)", info.standingText or PARAGON or "Paragon", BreakUpLargeNumbers(info.value), BreakUpLargeNumbers(info.max))
		if info.hasRewardPending then
			progress = progress .. " |A:ParagonReputation_Bag:0:0:0:0|a"
		end
		GameTooltip:AddLine(progress, 1, 1, 1)

	-- Major / Renown
	elseif info.isMajor then
		GameTooltip:AddLine(info.standingText or "", 1, 1, 1)
		if info.value ~= info.max then
			GameTooltip:AddLine(BreakUpLargeNumbers(info.value) .. " / " .. BreakUpLargeNumbers(info.max), 1, 1, 1)
		end

	-- Standard standing
	else
		if info.value ~= info.max then
			local standing = info.standingText or ""
			local progress = BreakUpLargeNumbers and (BreakUpLargeNumbers(info.value) .. " / " .. BreakUpLargeNumbers(info.max)) or (info.value .. " / " .. info.max)
			GameTooltip:AddLine(standing .. " (" .. progress .. ")", 1, 1, 1)
		else
			GameTooltip:AddLine(info.standingText or "", 1, 1, 1)
		end
	end

	GameTooltip:Show()

	local bar = GetTooltipStatusBar()

	bar:SetMinMaxValues(0, info.max)
	bar:SetValue(info.value)

	local color = info.color or oUF.colors.offwhite
	bar:SetStatusBarColor(color:GetRGB())

	if (bar.Text) then
		bar.Text:SetText(BreakUpLargeNumbers(info.value) .. " / " .. BreakUpLargeNumbers(info.max))
	end

	bar:Show()
end

local Badge_FadeIn = function(self)
	-- continue the fade
	if (self:IsMouseOver() or self.Ring:IsMouseOver()) then
		local oldAlpha = self.Ring:GetAlpha()
		local newAlpha = oldAlpha + 1/(self.fadeInDuration/self.fadeFreq)
		if (newAlpha < 1) then
			self.Ring:SetAlpha(newAlpha)
		else
			-- goal reached, set the final alpha and cancel timer
			self.Ring:SetAlpha(1)
			self.ringFadeDirection = nil
		end
	else
		-- kill this timer and change fade direction
		self:StartFadeOut()
	end
end

local Badge_FadeOut = function(self)
	-- kill this timer and change fade direction
	if (self:IsMouseOver() or self.Ring:IsMouseOver()) then
		self:StartFadeIn()
	else
		-- continue the fade
		local oldAlpha = self.Ring:GetAlpha()
		local newAlpha = oldAlpha - 1/(self.fadeOutDuration/self.fadeFreq)
		if (newAlpha > 0) then
			self.Ring:SetAlpha(newAlpha)
		else
			-- goal reached, set the final alpha and cancel timer
			self.Ring:SetAlpha(0)
			self.Ring:Hide() -- fully hide the frame
			self:HideTooltip() -- custom tooltip, need to hide it manually
			self.ringFadeDirection = nil
			self.ringTimer:Cancel()
			self.ringTimer = nil
		end
	end
end

local Badge_StartFadeIn = function(self)
	-- check for existing timers
	if (self.ringTimer) then
		-- bail out if we already have the correct timer running
		if (self.ringFadeDirection == "IN") then
			return
		end
		-- cancel the existing wrong timer
		self.ringTimer:Cancel()
	end
	-- start a new timer
	self.ringFadeDirection = "IN"
	self.ringTimer = C_Timer.NewTicker(1/30, function() self:FadeIn() end)
end

local Badge_StartFadeOut = function(self)
	-- check for existing timers
	if (self.ringTimer) then
		-- bail out if we already have the correct timer running
		if (self.ringFadeDirection == "OUT") then
			return
		end
		-- cancel the existing wrong timer
		self.ringTimer:Cancel()
		self.ringTimer = nil
	end
	-- start a new timer
	self.ringFadeDirection = "OUT"
	self.ringTimer = C_Timer.NewTicker(1/30, function() self:FadeOut() end)
end

local Badge_ShowTooltip = function(self)
	if (GetTrackedStanding()) then
		ShowReputationTooltip(self)
	end
end

local Badge_OnEnter = function(self)
	-- check if ring is visible
	if (not self.Ring:IsShown()) then
		self.Ring:SetAlpha(0)
		self.Ring:Show()
		self:ShowTooltip()
	end
	self:StartFadeIn()
end

local Badge_OnLeave = function(self)
	if (not self:IsMouseOver() and not self.Ring:IsMouseOver()) then
		self:StartFadeOut()
		self:HideTooltip()
	end
end

local HideTooltip = function(self)
	if (GameTooltip:IsForbidden()) then return end
	GameTooltip:Hide()
end

-- Force MinimapContainer back to the "header off" layout.
-- Death (and the subsequent ghost / release path) can re-apply EditMode settings
-- or call SetHeaderUnderneath after our initial hook, shifting the map down inside the cluster.
local Minimap_ForceUpdateLayout = function()
	if (not MinimapCluster or not MinimapCluster.MinimapContainer) then return end

	MinimapCluster:SetHeaderUnderneath(false)

	-- Re-anchor the container itself so it cannot stay in the "underneath" position
	MinimapCluster.MinimapContainer:ClearAllPoints()
	MinimapCluster.MinimapContainer:SetPoint("TOP", MinimapCluster, "TOP", 10, -30)
end

-- Generate and position a tracking menu, or close the existing one.
-- *MenuUtil only ever shows ONE menu, we can't make ours unique or save it.
local Minimap_OnClick = function(owner, button)
	if (button ~= "MiddleButton") then return end

	local manager = Menu.GetManager()
	if (not manager) then return end

	if (manager:IsAnyMenuOpen()) then
		return manager:CloseMenus()
	end

	local menu = MenuUtil.CreateContextMenu(owner, MinimapCluster.Tracking.Button.menuGenerator)
	if (not menu) then return end

	local x, y = owner:GetCenter()
	local w, h = GetScreenWidth(), GetScreenHeight()
	local h1, h2, v1, v2, xOffset, yOffset

	if (y > h/2) then
		v1 = "TOP"
		v2 = "BOTTOM"
		yOffset = 24
	else
		v1 = "BOTTOM"
		v2 = "TOP"
		yOffset = -24
	end
	if (x > w/2) then
		h1 = "RIGHT"
		h2 = "LEFT"
		xOffset = 24
	else
		h1 = "LEFT"
		h2 = "RIGHT"
		xOffset = -24
	end

	menu:ClearAllPoints()
	menu:SetPoint(v1..h1, owner, v2..h2, xOffset, yOffset)

	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, "SFX")
end

MinimapModule.StyleQueueButton = function(self)
	local button = QueueStatusButton or LFGMinimapFrame or QueueStatusMinimapButton
	if (not button) then return end

	-- Flat static texture
	local customTexture = GetMedia("group-finder-eye-orange")

	-- Kill the animated eye system completely
	local eye = button.Eye or button.eye
	if (eye) then
		if (eye.StopAnimating) then eye:StopAnimating() end

		-- Hide every known eye state / glow / highlight
		local children = {
			eye.EyeInitial, eye.EyeMouseOver, eye.EyeFoundInitial, eye.EyeFoundLoop,
			eye.EyePokeInitial, eye.EyePokeLoop, eye.EyePokeEnd, eye.EyeSearchingLoop,
			eye.GlowBackLoop, eye.GlowFront, eye.CircShine
		}
		for _, child in ipairs(children) do
			if (child) then
				child:Hide()
				if (child.StopAnimating) then child:StopAnimating() end
				-- also hide any nested textures that might still show
				if (child.GetRegions) then
					for _, region in ipairs({child:GetRegions()}) do
						if (region.Hide) then region:Hide() end
					end
				end
			end
		end

		-- Stop highlight animation if present
		if (button.EyeHighlightAnim) then
			button.EyeHighlightAnim:Stop()
		end

		-- Prevent Blizzard from restarting the animations
		if (not eye.AzeriteHooked) then
			for k, v in pairs(eye) do
				if type(v) == "function" and k:find("^Start") then
					hooksecurefunc(eye, k, function(self)
						if self.StopAnimating then self:StopAnimating() end
					end)
				end
			end
			eye.AzeriteHooked = true
		end

		eye:Hide()
	end

	-- Classic-style eye texture
	if (button.eye and button.eye.Texture) then
		button.eye.Texture:Hide()
	end

	-- Hide common border / icon frames
	local toHide = { button.Border, button.Icon, button.texture, button.Background }
	for _, frame in ipairs(toHide) do
		if frame and frame.Hide then frame:Hide() end
	end

	-- Create (or reuse) our own static texture as the only visible art
	if (not button.AzeriteQueueIcon) then
		local tex = button:CreateTexture(nil, "ARTWORK", nil, 2)
		tex:SetPoint("CENTER", button, "CENTER")
		tex:SetTexture(customTexture)
		tex:SetSize(56,56)
		button.AzeriteQueueIcon = tex
	end
	button.AzeriteQueueIcon:Show()
end

MinimapModule.StyleMinimap = function(self)

	local UIHider = CreateFrame("Frame")
	UIHider:Hide()

	-- hide the clutter
	for _,element in next, {
		MinimapCluster.BorderTop, -- Retail
		MinimapCluster.DielFrame, -- Forever (contains day/night indicator)
		MinimapCluster.IndicatorFrame, -- Retail (MailFrame)
		MinimapCluster.Tracking,
		MinimapCluster.ZoneTextButton,
		Minimap.ZoomIn,
		Minimap.ZoomOut,
		MinimapCompassTexture,
		MinimapCompassTextureUnderlay, -- Forever
		AddonCompartmentFrame,
		GameTimeFrame,
		TimeManagerClockButton
	} do
		if (element) then
			element:SetParent(UIHider)
		end
	end

	-- Retail / Forever
	local contextMenuClicker = CreateFrame("Button", nil, Minimap)
	contextMenuClicker:SetAllPoints(Minimap)
	contextMenuClicker:SetFrameLevel(Minimap:GetFrameLevel() + 1)
	contextMenuClicker:EnableMouse(true)
	contextMenuClicker:RegisterForClicks("MiddleButtonUp")
	contextMenuClicker:SetPropagateMouseMotion(true)
	contextMenuClicker:SetPassThroughButtons("LeftButton", "RightButton", "Button4", "Button5")
	contextMenuClicker:SetScript("OnClick", Minimap_OnClick)

	-- Style the queue button
	self:StyleQueueButton()

	if (QueueStatusButton) then
		-- Avoid duplicate tooltips when hovering the PvP Eye
		self:HookScript(QueueStatusButton, "OnEnter", HideTooltip)

		-- Add an extra hook for the styling. Doesn't exist in Forever.
		if (QueueStatusButton.Update) then
			self:SecureHook(QueueStatusButton, "Update", "StyleQueueButton")
		end
	end

	-- Avoid duplicate tooltips when hovering the PvP Eye
	if (QueueStatusFrame) then
		self:HookScript(QueueStatusFrame, "OnShow", HideTooltip)
	end

	-- hide various banners and retail buttons too? figure out what they are!

	-- create our custom border
	local borderFrame = CreateFrame("Frame", nil, Minimap)
	borderFrame:SetFrameLevel(Minimap:GetFrameLevel() + 10)
	borderFrame:SetAllPoints(Minimap)

	local borderTexture = borderFrame:CreateTexture(nil, "BORDER", nil, 5)
	borderTexture:SetTexture(GetMedia("minimap-border"))
	borderTexture:SetVertexColor(192/255, 192/255, 192/255)
	borderTexture:SetPoint("CENTER", -2, 0)
	borderTexture:SetSize(350,350) -- 404 actually, but that's big.

	-- Readjust stock coordinate text to match classic azerite position and size
	local coords = MinimapCluster.MinimapContainer.PlayerCoords -- Only in Forever (+Retail now)
	coords:ClearAllPoints()
	coords:SetPoint("BOTTOM", Minimap, "BOTTOM", 1, 24)

	local msg = coords.CoordText
	msg:SetFontObject(GetFont(11, true))
	msg:SetTextColor(oUF.colors.offwhite:GetRGB())
	msg:SetAlpha(.66)

	local holder = msg:GetParent()
	holder:SetParent(Minimap)

	-- get this out of the way
	MinimapCluster:EnableMouse(false)
	MinimapCluster:SetFrameLevel(1)

	-- Make the scalar rings slightly less horrible
	-- Also attempt to fix the outer blob ring appearing outside
	-- of the map bounds when having a rotating minimap.
	-- *this still doesn't work?
	safecall(Minimap, "SetQuestBlobRingScalar", 0) -- quests
	safecall(Minimap, "SetQuestBlobRingAlpha", 0)
	safecall(Minimap, "SetArchBlobRingScalar", 0) -- archeology
	safecall(Minimap, "SetArchBlobRingAlpha", 0)
	safecall(Minimap, "SetTaskBlobRingScalar", 0) -- tasks / world quests
	safecall(Minimap, "SetTaskBlobRingAlpha", 0)

	-- these show outside the map when having a rotating map.
	-- this is a blizzard bug, and not something we currently can fix.
	if (GetCVarBool("rotateMinimap")) then
		safecall(Minimap, "SetQuestBlobOutsideAlpha", 0)
		safecall(Minimap, "SetArchBlobOutsideAlpha", 0)
		safecall(Minimap, "SetTaskBlobOutsideAlpha", 0)
	end

	Minimap_ForceUpdateLayout()

	-- Re-apply after Blizzard itself changes the header setting.
	if (MinimapCluster and MinimapCluster.SetHeaderUnderneath) then
		self:SecureHook(MinimapCluster, "SetHeaderUnderneath", function()
			C_Timer.After(0, Minimap_ForceUpdateLayout)
		end)
	end

	-- XP bar
	------------------------------------------
	-- badge showing xp percent with hover functionality to show bars
	local badge = CreateFrame("Frame", nil, Minimap)
	badge:SetFrameStrata("HIGH")
	badge:SetFrameLevel(Minimap:GetFrameLevel() + 50)
	badge:SetSize(50, 50)
	badge:SetPoint("CENTER", Minimap, "BOTTOM", 2, -6*.9)
	badge.fadeInDuration = .3
	badge.fadeOutDuration = .1
	badge.fadeFreq = 1/30
	badge.ringTimer = nil
	badge.ringFadeDirection = nil

	-- badge backdrop
	local badgeBackdrop = badge:CreateTexture(nil, "BACKGROUND", nil, 1)
	badgeBackdrop:SetSize(90, 90)
	badgeBackdrop:SetPoint("CENTER", 0, 4)
	badgeBackdrop:SetTexture(GetMedia("point_plate"))
	badgeBackdrop:SetVertexColor(oUF.colors.ui:GetRGB())

	-- badge value showing percentage towards next level
	local badgeValue = badge:CreateFontString(nil, "OVERLAY", nil, 1)
	badgeValue:SetFontObject(GetFont(12, true)) -- 15
	badgeValue:SetPoint("CENTER", 1, 4)
	badgeValue:SetJustifyH("CENTER")
	badgeValue:SetJustifyV("MIDDLE")
	badgeValue:SetTextColor(oUF.colors.ui:GetRGB())
	badgeValue:SetAlpha(.75)

	-- ringframe containing backdrops and bars
	local ring = CreateFrame("Frame", nil, badge)
	ring:SetFrameStrata("MEDIUM")
	ring:SetSize(182, 182)
	ring:SetPoint("CENTER", Minimap, "CENTER", 0, -2)
	ring:SetAlpha(0)
	ring:EnableMouse(true) -- avoid tooltips from map icons
	ring:Hide()

	-- ringframe backdrop
	local ringBackdrop = ring:CreateTexture(nil, "BACKGROUND", nil, 1)
	ringBackdrop:SetSize(352, 352)
	ringBackdrop:SetPoint("CENTER", -1, 0)
	ringBackdrop:SetTexture(GetMedia("minimap-onebar-backdrop"))
	ringBackdrop:SetVertexColor(oUF.colors.ui:GetRGB())

	-- xp bar
	local xp = LibSpinBar:CreateSpinBar(addonName.."XPBar", ring)
	xp:SetFrameLevel(ring:GetFrameLevel() + 5)
	xp:SetPoint("CENTER", -1, 1)
	xp:SetSize(182,182)
	xp:SetStatusBarTexture(GetMedia("minimap-bars-single"))
	xp:SetSparkOffset(-1/10) -- offset in degrees from the end of the bar to the spark
	xp:SetSparkInset(17) -- distance from outer diameter to start of spark
	xp:SetSparkSize(24,34) -- width = thickness along ring bar, height = length across
	xp:SetSparkFlash(nil, nil, 1, 1)
	xp:SetSparkBlendMode("ADD")
	xp:SetClockwise(true)
	xp:SetDegreeOffset(256) -- offset from top center in degrees to the start of the ring bar
	xp:SetDegreeSpan(332) -- degrees of the circle covered by the bar

	-- xp rested bonus bar
	local rested = LibSpinBar:CreateSpinBar(addonName.."XPBar", ring)
	rested:SetFrameLevel(ring:GetFrameLevel() + 2)
	rested:SetPoint("CENTER", -1, 1)
	rested:SetSize(182,182)
	rested:SetStatusBarTexture(GetMedia("minimap-bars-single"))
	rested:SetStatusBarColor(oUF.colors.restedBonus:GetRGB())
	rested:SetSparkOffset(-1/10) -- offset in degrees from the end of the bar to the spark
	rested:SetSparkInset(17) -- distance from outer diameter to start of spark
	rested:SetSparkSize(24,34) -- width = thickness along ring bar, height = length across
	rested:SetSparkFlash(nil, nil, 1, 1)
	rested:SetSparkBlendMode("ADD")
	rested:SetClockwise(true)
	rested:SetDegreeOffset(256) -- offset from top center in degrees to the start of the ring bar
	rested:SetDegreeSpan(332) -- degrees of the circle covered by the bar

	-- xp value text
	local ringValue = ring:CreateFontString(nil, "OVERLAY", nil, 1)
	ringValue:SetFontObject(GetFont(24, true))
	ringValue:SetPoint("CENTER", 0, 1)
	ringValue:SetJustifyH("CENTER")
	ringValue:SetJustifyV("MIDDLE")
	ringValue:SetTextColor(oUF.colors.ui:GetRGB())

	-- xp description text
	local ringDescription = ring:CreateFontString(nil, "OVERLAY", nil, 1)
	ringDescription:SetFontObject(GetFont(12, true))
	ringDescription:SetPoint("CENTER", 0, -16)
	ringDescription:SetWidth(90) -- uh
	ringDescription:SetJustifyH("CENTER")
	ringDescription:SetJustifyV("MIDDLE")
	ringDescription:SetTextColor(oUF.colors.quest.gray:GetRGB())

	self.XP = xp
	self.XP.Rested = rested
	self.XP.Description = ringDescription
	self.XP.Value = ringValue

	self.Badge = badge
	self.Badge.Backdrop = badgeBackdrop
	self.Badge.Value = badgeValue
	self.Badge.Ring = ring
	self.Badge.Ring.Backdrop = ringBackdrop

	self.Badge.FadeIn = Badge_FadeIn
	self.Badge.FadeOut = Badge_FadeOut
	self.Badge.StartFadeIn = Badge_StartFadeIn
	self.Badge.StartFadeOut = Badge_StartFadeOut
	self.Badge.ShowTooltip = Badge_ShowTooltip
	self.Badge.HideTooltip = HideTooltip

	self.Badge:SetScript("OnEnter", Badge_OnEnter)
	self.Badge:SetScript("OnLeave", Badge_OnLeave)

	self:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED", "OnEvent")
	if (ns.WoWMainline) then
		self:RegisterEvent("ENABLE_XP_GAIN", "OnEvent")
		self:RegisterEvent("DISABLE_XP_GAIN", "OnEvent")
	end
	self:RegisterEvent("LFG_QUEUE_STATUS_UPDATE", "OnEvent")
	self:RegisterEvent("LFG_UPDATE", "OnEvent")
	if (C_MajorFactions) then
		self:RegisterEvent("MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "OnEvent")
		self:RegisterEvent("MAJOR_FACTION_UNLOCKED", "OnEvent")
	end
	self:RegisterEvent("PLAYER_ALIVE", "OnEvent")
	self:RegisterEvent("PLAYER_DEAD", "OnEvent")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEvent")
	self:RegisterEvent("PLAYER_LEVEL_UP", "OnEvent")
	self:RegisterEvent("PLAYER_LOGIN", "OnEvent")
	self:RegisterEvent("PLAYER_UNGHOST", "OnEvent")
	self:RegisterEvent("PLAYER_XP_UPDATE", "OnEvent")
	self:RegisterEvent("UPDATE_BATTLEFIELD_STATUS", "OnEvent")
	self:RegisterEvent("UPDATE_EXHAUSTION", "OnEvent")
	self:RegisterEvent("UPDATE_FACTION", "OnEvent")
	self:RegisterEvent("ZONE_CHANGED_NEW_AREA", "OnEvent")

end

MinimapModule.QueueMinimapLayoutUpdate = function(self, event)
	if (event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST") then
		-- Death path can fire more than once; one short extra delay is enough
		Minimap_ForceUpdateLayout()
		C_Timer.After(.25, Minimap_ForceUpdateLayout)
	else
		C_Timer.After(.1, Minimap_ForceUpdateLayout)
	end
end

MinimapModule.UpdateReputation = function(self, event, ...)
    local info = GetTrackedStanding()
	if (not info) then
		if (self.userDisabledXP) or (self.playerLevel and self.playerLevel >= GetMaxPlayerLevel()) then
			self.Badge:Hide()
		end
		return
	end

	if (not self.Badge:IsShown()) then
		self.Badge:Show()
	end

	local r, g, b = info.color:GetRGB()

	self.XP:SetMinMaxValues(info.min, info.max)
	self.XP:SetValue(info.value)
	self.XP:SetStatusBarColor(r, g, b)
	self.XP.Rested:Hide()

	if (info.standingNext and info.standingNext ~= info.standingText) then
		self.XP.Value:SetFormattedText("%s", ns.AbbreviateNumbers(info.max - info.value))
		self.XP.Description:SetFormattedText(info.standingNext and string.format("to %s", info.standingNext))
	else
		self.XP.Value:SetFormattedText("%s", ns.AbbreviateNumbers(info.value))
		self.XP.Description:SetFormattedText(info.standingText)
	end
	self.XP.Value:SetTextColor(r, g, b)
	self.Badge.Value:SetTextColor(r, g, b) -- might need to brighten this up

	local perc = math.floor(info.value/info.max*100)
	if (perc > 0) then
		if (ns.WoWCamelot and info.standingID == 8 and info.value >= 999 and info.max == 1000) then
			self.Badge.Value:SetText("|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:16:16|t")
		else
			self.Badge.Value:SetFormattedText("%.0f", perc)
		end
	else
		self.Badge.Value:SetText("*")
	end
end

MinimapModule.UpdateXP = function(self, event, ...)
	if (event == "PLAYER_LEVEL_UP") then
		self.playerLevel = ...
	end
	if (not self.playerLevel) then
		self.playerLevel = UnitLevel("player")
	end

	if (GetTrackedStanding()) then
		return
	end

	-- At max level, just completely disable the widget
	if (self.playerLevel >= GetMaxPlayerLevel()) then
		self.Badge:Hide() -- all other frames are parented to this

		-- kill off events, we don't need them anymore
		self:UnregisterEvent("PLAYER_ENTERING_WORLD", "UpdateXP")
		self:UnregisterEvent("PLAYER_XP_UPDATE", "UpdateXP")
		self:UnregisterEvent("PLAYER_LEVEL_UP", "UpdateXP")
		self:UnregisterEvent("UPDATE_EXHAUSTION", "UpdateXP")

		-- Only exists in Retail
		if (ns.WoWMainline) then
			self:UnregisterEvent("ENABLE_XP_GAIN", "UpdateXP")
			self:UnregisterEvent("DISABLE_XP_GAIN", "UpdateXP")
		end

		return
	end

	-- xp gains are disabled by the user
	if (event == "DISABLE_XP_GAIN" or IsXPUserDisabled()) then
		self.userDisabledXP = true
		self.Badge:Hide()

		-- kill off xp tracking events
		self:UnregisterEvent("PLAYER_ENTERING_WORLD", "UpdateXP")
		self:UnregisterEvent("PLAYER_XP_UPDATE", "UpdateXP")
		self:UnregisterEvent("PLAYER_LEVEL_UP", "UpdateXP")
		self:UnregisterEvent("UPDATE_EXHAUSTION", "UpdateXP")

		return
	end

	-- xp gains are enabled by the user
	if (event == "ENABLE_XP_GAIN" and self.userDisabledXP) then
		self.userDisabledXP = nil

		-- register tracking events
		self:RegisterEvent("PLAYER_ENTERING_WORLD", "UpdateXP")
		self:RegisterEvent("PLAYER_XP_UPDATE", "UpdateXP")
		self:RegisterEvent("PLAYER_LEVEL_UP", "UpdateXP")
		self:RegisterEvent("UPDATE_EXHAUSTION", "UpdateXP")

		-- enable the badge
		--self.Badge:Show()
	end

	if (not self.Badge:IsShown()) then
		self.Badge:Show()
	end

	local current = UnitXP("player")
    local max = UnitXPMax("player")
    local rested = GetXPExhaustion() or 0
	local r, g, b, rR, rG, rB

	if (rested > 0) then
		r, g, b = oUF.colors.rested:GetRGB()
		rR, rG, rB = oUF.colors.restedValue:GetRGB()
	else
		r, g, b = oUF.colors.xp:GetRGB()
		rR, rG, rB = oUF.colors.xpValue:GetRGB()
	end

	self.XP:SetMinMaxValues(0, max)
	self.XP:SetValue(current)
	self.XP:SetStatusBarColor(r, g, b)

	local restedShown = self.XP.Rested:IsShown()

	if (rested > 0) then
		self.XP.Rested:SetMinMaxValues(0, max, not restedShown)
		self.XP.Rested:SetValue(math.min(max, current + rested), not restedShown)
		if (not restedShown) then
			self.XP.Rested:Show()
		end
	else -- if (restedShown) then
		self.XP.Rested:Hide()
		self.XP.Rested:SetValue(0, true)
		self.XP.Rested:SetMinMaxValues(0, 1, true)
	end

	self.XP.Value:SetFormattedText("%s", ns.AbbreviateNumbers(max-current))
	self.XP.Description:SetFormattedText(L["to level %s"], self.playerLevel + 1)
	self.XP.Value:SetTextColor(r, g, b)
	self.Badge.Value:SetTextColor(rR, rG, rB)

	local perc = math.floor(current/max*100)
	if (perc > 0) then
		self.Badge.Value:SetFormattedText("%.0f", perc)
	else
		self.Badge.Value:SetText(XP)
	end
end

MinimapModule.OnEvent = function(self, event, ...)
	if (event == "EDIT_MODE_LAYOUTS_UPDATED") then
		self:QueueMinimapLayoutUpdate(event, ...)

	elseif (event == "ENABLE_XP_GAIN") then
		self:UpdateXP(event, ...)

	elseif (event == "DISABLE_XP_GAIN") then
		self:UpdateXP(event, ...)

	elseif (event == "LFG_UPDATE") then
		self:StyleQueueButton()

	elseif (event == "LFG_QUEUE_STATUS_UPDATE") then
		self:StyleQueueButton()

	elseif (event == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED") then
		self:UpdateReputation(event, ...)

	elseif (event == "MAJOR_FACTION_UNLOCKED") then
		self:UpdateReputation(event, ...)

	elseif (event == "PLAYER_ALIVE") then
		self:QueueMinimapLayoutUpdate(event, ...)

	elseif (event == "PLAYER_DEAD") then
		self:QueueMinimapLayoutUpdate(event, ...)

	elseif (event == "PLAYER_ENTERING_WORLD") then
		self:QueueMinimapLayoutUpdate(event, ...)
		self:UpdateXP(event, ...)
		self:UpdateReputation(event, ...)

	elseif (event == "PLAYER_LEVEL_UP") then
		self:UpdateXP(event, ...)

	elseif (event == "PLAYER_LOGIN") then
		self:StyleQueueButton()

	elseif (event == "PLAYER_UNGHOST") then
		self:QueueMinimapLayoutUpdate(event, ...)

	elseif (event == "PLAYER_XP_UPDATE") then
		self:UpdateXP(event, ...)

	elseif (event == "UPDATE_BATTLEFIELD_STATUS") then
		self:StyleQueueButton()

	elseif (event == "UPDATE_EXHAUSTION") then
		self:UpdateXP(event, ...)

	elseif (event == "UPDATE_FACTION") then
		self:UpdateXP(event, ...)
		self:UpdateReputation(event, ...)

	elseif (event == "ZONE_CHANGED_NEW_AREA") then
		self:QueueMinimapLayoutUpdate(event, ...)
	end
end

-- This is called by the options menu on settings changes,
-- and by the modules themselves on enabling.
MinimapModule.UpdateSettings = function(self)
end

-- This is called by the addon on full profile changes,
-- and should call a full settings update.
MinimapModule.RefreshConfig = function(self)
	self:UpdateSettings()
end

MinimapModule.OnInitialize = function(self)
	self.db = ns.db:RegisterNamespace("Minimap", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")
end

MinimapModule.OnEnable = function(self)
	self:StyleMinimap()
end
