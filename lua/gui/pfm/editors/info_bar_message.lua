-- SPDX-FileCopyrightText: (c) 2026 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

local InfoBarMessage = util.register_class("gui.InfoBarMessage", gui.Base)
function InfoBarMessage:OnInitialize()
	gui.Base.OnInitialize(self)

	self:SetAutoSizeToContents(true)
	self:AddStyleClass("info-bar__message")

	self.m_pill = gui.create_hbox(self)
		:AddStyleClass("info-bar__message-pill")
	self.m_icon = gui.create("WITexturedRect", self.m_pill)
		:AddStyleClass("info-bar__message-icon")
	self.m_label = gui.create("WIText", self.m_pill)
		:AddStyleClass("info-bar__message-text")

	self:SetMouseInputEnabled(true)
	self:SetKind("info")
end
function InfoBarMessage:OnRemove()
	util.remove(self.m_timer)
end
function InfoBarMessage:MouseCallback(mouseButton, state, mods)
	if mouseButton ~= input.MOUSE_BUTTON_LEFT then
		return util.EVENT_REPLY_UNHANDLED
	end
	if state == input.STATE_PRESS then
		util.remove(self) -- click to dismiss
	end
	return util.EVENT_REPLY_HANDLED
end
function InfoBarMessage:SetKind(kind)
	if self.m_kind ~= nil then
		self:RemoveStyleClass("info-bar__message--" .. self.m_kind)
	end
	self.m_kind = kind
	self:AddStyleClass("info-bar__message--" .. kind)
	self:RefreshSkin()
end
function InfoBarMessage:SetText(text)
	self.m_label:SetText(text)
end
function InfoBarMessage:SetLifetime(duration)
	util.remove(self.m_timer)
	if duration == nil or duration <= 0 then
		return
	end
	self.m_timer = time.create_timer(duration, 0, function()
		if util.is_valid(self) then
			util.remove(self)
		end
	end)
	self.m_timer:Start()
end
gui.register("info_bar_message", InfoBarMessage)
