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

local Tooltips = ns:NewModule("Tooltips", nil, "LibMoreEvents-1.0", "AceHook-3.0")

local IN_ARENA, IN_BATTLEGROUND

-- Declare module defaults
local defaults = { profile = {
	enable = true,
	classColorNames = true,
	classColorHealthBar = true
}}

-- Set once. Stops Blizzard from overwriting the color with green.
if (GameTooltipStatusBar) then
	GameTooltipStatusBar.lockColor = true
end

local GetUnitNameColor = function(unit)
	if (UnitIsPlayer(unit)) then
		local _, class = UnitClass(unit)
		if (class) then
			local color
			if (C_ClassColor and C_ClassColor.GetClassColor) then
				color = C_ClassColor.GetClassColor(class)
			elseif (not issecretvalue or not issecretvalue(class)) then
				color = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
			end
			if (color) then
				if (color.GetRGB) then
					return color:GetRGB()
				else
					return color.r, color.g, color.b
				end
			end
		end
	end

	local r, g, b = UnitSelectionColor(unit, true)
	if (r) then
		return r, g, b
	end

	return 0, 1, 0
end

local GameTooltip_ColorizeNameAndBar = function(tooltip)

	-- Leave Blizzard compact frame tooltips alone in BGs
	local owner = tooltip:GetOwner()
	if ((IN_BATTLEGROUND or IN_ARENA) and (owner and owner.unit and owner.displayedUnit and owner.healthBar)) then
		local name = owner:GetName()
		if (name and (string.match(name, "^CompactRaid") or string.match(name, "^CompactParty"))) then
			GameTooltipStatusBar:SetStatusBarColor(0, 1, 0) -- reset healthbar color
			return
		end
	end

	-- This fires for hostile players and NPCs in Battlegrounds.
	local _, unit = tooltip:GetUnit()
	if (not unit or issecretvalue(unit)) then
		GameTooltipStatusBar:SetStatusBarColor(0, 1, 0) -- reset healthbar color
		return
	end

	local r, g, b

	if (UnitIsPlayer(unit)) then
		-- Players: force class color on both name and bar
		r, g, b = GetUnitNameColor(unit)
		if (r) then
			local nameText = _G[tooltip:GetName().."TextLeft1"]
			if (nameText) then
				nameText:SetTextColor(r, g, b)
			end
			GameTooltipStatusBar:SetStatusBarColor(r, g, b)
		end
	else
		-- NPCs: copy the color Blizzard already applied to the name
		local nameText = _G[tooltip:GetName().."TextLeft1"]
		if (nameText) then
			local nr, ng, nb = nameText:GetTextColor() -- doesn't really work if the color is encoded in the string
			if (nr and not (issecretvalue(nr))) then -- this is the secrecy we must be careful with
				r, g, b = nr, ng, nb
			end
		end

		-- Fallback if name color is unavailable or secret
		if (not r) then
			r, g, b = GetUnitNameColor(unit)
		end

		if (r) then -- can be secret, but doesn't appear to bug out used this way.
			GameTooltipStatusBar:SetStatusBarColor(r, g, b)
		end
	end
end

local StyleTooltip = function(tooltip)
	if (not tooltip or tooltip:IsForbidden()) then
		return
	end

	-- Avoid touching geometry when the tooltip metrics are secret
	if (issecretvalue(tooltip:GetWidth())) then
		return
	end

	local nineSlice = tooltip.NineSlice
	if (not nineSlice) then
		return
	end

	-- Darker background (near-black with slight blue-gray)
	nineSlice:SetCenterColor(.05, .05, .15, .96)

	-- Darker, more neutral border (instead of the bright gold)
	nineSlice:SetBorderColor(.45, .45, .55, 1)

	-- Optional: hide any overlay textures Forever may add
	if (tooltip.TopOverlay) then
		tooltip.TopOverlay:Hide()
	end
	if (tooltip.BottomOverlay) then
		tooltip.BottomOverlay:Hide()
	end

end

Tooltips.StyleGameTooltip = function(self)

	-- We'd like a few more here, but secrecy made it all so hush-hush
	for tooltipName in next,{
		ItemRefTooltip = true,
		ShoppingTooltip1 = true,
		ShoppingTooltip2 = true,
		GameTooltip = true
	} do
		local tooltip = _G[tooltipName]
		if (tooltip) then
			-- Secure hooks run after the original and do not leave the
			-- execution tainted for subsequent Blizzard work.
			self:SecureHookScript(tooltip, "OnShow", StyleTooltip)
			self:SecureHookScript(tooltip, "OnTooltipCleared", StyleTooltip)
		end
	end

	-- Also catch the common style reset path
	if (SharedTooltip_SetBackdropStyle) then
		self:SecureHook("SharedTooltip_SetBackdropStyle", StyleTooltip)
	end

	-- Put the statusbar inside the tooltip. It's cleaner. 
	if (GameTooltipStatusBar) then
		GameTooltipStatusBar:SetHeight(2)
		GameTooltipStatusBar:ClearAllPoints()
		GameTooltipStatusBar:SetPoint("BOTTOMLEFT", GameTooltip, "BOTTOMLEFT", 6, 5)
		GameTooltipStatusBar:SetPoint("BOTTOMRIGHT", GameTooltip, "BOTTOMRIGHT", -6, 5)
	end

	-- Style the Forever/Mainline unit frame aura tooltip
	-- *tooltip is still hidden, we can't access methods directly, just this.
	if (AuraContainerInbound and AuraContainerInbound.SetTooltipBackdrop) then 
		AuraContainerInbound.SetTooltipBackdrop({
			backdropInfo = {
				bgFile = [[Interface\Tooltips\UI-Tooltip-Background]],
				edgeFile = [[Interface\Tooltips\UI-Tooltip-Border]],
				edgeSize = 12,
			},
			borderColor = CreateColor(.45, .45, .55, 1),
			centerColor = CreateColor(.05, .05, .15, .96),
		})
	end

	-- Modern (Retail / Forever / most current Classic clients)
	if (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall) then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, GameTooltip_ColorizeNameAndBar)
	else
		GameTooltip:HookScript("OnTooltipSetUnit", GameTooltip_ColorizeNameAndBar)
	end
end

Tooltips.OnEvent = function(self, event)
	if (event == "PLAYER_ENTERING_WORLD") then
		local _, instanceType = IsInInstance()
		IN_BATTLEGROUND = instanceType == "pvp" or C_PvP.IsBattleground() or nil
		IN_ARENA = instanceType == "arena" or C_PvP.IsArena() or nil -- no idea if there are restrictions here
	end
end

-- This is called by the options menu on settings changes,
-- and by the modules themselves on enabling.
Tooltips.UpdateSettings = function(self)
end

-- This is called by the addon on full profile changes,
-- and should call a full settings update.
Tooltips.RefreshConfig = function(self)
	self:UpdateSettings()
end

Tooltips.OnInitialize = function(self)
	self.db = ns.db:RegisterNamespace("Tooltips", defaults)
	self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")
end

Tooltips.OnEnable = function(self)
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "OnEvent")
	self:StyleGameTooltip()
end
