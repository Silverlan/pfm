-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/gui/pfm/locator.lua")
include("/shaders/pfm/color_wheel.lua")

util.register_class("gui.PFMColorWheel", gui.Base)
function gui.PFMColorWheel:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(150, 150)
	self:AddStyleClass("color-wheel")
	local tex = gui.create("WITexturedRect", self, 0, 0, self:GetWidth(), self:GetHeight(), 0, 0, 1, 1)
	-- The material doesn't matter due to our custom shader, but we do need to specify one
	tex:SetMaterial("white")

	local shader = shader.get("pfm_color_wheel")
	if shader ~= nil then
		tex:SetShader(shader)
	end

	local locator = gui.create("pfm_locator", self)
		:AddStyleClass("color-wheel__cursor")
	locator:SetMouseInputEnabled(true)
	locator:SetCursorMovementCheckEnabled(true)
	locator:AddCallback("OnMouseEvent", function(el, button, state, mods)
		if button == input.MOUSE_BUTTON_LEFT then
			el.m_dragging = (state == input.STATE_PRESS)
			if el.m_dragging then
				self:CallCallbacks("OnUserInputStarted")
			else
				self:CallCallbacks("OnUserInputEnded")
			end
			return util.EVENT_REPLY_HANDLED
		end
		return util.EVENT_REPLY_UNHANDLED
	end)
	locator:AddCallback("OnCursorMoved", function(el, x, y)
		if el.m_dragging ~= true then
			return util.EVENT_REPLY_UNHANDLED
		end
		local pos = self:GetCursorPos()
		local deg, l = self:CoordinatesToCircleOffset(pos.x, pos.y)
		self:SetCursorPos(deg, l / self:GetMaxCursorRadius())
		return util.EVENT_REPLY_HANDLED
	end)
	self.m_locator = locator

	tex:GetColorProperty():Link(self:GetColorProperty())
	self:SetMouseInputEnabled(true)
	self:SetBrightness(1.0)
	self:SetCursorPos(0, 0)
	self:SelectColor(Color.White)
end
function gui.PFMColorWheel:MouseCallback(button, state, mods)
	local cursorPos = self:GetCursorPos()
	self.m_locator:InjectMouseInput(cursorPos, button, state, mods)
	self.m_locator:CallCallbacks("OnCursorMoved", cursorPos.x, cursorPos.y)
	return util.EVENT_REPLY_HANDLED
end
function gui.PFMColorWheel:UpdateColor()
	self:CallCallbacks("OnColorChanged", self:GetSelectedColor())
end
function gui.PFMColorWheel:SetBrightness(brightness)
	self.m_brightness = brightness
	self:SetColor(Color.Black:Lerp(Color.White, brightness))
	self:CallCallbacks("OnBrightnessChanged", brightness)
	self:UpdateColor()
end
function gui.PFMColorWheel:GetBrightness()
	return self.m_brightness
end
function gui.PFMColorWheel:CoordinatesToCircleOffset(x, y)
	local w = self:GetWidth()
	local h = self:GetHeight()
	x = x / w
	y = y / h
	x = x * 2.0 - 1.0
	y = y * 2.0 - 1.0
	local deg = 360.0 - (math.deg(math.atan2(x, y)) + 180.0)
	local l = math.clamp(Vector2(x, y):Length(), 0.0, 1.0)
	return deg, l
end
function gui.PFMColorWheel:CircleOffsetToCoordinates(offset, distFromCenter)
	offset = math.rad(360.0 - (offset - 180.0))
	local x = math.sin(offset)
	local y = math.cos(offset)
	local v = Vector2(x, y) * distFromCenter
	x = (v.x + 1.0) / 2.0
	y = (v.y + 1.0) / 2.0

	local w = self:GetWidth()
	local h = self:GetHeight()
	x = x * w
	y = y * h
	return Vector2(x, y)
end
function gui.PFMColorWheel:GetColorAtCursor()
	local brightness = self:GetBrightness()
	if(self.m_hue == nil or self.m_sat == nil or brightness == nil) then return end
	return util.HSVColor(self.m_hue, self.m_sat, brightness)
end
function gui.PFMColorWheel:GetColorAtCoordinates(x, y)
	local deg, l = self:CoordinatesToCircleOffset(x, y)
	return util.HSVColor(deg, l, self:GetBrightness())
end
function gui.PFMColorWheel:OnSizeChanged()
	if util.is_valid(self.m_locator) then self:PlaceLocator() end
end
function gui.PFMColorWheel:GetSelectedColorCoordinates()
	local pos = self.m_locator:GetPos()
	pos.x = pos.x + self.m_locator:GetWidth() / 2.0
	pos.y = pos.y + self.m_locator:GetHeight() / 2.0
	return pos
end
function gui.PFMColorWheel:GetMaxCursorRadius()
	return math.max((self:GetWidth() - self.m_locator:GetWidth()) / self:GetWidth(), 0.0001)
end
function gui.PFMColorWheel:PlaceLocator()
	local pos = self:CircleOffsetToCoordinates(self.m_hue, self.m_sat * self:GetMaxCursorRadius())
	self.m_locator:SetPos(pos.x - self.m_locator:GetWidth() / 2.0, pos.y - self.m_locator:GetHeight() / 2.0)
end
function gui.PFMColorWheel:SetCursorPos(degree, saturation)
	self.m_hue = degree
	self.m_sat = math.clamp(saturation, 0.0, 1.0)
	self:PlaceLocator()
	self:UpdateColor()
end
function gui.PFMColorWheel:SelectColor(color)
	if util.get_type_name(color) == "Color" then
		color = color:ToHSVColor()
	end
	self:SetCursorPos(color.h, color.s)
	self:SetBrightness(color.v)
end
function gui.PFMColorWheel:GetSelectedColor()
	return self:GetColorAtCursor()
end
gui.register("pfm_color_wheel", gui.PFMColorWheel)
