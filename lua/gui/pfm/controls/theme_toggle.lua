-- SPDX-FileCopyrightText: (c) 2025 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

local Element = util.register_class("gui.PFMThemeToggle", gui.Base)
Element.THEME_LIGHT = 0
Element.THEME_DARK = 1
function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(12, 12)
	self:SetAutoSizeToContents(true, false)
	self:AddStyleClass("theme-toggle-container")

	local el = gui.create("WITexturedRect", self)
	el:AddStyleClass("theme-toggle")
	el:AddStyleClass("theme-toggle--dark")
	self.m_icon = el

	self:SetCursor(gui.CURSOR_SHAPE_HAND)
	self:SetMouseInputEnabled(true)

	self.m_theme = Element.THEME_DARK
	self:SetTooltip(gui.Loc("pfm_toggle_theme"))

	if(console.get_convar_string("pfm_theme") == "light") then self:SetTheme("light") end
end
function Element:SetTheme(theme)
	if theme == self.m_theme then
		return
	end
	self.m_icon:RemoveStyleClass("theme-toggle--light")
	self.m_icon:RemoveStyleClass("theme-toggle--dark")
	self.m_theme = theme

	local skin
	if theme == Element.THEME_DARK then
		skin = "dark"
		self.m_icon:AddStyleClass("theme-toggle--dark")
	else
		skin = "light"
		self.m_icon:AddStyleClass("theme-toggle--light")
	end
	console.run("pfm_theme", skin)
end
function Element:Toggle()
	if self.m_theme == Element.THEME_DARK then
		self:SetTheme(Element.THEME_LIGHT)
	else
		self:SetTheme(Element.THEME_DARK)
	end
end
function Element:MouseCallback(button, state, mods)
	if button == input.MOUSE_BUTTON_LEFT and state == input.STATE_PRESS then
		self:Toggle()
		return util.EVENT_REPLY_HANDLED
	end
	return util.EVENT_REPLY_UNHANDLED
end
gui.register("pfm_theme_toggle", Element)
