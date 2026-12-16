-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/pfm/ui/fonts.lua")
include("/gui/marquee.lua")

util.register_class("gui.PFMInfobar", gui.Base)
function gui.PFMInfobar:OnInitialize()
	gui.Base.OnInitialize(self)

	self:SetSize(256, 24)
	self:AddStyleClass("info-bar")

	self.m_contents = gui.create_hbox(self)
		:AddStyleClass("info-bar__content-area")

	self.m_infoContents = gui.create_hbox(self.m_contents)
		:AddStyleClass("info-bar__info-content-area")

	self.m_iconContainer = gui.create_hbox(self.m_contents)
		:AddStyleClass("info-bar__tray")
		:SetName("icon_container")
end
function gui.PFMInfobar:GetContents()
	return self.m_infoContents
end
function gui.PFMInfobar:AddRightElement(el, index)
	if index ~= nil then
		el:SetParent(self.m_iconContainer, index)
	else
		el:SetParent(self.m_iconContainer)
	end
end
function gui.PFMInfobar:AddIcon(material, url, tooltip, onClick)
	local icon = gui.create("WITexturedRect", self.m_iconContainer)
		:AddStyleClass("info-bar__icon")
	icon:SetMaterial(material)
	icon:SizeToTexture()
	icon:SetMouseInputEnabled(true)
	icon:SetTooltip(tooltip)
	icon:SetCursor(gui.CURSOR_SHAPE_HAND)
	icon:AddCallback("OnMouseEvent", function(icon, button, state, mods)
		if button == input.MOUSE_BUTTON_LEFT and state == input.STATE_PRESS then
			if onClick ~= nil then
				onClick(url)
			else
				util.open_url_in_browser(url)
			end
			return util.EVENT_REPLY_HANDLED
		end
		return util.EVENT_REPLY_UNHANDLED
	end)
end
gui.register("pfm_info_bar", gui.PFMInfobar)
