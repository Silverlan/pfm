-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("cursor.lua")

local Element = util.register_class("gui.PFMSliderBar", gui.Base)
function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(128, 7)

	local bgFilled = gui.create("WIBase", self)
	bgFilled:AddStyleClass("slider-fill")
	self.m_bgFilled = bgFilled

	local defaultTick = gui.create("WIRect", self, 0, 0, 1, self:GetHeight())
	defaultTick:AddStyleClass("slider-default-tick")
	self.m_defaultTick = defaultTick

	local cursorRect = gui.create("WIRect", self, 0, 0, 1, self:GetHeight())
	cursorRect:AddStyleClass("slider-cursor")
	self.m_cursorRect = cursorRect

	self.m_cursor = cursorRect:Wrap("pfm_slider_cursor")
	self.m_cursor:AddCallback("OnValueChanged", function(el, value, fraction)
		self:OnValueChanged(value, fraction)
	end)
	self.m_cursor:AddCallback("OnUserInputStarted", function(el, fraction)
		self:OnUserInputStarted(fraction)
	end)
	self.m_cursor:AddCallback("OnUserInputEnded", function(el, fraction)
		self:OnUserInputEnded(fraction)
	end)

	self:SetRange(0, 1)
	self:ScheduleUpdate()
end
function Element:GetCursor()
	return self.m_cursor
end
function Element:SetDefault(default)
	self.m_default = default
	-- self:SetValue(default)
	self:Update()
end
function Element:SetStepSize(stepSize)
	self.m_cursor:SetStepSize(stepSize)
end
function Element:GetStepSize()
	return self.m_cursor:GetStepSize()
end
function Element:SetRange(min, max)
	self.m_cursor:SetRange(min, max)
end
function Element:SetWeight(weight)
	self.m_cursor:SetWeight(weight)
end
function Element:GetMin()
	return self.m_cursor:GetMin()
end
function Element:GetMax()
	return self.m_cursor:GetMax()
end
function Element:SetMin(min)
	return self.m_cursor:SetMin(min)
end
function Element:SetMax(max)
	return self.m_cursor:SetMax(max)
end
function Element:SetValue(value)
	self.m_cursor:SetValue(value)
end
function Element:SetInteger(b)
	self.m_cursor:SetInteger(b)
end
function Element:OnValueChanged(value, fraction)
	self:CallCallbacks("OnValueChanged", value)
	self:Update()
end
function Element:OnUserInputStarted(fraction)
	self:CallCallbacks("OnUserInputStarted", self:GetValue())
end
function Element:OnUserInputEnded(fraction)
	self:CallCallbacks("OnUserInputEnded", self:GetValue())
end
function Element:GetDefault()
	return self.m_default
end
function Element:GetValue()
	return self.m_cursor:GetValue()
end
function Element:GetFraction(value)
	return ((value or self:GetValue()) - self:GetMin()) / (self:GetMax() - self:GetMin())
end
function Element:SetFraction(fraction)
	self.m_cursor:SetFraction(fraction)
end
function Element:FractionToOffset(fraction)
	return fraction * self:GetWidth()
end
function Element:ValueToOffset(value)
	return self:FractionToOffset(self:GetFraction(value))
end
function Element:OffsetToValue(x)
	x = x / self:GetWidth()
	return self:GetMin() + (self:GetMax() - self:GetMin()) * x
end
function Element:OnSizeChanged()
	for _, el in ipairs({self.m_cursorRect, self.m_cursor, self.m_bgFilled, self.m_defaultTick}) do
		if util.is_valid(el) then
			el:ApplyHeight(self:GetHeight())
		end
	end
	self:ScheduleUpdate()
end
function Element:SetFillOrigin(value)
	self.m_fillOrigin = value
	self:ScheduleUpdate()
end
function Element:OnUpdate()
	local value = self:GetValue()
	if value == nil then
		if util.is_valid(self.m_defaultTick) then
			self.m_defaultTick:SetVisible(false)
		end
		return
	end

	local x = self:ValueToOffset(value)
	if util.is_valid(self.m_cursor) then
		self.m_cursor:ApplyX(x)
	end

	if util.is_valid(self.m_bgFilled) then
		local xOrigin = (self.m_fillOrigin ~= nil) and self:ValueToOffset(self.m_fillOrigin) or 0
		self.m_bgFilled:ApplyX(math.min(x, xOrigin))
		self.m_bgFilled:ApplyWidth(math.abs(x - xOrigin))
	end

	if util.is_valid(self.m_defaultTick) then
		local default = self:GetDefault()
		self.m_defaultTick:SetVisible(default ~= nil)
		if default ~= nil then
			local w = self.m_defaultTick:GetWidth()
			
			local xTick = math.clamp(math.floor(self:ValueToOffset(default) - w / 2), 0, self:GetWidth() - w)
			self.m_defaultTick:ApplyX(xTick)
		end
	end
end
gui.register("pfm_slider_bar", Element)
