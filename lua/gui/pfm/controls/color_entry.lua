-- SPDX-FileCopyrightText: (c) 2020 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("color/selector.lua")

util.register_class("gui.PFMColorEntry", gui.Base)
function gui.PFMColorEntry:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(128, 32)
	self:AddStyleClass("color-entry")

	local contents = gui.create_hbox(self)
		:SetSize(self:GetWidth(), self:GetHeight())
		:AddStyleClass("color-entry__content-area")

	self.m_swatch = gui.create("WIRect", contents):AddStyleClass("color-entry__swatch")
	self.m_swatch:GetColorProperty():Link(self:GetColorProperty())
	self.m_text = gui.create("WIText", contents):AddStyleClass("color-entry__text")

	self:SetColor(Color.White)

	self:SetMouseInputEnabled(true)
end
function gui.PFMColorEntry:UpdateText()
	if util.is_valid(self.m_text) == false then return end
	local c = self:GetColor()
	self.m_text:SetText(string.format("#%02X%02X%02X", c.r, c.g, c.b))
end
function gui.PFMColorEntry:SetOpen(open)
	self:RemoveStyleClass("color-entry--open")
	if(open) then
		self:AddStyleClass("color-entry--open")
	end
	self:RefreshSkin()
end
function gui.PFMColorEntry:OnRemove()
	self.m_removing = true
	if util.is_valid(self.m_colorSelectorWrapper) then
		self.m_colorSelectorWrapper:Remove()
	end
end
function gui.PFMColorEntry:OpenColorSelector()
	if util.is_valid(self.m_colorSelectorWrapper) then
		return
	end

	local elWrapper = gui.create("WIBase", tool.get_filmmaker())
	elWrapper:SetZPos(10000)
	elWrapper:SetAlignment(gui.ALIGNMENT_FILL)
	elWrapper:SetMouseInputEnabled(true)
	elWrapper:RequestFocus()
	elWrapper:TrapFocus()
	elWrapper:AddCallback("OnMouseEvent", function(el, button, state, mods)
		elWrapper:RemoveSafely()
		return util.EVENT_REPLY_HANDLED
	end)
	self.m_colorSelectorWrapper = elWrapper

	self:SetOpen(true)
	elWrapper:AddCallback("OnRemove", function()
		if util.is_valid(self) and not self.m_removing then self:SetOpen(false) end
	end)

	local el = gui.create("pfm_color_selector", elWrapper)
	local parent = el:GetParent()
	self.m_colorSelector = el
	el:SelectColor(self:GetColor())
	el:SetOriginalColor(self:GetColor())
	local pos = parent:GetCursorPos()
	pos.x = math.clamp(pos.x - el:GetWidth() / 2.0, 0, parent:GetWidth() - el:GetWidth())
	pos.y = math.clamp(pos.y - el:GetHeight() / 2.0, 0, parent:GetHeight() - el:GetHeight())
	el:SetPos(pos)
	--el:RequestFocus()
	--el:TrapFocus()

	el:Update()
	local colorWheel = el:GetColorWheel()
	local cursorPos = colorWheel:GetAbsolutePos() + colorWheel:GetSelectedColorCoordinates()
	input.set_cursor_pos(cursorPos)

	el:AddCallback("OnUserInputStarted", function()
		self:CallCallbacks("OnUserInputStarted")
	end)
	el:AddCallback("OnUserInputEnded", function()
		self:CallCallbacks("OnUserInputEnded")
	end)
	el:AddCallback("OnColorChanged", function()
		local color = el:GetSelectedColorRGB()
		self:SetColor(color)
		self:UpdateText()
	end)
	colorWheel:InjectMouseInput(colorWheel:GetCursorPos(), input.MOUSE_BUTTON_LEFT, input.STATE_PRESS, input.MOD_NONE)
	--[[el:SetCursorMovementCheckEnabled(true)
	el:AddCallback("OnCursorMoved",function(el,x,y)
		if(x < 0 or y < 0 or x >= el:GetWidth() or y >= el:GetHeight()) then
			if(input.get_mouse_button_state(input.MOUSE_BUTTON_LEFT) == input.STATE_RELEASE) then
				if(util.is_valid(self.m_colorSelectorWrapper)) then self.m_colorSelectorWrapper:RemoveSafely() end
			end
		end
	end)]]
end
function gui.PFMColorEntry:GetValue()
	return self:GetColor()
end
function gui.PFMColorEntry:MouseCallback(button, state, mods)
	if button == input.MOUSE_BUTTON_LEFT then
		if state == input.STATE_PRESS then
			self:OpenColorSelector()
		elseif util.is_valid(self.m_colorSelector) then
			local colorWheel = self.m_colorSelector:GetColorWheel()
			colorWheel:InjectMouseInput(colorWheel:GetCursorPos(), button, state, mods)
		end
		return util.EVENT_REPLY_HANDLED
	end
	return util.EVENT_REPLY_UNHANDLED
end
gui.register("pfm_color_entry", gui.PFMColorEntry)
