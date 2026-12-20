-- SPDX-FileCopyrightText: (c) 2023 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/gui/pfm/window.lua")

local PfmPrompt = util.register_class("gui.PfmPrompt", gui.PFMWindow)
PfmPrompt.BUTTON_NONE = 0
PfmPrompt.BUTTON_OK = 1
PfmPrompt.BUTTON_YES = bit.lshift(PfmPrompt.BUTTON_OK, 1)
PfmPrompt.BUTTON_NO = bit.lshift(PfmPrompt.BUTTON_YES, 1)
PfmPrompt.BUTTON_CANCEL = bit.lshift(PfmPrompt.BUTTON_NO, 1)

function PfmPrompt:OnInitialize()
	gui.PFMWindow.OnInitialize(self)

	self:SetWindowWidth(202)

	local contents = self:GetContents()

	local elMsg = gui.create("WIText", contents)
		:AddStyleClass("window__message")
	elMsg:SetAutoBreakMode(gui.Text.AUTO_BREAK_WHITESPACE)
	elMsg:SetSkinCallbacksEnabled(true)
	elMsg:AddCallback("OnSkinApplied", function()
		self:ScheduleUpdate()
	end)
	self.m_message = elMsg

	local userContents = gui.create_vbox(contents) -- Space for custom content
	self.m_userContents = userContents

	local boxButtons = gui.create_hbox(contents)
		:AddStyleClass("button-group")
	self.m_boxButtons = boxButtons

	local dragArea = self:GetFrame():GetDragArea()
		:SetParent(self.m_titleBar)
		:SetBackgroundElement(true)
		:SetSize(self.m_titleBar:GetSize())
		:SetAnchor(0, 0, 1, 1)
end
function PfmPrompt:GetUserContents()
	return self.m_userContents
end
local buttonData = {
	[PfmPrompt.BUTTON_OK] = { text = locale.get_text("ok") },
	[PfmPrompt.BUTTON_CANCEL] = { text = locale.get_text("cancel") },
	[PfmPrompt.BUTTON_YES] = { text = locale.get_text("yes") },
	[PfmPrompt.BUTTON_NO] = { text = locale.get_text("no") },
}
function PfmPrompt:AddStandardButton(bt)
	self:AddButton(bt, buttonData[bt].text)
end
function PfmPrompt:AddButton(id, text)
	local elBt = gui.create("pfm_button", self.m_boxButtons)
	elBt:SetText(text)
	elBt:AddCallback("OnPressed", function()
		if self:CallCallbacks("OnButtonPressed", id) == util.EVENT_REPLY_HANDLED then
			return
		end
		if self:IsValid() then
			self:GetFrame():Remove()
		end
	end)
	elBt:SizeToContents()
	self.m_boxButtons:ScheduleUpdate()

	self:ScheduleUpdate()
end
function PfmPrompt:AddStandardButtons(bts)
	local vals = math.get_power_of_2_values(bts)
	for i = #vals, 1, -1 do
		self:AddStandardButton(vals[i])
	end
end
function PfmPrompt:SetMessage(msg)
	--self.m_message:SetWidth(512)
	self.m_message:SetText(msg)
	self:ScheduleUpdate()
end
function PfmPrompt:OnSizeChanged(w, h)
	gui.PFMWindow.OnSizeChanged(self, w, h)
end
local function get_buttons_width(box)
	local w, n = 0, 0
	for _, el in ipairs(box:GetChildren()) do
		w = w + el:GetWidth()
		n = n + 1
	end
	return w + math.max(n - 1, 0) * 5 -- .button-group spacing
end
function PfmPrompt:OnUpdate()
	gui.PFMWindow.OnUpdate(self)
	self.m_message:UpdateSubLines()
	local w = math.max(self.m_message:GetTextWidth(), get_buttons_width(self.m_boxButtons))
	self:SetWindowWidth(w + 20)
end
gui.register("pfm_prompt", PfmPrompt)

pfm.open_message_prompt = function(title, message, buttons, cb)
	local p = gui.create("pfm_prompt", tool.get_filmmaker())
	p:SetTitle(title)
	p:SetMessage(message)
	p:AddStandardButtons(buttons)

	if cb ~= nil then
		p:AddCallback("OnButtonPressed", function(p, bt)
			return cb(bt)
		end)
	end
	return p
end
