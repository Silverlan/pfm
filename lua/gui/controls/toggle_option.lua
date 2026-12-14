-- SPDX-FileCopyrightText: (c) 2020 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

local ToggleOption = util.register_class("gui.ToggleOption", gui.Base)
function ToggleOption:OnInitialize()
	gui.Base.OnInitialize(self)

	self:SetAutoSizeToContents(true)
	self:AddStyleClass("toggle-option")

	self.m_contents = gui.create_hbox(self)
		:AddStyleClass("toggle-option__content-area")
	self.m_track = gui.create_hbox(self.m_contents)
		:AddStyleClass("toggle-option__track")
	self.m_knob = gui.create("WIBase", self.m_track)
		:AddStyleClass("toggle-option__knob")
	self.m_label = gui.create("WIText", self.m_contents)
		:SetVisible(false)
	self:SetChecked(false, false)
	self:SetMouseInputEnabled(true)
end
function ToggleOption:MouseCallback(mouseButton, state, mods)
	if mouseButton ~= input.MOUSE_BUTTON_LEFT then
		return util.EVENT_REPLY_UNHANDLED
	end
	if state == input.STATE_PRESS then
		self:Toggle()
	end
	return util.EVENT_REPLY_HANDLED
end
function ToggleOption:SetChecked(checked, invokeCallbacks)
	self.m_checked = checked
	self:RemoveStyleClass("toggle-option--checked")
	if(checked) then self:AddStyleClass("toggle-option--checked") end
	self:RefreshSkin()
	if(invokeCallbacks ~= false) then
		self:CallCallbacks("OnChange", checked)
	end
end
function ToggleOption:IsChecked()
	return self.m_checked
end
function ToggleOption:Toggle()
	self:SetChecked(not self.m_checked)
end
function ToggleOption:SetText(text)
	self.m_label:SetText(text)
	self.m_label:SetVisible(#text > 0)
end
function ToggleOption:GetText()
	return self.m_label:GetText()
end
gui.register("toggle_option", ToggleOption)
