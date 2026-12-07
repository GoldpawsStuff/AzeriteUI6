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
local addonTitle = C_AddOns.GetAddOnMetadata(addonName, "Title")

local L = LibStub("AceLocale-3.0"):GetLocale((...))
local LibDeflate = LibStub("LibDeflate") -- intended for profile sharing later on. TODO!

ns = LibStub("AceAddon-3.0"):NewAddon(ns, addonName, "AceConsole-3.0", "AceTimer-3.0", "LibMoreEvents-1.0", "AceSerializer-3.0", "LibMovableFrames-1.0", "LibFadingFrames-1.0")
ns.callbacks = LibStub("CallbackHandler-1.0"):New(ns, nil, nil, false)
ns.Reload = C_UI and C_UI.Reload or ReloadUI

-- Changing this number forces a full settings reset.
ns.SETTINGS_VERSION = -1 

-- WoW client version
local buildVersion, buildNumber, buildDate, interfaceVersion = GetBuildInfo()
ns.WoWBuild = tonumber(buildNumber) -- numerical build number for pure larger than/smaller than comparisons
ns.WoWVersion = interfaceVersion -- patch build version as number

-- Flags to check for minimum version, useful for big API changes
ns.WoW12 = (ns.WoWVersion >= 120000) -- secrecy expansion
ns.WoW13 = (ns.WoWVersion >= 130000) -- future expansion

-- Flavor Flags. Say that fifteen times fast. 
ns.WoWMainline = (WOW_PROJECT_ID == WOW_PROJECT_MAINLINE) -- Retail
ns.WoWCamelot = (WOW_PROJECT_ID == WOW_PROJECT_CAMELOT) -- Forever
ns.WoWVanilla = (WOW_PROJECT_ID == WOW_PROJECT_CLASSIC) -- Classic Era, SoD, SoM and Hardcore versions
ns.WoWTBC = (WOW_PROJECT_ID == WOW_PROJECT_BURNING_CRUSADE_CLASSIC) -- TBC Classic Anniversary
ns.WoWWrath = (WOW_PROJECT_ID == WOW_PROJECT_WRATH_CLASSIC) -- Wrath of the Lich King Classic
ns.WoWCata = (WOW_PROJECT_ID == WOW_PROJECT_CATACLYSM_CLASSIC) -- Cataclysm Classic
ns.WoWMists = (WOW_PROJECT_ID == WOW_PROJECT_MISTS_CLASSIC) -- Mists of Pandaria Classic

-- Only useful when moving from Midnight to the next expansion
ns.WoWMidnight = (ns.WoW12 and not ns.WoW13) -- Retail changes, Midnight is a specific version

-- Seasonal Classic Realm Flags
local seasonID = C_Seasons and C_Seasons.GetActiveSeason()

-- Classic Era Season of Discovery realms
ns.WoWSoD = (seasonID == Enum.SeasonID and Enum.SeasonID.SeasonOfDiscovery) 

-- Classic Era Hardcore realms
ns.WoWVanillaHardcore = (seasonID == Enum.SeasonID and Enum.SeasonID.Hardcore) 

-- Classic Era Anniversary Hardcore realms
-- *Unlike the regular Anniversary realm, these ones stayed at Classic Era level and did not progress to TBC
ns.WoWVanillaAnniversaryHardcore = (seasonID == Enum.SeasonID and Enum.SeasonID.FreshHardcore) 

-- Tinkerers rejoyce!
-- *We give public access through the WoW API, but adding this global for convenience.
_G[addonName] = ns

-- Saved variables globals
-- *note we have to check for existence, 
--  as the addon is set to load variables before running,
--  so we'll constantly overwrite with the defaults if not.
_G.AzeriteUI6_DB = _G.AzeriteUI6_DB or {} -- handled by AceDB
_G.AzeriteUI6_Positions_DB = _G.AzeriteUI6_Positions_DB or {} -- handled by us

-- Addon defaults (just the core)
local defaults = { 
	char = {
		profile = nil,
		showStartupMessage = true
	},
	global = {
		version = -1
	},
	profile = {} 
}

-- Addon options menu
local options = {
	type = "group",
	name = addonTitle,
	childGroups = "select",
	args = {
		description = {
			type = "description",
			name = L["Choose a section on the left."],
			fontSize = "medium",
			order = 1
		}
	}
}

ns.exportableSettings, ns.exportableLayouts = {}, {}

local seen = {}
local function ApplyModernControls(tbl)
	if (type(tbl) ~= "table") then return end
	if (seen[tbl]) then return tbl end

	seen[tbl] = true

	if (tbl.type and not tbl.dialogControl) then
		if (tbl.type == "toggle") then
			if (tbl.indented) then
				tbl.dialogControl = (ns.WoWMainline or ns.WoWCamelot) and "ModernCheckBoxIndented" or nil -- nil out for incompatible clients
				tbl.indented = nil -- remove so Ace3 never sees it
			else
				tbl.dialogControl = (ns.WoWMainline or ns.WoWCamelot) and "ModernCheckBox" or nil
			end
		elseif (tbl.type == "range") then
			tbl.dialogControl = (ns.WoWMainline or ns.WoWCamelot) and "ModernSlider" or nil
		elseif (tbl.type == "select" or tbl.type == "multiselect") then
			tbl.dialogControl = (ns.WoWMainline or ns.WoWCamelot) and "ModernDropdown" or nil
		elseif (tbl.type == "execute") then
			tbl.dialogControl = (ns.WoWMainline or ns.WoWCamelot) and "ModernButton" or nil
		end
	end

	for _, child in pairs(tbl) do
		if (type(child) == "table") then
			ApplyModernControls(child, seen)
		end
	end

	return tbl
end

-- Generate the options menu
ns.GenerateOptions = function(self)
	local AceConfig = LibStub("AceConfig-3.0")
	local AceConfigDialog = LibStub("AceConfigDialog-3.0")
	local AceDBOptions = LibStub("AceDBOptions-3.0")

	local modernControls = {
		toggle = "ModernCheckBox",
		range  = "ModernSlider",
		select = "ModernDropdown",
	}

	-- register the full options table
	self:RegisterOptionsTable(addonName, options)
	self.categoryID = select(2, AceConfigDialog:AddToBlizOptions(addonName, addonTitle))

	-- iterate submodules to get a list of titles
	local subModules, subModuleNames = {}, {}
	for name, module in self:IterateModules() do
		if (module.GetOptions and module:IsEnabled()) then
			local moduleOptions = module:GetOptions()
			if (moduleOptions) then
				subModules[name] = module
				subModuleNames[#subModuleNames + 1] = name
			end
		end
	end

	-- sort the title listing relative to 'order' fields, if they exist
	table.sort(subModuleNames, function(a,b) 
		-- Technically risky to assume a module exists before calling member methods,
		-- but we literally verified this about 11 lines before this, so we're good.
		local orderA = self:GetModule(a):GetOptions().order
		local orderB = self:GetModule(b):GetOptions().order
		if (orderA and orderB) then
			return orderA < orderB 
		end
	end)

	-- add submodules in alphanumerical order
	for i = 1,#subModuleNames do
		local name = subModuleNames[i]
	
		local module = subModules[name]
		local moduleOptions = module:GetOptions()
		moduleOptions.dialogHidden = true

		local menuName = moduleOptions.arg and moduleOptions.arg.menuName or moduleOptions.name
	
		local moduleAppName = addonName .. "_" .. name

		self:RegisterOptionsTable(moduleAppName, moduleOptions)
		self:AddToBlizOptions(moduleAppName,  menuName or name, addonTitle)
	end

	-- add profiles, etc.
	local profiles = AceDBOptions:GetOptionsTable(self.db)
	local args = {}
	for key, option in pairs(profiles.args) do
		local copy = {}
		for k, v in pairs(option) do
			copy[k] = v
		end
		args[key] = copy
	end
	profiles.args = args
	profiles.dialogHidden = true
	profiles.order = 10000 -- this doesn't really matter here, does it? Order is by registration, in our case.

	self:RegisterOptionsTable(addonName .. "_Profiles", profiles)
	self:AddToBlizOptions(addonName .. "_Profiles", "Profiles", addonTitle)
end

ns.RegisterOptionsTable = function(self, appName, options, slashcmd)
	return LibStub("AceConfig-3.0"):RegisterOptionsTable(appName, ApplyModernControls(options), slashcmd)
end

ns.RefreshOptionsTable = function(self, reason)
	LibStub("AceConfigRegistry-3.0"):NotifyChange(addonName)
end

ns.AddToBlizOptions = function(self, appName, name, parent, ...)
	return LibStub("AceConfigDialog-3.0"):AddToBlizOptions(appName, name, parent, ...)
end

ns.OpenOptions = function(self)
	if (self.categoryID) then
		Settings.OpenToCategory(self.categoryID)
	end
end

ns.HideClutter = function(self)
	-- Bail out if known button managers are loaded.
	for _,addon in next,{
		"Halo",
		"HidingBar",
		"Leatrix_Plus",
		"MBB",
		"MinimapButtonBag",
		"MinimapButtonButton",
		"MinimapButtonHub",
		"MinimapButtons",
		"MinimapButtonStash",
		"MinimapButtonTray",
		"MinimapOrganizer",
		"MiniMapp_Store",
		"PeaversMiniMap",
		"SexyMap",
		"TidyButtons"
	} do
		if (C_AddOns.GetAddOnEnableState(addon, UnitGUID("player")) == Enum.AddOnEnableState.All) then
			return true
		end
	end

	-- Known non-LDB buttons
	for element,fadeGroup in next,{
		["AM_MinimapButton"] = "AM_MinimapButton",
		["AtlasButton"] = "AtlasButton", -- Atlas
		["BagSync_MinimapButton"] = "BagSync_MinimapButton", -- BagSync (has custom + LDB fallback)
		["DBMMinimapButton"] = "DBMMinimapButton", -- DBM (older versions; newer use LDB)
		["DPSMate_MiniMap"] = "DPSMate_MiniMap", -- DPSMate
		["EnxMiniMapIcon"] = "EnxMiniMapIcon", -- Enchantrix
		["FishingBuddyMinimapButton"] = "FishingBuddyMinimapButton", -- FishingBuddy
		["GathererMinimapButton"] = "GathererMinimapButton",
		["GIL_MinimapButton"] = "GIL_MinimapButton",
		["HealBot_MMButton"] = "HealBot_MMButton", -- HealBot
		["LibRockConfig-1.0_MinimapButton"] = "LibRockConfig-1.0_MinimapButton", -- old LibRock
		["LootLinkMinimapButton"] = "LootLinkMinimapButton", -- LootLink
		["MonkeyBuddyIconButton"] = "MonkeyBuddyIconButton", -- MonkeyBuddy
		["Naut_MiniMapIconButton"] = "Naut_MiniMapIconButton", -- Nauticus
		["OutfitterMinimapButton"] = "OutfitterMinimapButton", -- Outfitter
		["PremadeFilter_MinimapButton"] = "PremadeFilter_MinimapButton", -- PremadeFilter
		["RecipeRadarMinimapButton"] = "RecipeRadarMinimapButton", -- RecipeRadar
		["RecipeRadarMinimapIcon"] = "RecipeRadarMinimapIcon", -- RecipeRadar (sometimes this name)
		["SASMinimapButton"] = "SASMinimapButton", -- SmartBuff / similar
		["SmartBuff_MiniMapButton"] = "SmartBuff_MiniMapButton",
		["STC_HealthstoneButton"] = "STC_HealthstoneButton",
		["STC_FirestoneButton"] = "STC_FirestoneButton",
		["STC_ShardButton"] = "STC_ShardButton",
		["STC_SpellstoneButton"] = "STC_SpellstoneButton",
		["STC_SoulstoneButton"] = "STC_SoulstoneButton",
		["TTMinimapButton"] = "TTMinimapButton", -- TomTom / Wow-Pro related
	} do
		if (_G[element]) then
			self:RegisterFrameForFading(_G[element], fadeGroup == true and element or fadeGroup)
		end
	end

	-- Grab all the LibDBIcon buttons
	local lib = LibStub("LibDBIcon-1.0", true)
	if (lib) then
		for name,object in next,lib.objects do
			self:RegisterFrameForFading(object, name)
		end
	end
end

ns.ScheduleClutterHider = function(self)
	self:HideClutter()
	self:ScheduleTimer("HideClutter", 1) -- some icons require a little time to be created
end

-- Toggle movable frame anchors
ns.ToggleFrameLocks = function(self)
	self:ToggleAllMovableFrameAnchors()
	if (self:AreMovableFrameAnchorsVisible()) then
		self.movableFrameAnchorsVisible = true
		self:Fire("MovableFrameAnchorsVisible") -- tell other modules anchors are visible
		self:RegisterEvent("PLAYER_REGEN_DISABLED", "PostMovableFrameAnchorsHiddenOnCombat")
	else
		self.movableFrameAnchorsVisible = nil
		self:Fire("MovableFrameAnchorsHidden") -- tell other modules anchors are hidden
		self:UnregisterEvent("PLAYER_REGEN_DISABLED", "PostMovableFrameAnchorsHiddenOnCombat")
	end
end

-- Clean-up when anchors are hidden by combat
ns.PostMovableFrameAnchorsHiddenOnCombat = function(self)
	if (self.movableFrameAnchorsVisible) then 
		self.movableFrameAnchorsVisible = nil
		self:Fire("MovableFrameAnchorsHidden") -- tell other modules anchors are hidden
		self:UnregisterEvent("PLAYER_REGEN_DISABLED", "PostMovableFrameAnchorsHiddenOnCombat")
	end
end

-- Proxy method to avoid modules using the callback object directly
ns.Fire = function(self, name, ...)
	self.callbacks:Fire(name, ...)
end

-- Temporary fix while developing
ns.ResetSavedPositions = function(self)
	table.wipe(AzeriteUI6_Positions_DB)
	ReloadUI()
end

-- Reset saved settings (not including positions)
ns.ResetDB = function(self, noreload)
	self.db:ResetDB("Default")
	self.db.global.version = ns.SETTINGS_VERSION
	ReloadUI()
end

ns.ProfileExists = function(self, targetProfileKey)
	for _,profileKey in next,self:GetProfiles() do
		if (profileKey == targetProfileKey) then
			return true
		end
	end
end

ns.DuplicateProfile = function(self, newProfileKey, sourceProfileKey)
	if (not sourceProfileKey) then
		sourceProfileKey = self.db:GetCurrentProfile()
	end
	if (self:ProfileExists(newProfileKey) or not self:ProfileExists(sourceProfileKey)) then
		return
	end
	self.db:SetProfile(newProfileKey)
	self.db:CopyProfile(sourceProfileKey)
end

ns.CopyProfile = function(self, sourceProfileKey)
	local currentProfileKey = self.db:GetCurrentProfile()
	if (sourceProfileKey == currentProfileKey) then
		return
	end
	for _,profileKey in next,self:GetProfiles() do
		if (profileKey == sourceProfileKey) then
			self.db:CopyProfile(sourceProfileKey)
			return
		end
	end
end

ns.DeleteProfile = function(self, targetProfileKey)
	local currentProfileKey = self.db:GetCurrentProfile()
	if (targetProfileKey == "Default") then
		return
	end
	for _,profileKey in next,self:GetProfiles() do
		if (profileKey == targetProfileKey) then
			if (profileKey == currentProfileKey) then
				self.db:SetProfile("Default")
			end
			self.db:DeleteProfile(targetProfileKey)
			return
		end
	end
end

ns.ResetProfile = function(self)
	self.db:ResetProfile()
end

ns.SetProfile = function(self, newProfileKey)
	local currentProfileKey = self.db:GetCurrentProfile()
	if (newProfileKey == currentProfileKey) then
		return
	end
	self.db:SetProfile(newProfileKey)
end

ns.GetCurrentProfile = function(self)
	return self.db:GetCurrentProfile()
end

ns.GetProfiles = function(self)
	local profiles = self.db:GetProfiles()
	return profiles
end

-- We just never finished this.
ns.Export = function(self, ...)

	-- Decide which modules to export.
	local numModules = select("#", ...)
	local moduleList

	if (numModules > 0) then
		moduleList = {}

		for i = 1, numModules do
			moduleList[(select(i, ...))] = true
		end
	end

	for moduleName in next,ns.exportableSettings do
		if (not moduleList or moduleList[moduleName]) then

			-- serialize, compress and encode
			local module = self:GetModule(moduleName, true)
			if (module) then
				local data
			end

			-- prefix and add to export table
		end
	end

	for moduleName in next,ns.exportableLayouts do
		if (not moduleList or moduleList[moduleName]) then

			-- serialize, compress and encode
			local module = self:GetModule(moduleName, true)
			if (module) then

			end

			-- prefix and add to export table
		end
	end

end

-- Nor this.
ns.Import = function(self, encoded)

	-- return string encoded by LibDeflate:EncodeForPrint
	local compressed = LibDeflate:DecodeForPrint(encoded)
	if (compressed) then

		-- return data compressed by LibDeflate:CompressDeflate
		local serialized = LibDeflate:DecompressDeflate(compressed)
		if (serialized) then

			-- convert the serialized data into a table again
			local success, table = self:Deserialize(serialized)
			if (success) then

				-- start importing the data into our current profile
				local currentProfileKey = self.db:GetCurrentProfile() 

			end
		end
	end
end

ns.RefreshConfig = function(self, event, ...)
	if (event == "OnNewProfile") then
		--local db, profileKey = ...

	elseif (event == "OnProfileChanged") then
		--local db, newProfileKey = ...

		-- we don't need to do this, AceDB tracks profileKeys
		--db.char.profile = newProfileKey

	elseif (event == "OnProfileCopied") then
		--local db, sourceProfileKey = ...

	elseif (event == "OnProfileReset") then
		--local db = ...

	end
end

ns.RefreshOptions = function(self)
	LibStub("AceConfigRegistry-3.0"):NotifyChange(addonName)
end

ns.OnEnable = function(self)

	self:GenerateOptions() -- generate the options menu

	self:RegisterEvent("PLAYER_REGEN_DISABLED", "RefreshOptions")
    self:RegisterEvent("PLAYER_REGEN_ENABLED", "RefreshOptions")
	self:RegisterEvent("PLAYER_ENTERING_WORLD", "ScheduleClutterHider")
end

ns.OnInitialize = function(self)
	self.db = LibStub("AceDB-3.0"):New("AzeriteUI6_DB", defaults, true)

	if (self.db.global.version < ns.SETTINGS_VERSION) then
		self:ResetDB(true)
	end

	self.db.RegisterCallback(self, "OnNewProfile", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileChanged", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileCopied", "RefreshConfig")
	self.db.RegisterCallback(self, "OnProfileReset", "RefreshConfig")

	self:RegisterChatCommand("lock", "ToggleFrameLocks") -- toggle movable frame anchors
	self:RegisterChatCommand("resetpositions", "ResetSavedPositions") -- reset all addon saved positions
	self:RegisterChatCommand("resetsettings", "ResetDB") -- reset all addon settings

	self:RegisterChatCommand("az", "OpenOptions") -- open options menu
	self:RegisterChatCommand("azui", "OpenOptions") -- adding a bunch of aliases
	self:RegisterChatCommand("azerite", "OpenOptions") -- since people all seem to 
	self:RegisterChatCommand("azeriteui", "OpenOptions") -- prefer different commands

	-- Standalone Ace3 adds this, but most people don't have that.
	if (C_AddOns.GetAddOnEnableState("Ace3", UnitGUID("player")) == Enum.AddOnEnableState.None) then
		self:RegisterChatCommand("rl", function() ReloadUI() end)
	end

	-- Just a dev tool
	local secrets = {
		[0] = "Combat",
		[1] = "Encounter",
		[2] = "ChallengeMode",
		[3] = "PvPMatch",
		[4] = "Map",
		[5] = "Chat"
	}
	self:RegisterChatCommand("ls", function() 
		local activesecrets = {}
		for i = 0,5 do
			if (C_RestrictedActions.IsAddOnRestrictionActive(i)) then
				activesecrets[#activesecrets + 1] = secrets[i]
			end
		end
		if (next(activesecrets)) then
			print("active secret modes:", unpack(activesecrets))
		else
			print("no secret modes currently active")
		end
	end)

end
