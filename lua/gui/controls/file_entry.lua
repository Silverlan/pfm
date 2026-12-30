-- SPDX-FileCopyrightText: (c) 2020 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

util.register_class("gui.FileEntry", gui.Base)
function gui.FileEntry:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(256, 28)
	self:AddStyleClass("file-entry")
	self.m_contents = gui.create_hbox(self)
		:AddStyleClass("file-entry__content-area")

	local textEntry = gui.create("WITextEntry", self.m_contents)
		:SetName("entry_field")
		:AddStyleClass("file-entry__text-entry")
	textEntry:AddCallback("OnTextEntered", function(el)
		self:SetValue(el:GetText())
	end)
	self.m_textEntry = textEntry

	local browseButton = gui.create("pfm_button", self.m_contents)
		:SetName("browse_button")
		:AddStyleClass("file-entry__browse-button")
	browseButton:SetText("...")
	browseButton:AddCallback("OnPressed", function()
		if self.m_fBrowseHandler ~= nil then
			self.m_fBrowseHandler(function(result)
				self:SetValue(result)
			end)
		end
		return util.EVENT_REPLY_HANDLED
	end)
	self.m_browseButton = browseButton
end
function gui.FileEntry:SetValue(value)
	self.m_textEntry:SetText(value)
	self:CallCallbacks("OnValueChanged", value)
end
function gui.FileEntry:GetValue()
	return self.m_textEntry:GetText()
end
function gui.FileEntry:OnFocusGained()
	if util.is_valid(self.m_textEntry) then
		self.m_textEntry:RequestFocus()
	end
end
function gui.FileEntry:GetTextEntry()
	return self.m_textEntry
end
function gui.FileEntry:GetBrowseButton()
	return self.m_browseButton
end
function gui.FileEntry:SetBrowseHandler(fBrowseHandler)
	self.m_fBrowseHandler = fBrowseHandler
end
gui.register("file_entry", gui.FileEntry)
