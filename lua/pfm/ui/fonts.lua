-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

pfm = pfm or {}

pfm.font_sets = pfm.font_sets or {}
pfm.register_font_set = function(identifier, baseFontSet, fontSizes)
	fontSizes = fontSizes or {}
	local function initialize_font()
		local forceReload = true
		local baseIdentifier = "pfm_" .. identifier
		local fontFeatures = bit.bor(gui.FONT_FEATURE_FLAG_SANS_BIT, gui.FONT_FEATURE_FLAG_MONO_BIT)
		local offset = pfm.get_font_size_offset()
		pfm.font_sets[identifier].fontSizeOffset = offset
		gui.create_font(baseIdentifier .. "_small", baseFontSet, fontFeatures, (fontSizes["small"] or 10) +offset, forceReload)
		gui.create_font(baseIdentifier .. "_medium", baseFontSet, fontFeatures, (fontSizes["medium"] or 12) +offset, forceReload)
		gui.create_font(baseIdentifier .. "_large", baseFontSet, fontFeatures, (fontSizes["large"] or 20) +offset, forceReload)
	end
	pfm.font_sets[identifier] = {
		initialize = initialize_font
	}
end

pfm.initialize_font_set = function(identifier)
	if(pfm.font_sets[identifier] == nil) then return end
	if(pfm.font_sets[identifier].fontSizeOffset == pfm.get_font_size_offset()) then return end
	pfm.font_sets[identifier].initialize()
end

pfm.get_font_sets = function()
	local fontSets = {}
	for identifier, _ in pairs(pfm.font_sets) do
		table.insert(fontSets, identifier)
	end
	table.sort(fontSets)
	return fontSets
end

pfm.set_active_font_set = function(fontSet)
	if(pfm.is_valid_font_set(fontSet) == false) then fontSet = gui.get_default_font_set_name() end
	pfm.initialize_font_set(fontSet)
	gui.set_font_alias("pfm_small", "pfm_" .. fontSet .. "_small")
	gui.set_font_alias("pfm_medium", "pfm_" .. fontSet .. "_medium")
	gui.set_font_alias("pfm_large", "pfm_" .. fontSet .. "_large")
end

pfm.get_active_font_set = function()
	return console.get_convar_string("pfm_font")
end

pfm.reload_active_font_set = function()
	pfm.set_active_font_set(pfm.get_active_font_set())
end

pfm.set_font_size_offset = function(offset)
	console.run("pfm_font_size_offset", offset)
end

pfm.get_font_size_offset = function()
	return console.get_convar_int("pfm_font_size_offset")
end

pfm.get_font = function(fontType)
	local fontSet = pfm.get_active_font_set()
	pfm.initialize_font_set(fontSet)
	return "pfm_" .. fontSet .. "_" .. fontType
end

local function clamp_offset(offset) return math.clamp(offset, -5, 5) end
pfm.decrease_font_size = function()
	pfm.set_font_size_offset(clamp_offset(pfm.get_font_size_offset() -1))
end

pfm.increase_font_size = function()
	pfm.set_font_size_offset(clamp_offset(pfm.get_font_size_offset() +1))
end

pfm.reset_font_size = function()
	pfm.set_font_size_offset(0)
end

pfm.is_valid_font_set = function(identifier) return pfm.font_sets[identifier] ~= nil end

pfm.register_font_set("dejavu", "dejavu")
pfm.register_font_set("opensans", "opensans")
pfm.register_font_set("source-han-sans", "source-han-sans")
pfm.register_font_set("ubuntu", "ubuntu")

pfm.set_active_font_set(console.get_convar_string("pfm_font"))
