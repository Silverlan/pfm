-- SPDX-FileCopyrightText: (c) 2024 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

local Element = util.register_class("gui.PFMSliderArrow", gui.Base)

function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(12, 20)
	self:AddStyleClass("slider-arrow")

	local elIcon = gui.create("WITexturedRect", self)
	elIcon:AddStyleClass("slider-arrow__icon")
	self.m_elIcon = elIcon

	self:SetMouseInputEnabled(true)
end
function Element:SetArrowType(type)
	self:AddStyleClass("slider-arrow--" .. type)
end
function Element:MouseCallback(button, state, mods)
	if button == input.MOUSE_BUTTON_LEFT and state == input.STATE_PRESS then
		self:CallCallbacks("OnClicked")
		return util.EVENT_REPLY_HANDLED
	end
end
gui.register("pfm_slider_arrow", Element)
