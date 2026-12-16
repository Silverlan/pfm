-- SPDX-FileCopyrightText: (c) 2022 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/gui/pfm/window.lua")

local PfmEditEntryWindow = util.register_class("gui.PfmEditEntryWindow", gui.PFMWindow)
function PfmEditEntryWindow:OnInitialize()
	gui.PFMWindow.OnInitialize(self)

	self:SetWindowWidth(250)

	local contents = self:GetContents()

	local p = gui.create("pfm_controls_menu", contents)
	self.m_fieldsMenu = p

	local boxButtons = gui.create_hbox(contents)
		:AddStyleClass("button-group")

	local btOk = gui.create("pfm_button", boxButtons)
	btOk:SetText(locale.get_text("ok"))
	btOk:AddCallback("OnPressed", function()
		if self:CallCallbacks("OnOk") == util.EVENT_REPLY_HANDLED then
			return
		end
		self:GetFrame():Remove()
	end)

	local btCancel = gui.create("pfm_button", boxButtons)
	btCancel:SetText(locale.get_text("cancel"))
	btCancel:AddCallback("OnPressed", function()
		if self:CallCallbacks("OnCancel") == util.EVENT_REPLY_HANDLED then
			return
		end
		self:GetFrame():Remove()
	end)

	local dragArea = self:GetFrame():GetDragArea()
		:SetParent(self.m_titleBar)
		:SetBackgroundElement(true)
		:SetSize(self.m_titleBar:GetSize())
		:SetAnchor(0, 0, 1, 1)
end
function PfmEditEntryWindow:AddText(name, id, text)
	local textElement = self.m_fieldsMenu:AddText(name, id, text)
	return textElement
end
function PfmEditEntryWindow:AddTextField(name, id, value)
	local textEntry = self.m_fieldsMenu:AddTextEntry(name, id, value)
	return textEntry
end
function PfmEditEntryWindow:AddNumericEntryField(name, id, value)
	local textEntry = self.m_fieldsMenu:AddTextEntry(name, id, value, nil, true)
	return textEntry
end
function PfmEditEntryWindow:OnUpdate()
	self.m_fieldsMenu:ResetControls()
end
pfm.open_entry_edit_window = function(title, cb)
	local p = gui.create("pfm_entry_edit_window", tool.get_filmmaker())
	p:SetTitle(title)
	if cb ~= nil then
		p:AddCallback("OnOk", function()
			return cb(true)
		end)
		p:AddCallback("OnCancel", function()
			return cb(false)
		end)
	end
	return p
end
pfm.open_single_value_edit_window = function(title, cb, def)
	local te
	local p = pfm.open_entry_edit_window(title, function(ok)
		if ok then
			cb(ok, te:GetText())
		else
			cb(false)
		end
	end)
	te = p:AddTextField(title .. ":", def or "")

	p:SetWindowWidth(800)
	p:ScheduleUpdate()
	return p, te
end
gui.register("pfm_entry_edit_window", PfmEditEntryWindow)
