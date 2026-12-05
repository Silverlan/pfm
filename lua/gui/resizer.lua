-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

util.register_class("gui.Resizer", gui.Base)

gui.Resizer.RESIZE_MODE_HORIZONTAL = 0
gui.Resizer.RESIZE_MODE_VERTICAL = 1
function gui.Resizer:OnInitialize()
	gui.Base.OnInitialize(self)
	self:SetMouseInputEnabled(true)

	self:ApplySize(8, 8)

	self.m_dotContainer = gui.create("WIBase", self)
	self.m_dots = {}
	for i = 1, 3 do
		-- TODO: Move this to style
		local p = gui.create("WIRect", self.m_dotContainer)
		p:SetColor(Color(154, 154, 154))
		p:SetSize(2, 2)
		table.insert(self.m_dots, p)
	end

	local parent = self:GetParent()
	self:SetResizeMode(parent:IsHorizontalBox() and gui.Resizer.RESIZE_MODE_VERTICAL or gui.Resizer.RESIZE_MODE_HORIZONTAL)
	self.m_cbParent = {
		parent:AddCallback("OnChildAdded", function() self:ApplyPendingFraction() end),
		parent:AddCallback("OnSizeChanged", function() self:UpdateCrossSize() end),
	}
	self:UpdateCrossSize()
	self:SetFraction(0.5)
end
function gui.Resizer:OnRemove()
	for _, cb in ipairs(self.m_cbParent or {}) do
		if util.is_valid(cb) then cb:Remove() end
	end
	if util.is_valid(self.m_cbMove) then self.m_cbMove:Remove() end
end
function gui.Resizer:UpdateCrossSize()
	local parent = self:GetParent()
	if self:IsHorizontalResize() then self:SetHeight(parent:GetHeight())
	else self:SetWidth(parent:GetWidth()) end
end

function gui.Resizer:ResolveElements()
	local parent = self:GetParent()
	if util.is_valid(parent) == false then return end
	local children = self:GetNonBackgroundChildren(parent)
	for i, child in ipairs(children) do
		if child == self then
			return children[i - 1], children[i + 1]
		end
	end
end

function gui.Resizer:IsHorizontalResize()
	return self:GetResizeMode() == gui.Resizer.RESIZE_MODE_VERTICAL
end
function gui.Resizer:SetResizeMode(mode)
	self.m_resizeMode = mode
	if mode == gui.Resizer.RESIZE_MODE_VERTICAL then
		self:SetCursor(gui.CURSOR_SHAPE_HRESIZE)

		self:SetHeight(8)
		local y = 0
		for i, p in ipairs(self.m_dots) do
			if p:IsValid() then
				p:SetPos(0, y)
				y = y + p:GetHeight() + 3
			end
		end
	elseif mode == gui.Resizer.RESIZE_MODE_HORIZONTAL then
		self:SetCursor(gui.CURSOR_SHAPE_VRESIZE)

		self:SetWidth(8)
		local x = 0
		for i, p in ipairs(self.m_dots) do
			if p:IsValid() then
				p:SetPos(x, 0)
				x = x + p:GetWidth() + 3
			end
		end
	end
	if self.m_dotContainer:IsValid() then
		self.m_dotContainer:SizeToContents()
		self.m_dotContainer:SetPos(
			self:GetWidth() * 0.5 - self.m_dotContainer:GetWidth() * 0.5,
			self:GetHeight() * 0.5 - self.m_dotContainer:GetHeight() * 0.5
		)
		self.m_dotContainer:SetAnchor(0.5, 0.5, 0.5, 0.5)
	end
end
function gui.Resizer:GetResizeMode()
	return self.m_resizeMode
end
function gui.Resizer:SetFraction(fraction)
	self.m_pendingFraction = math.clamp(fraction, 0.0, 1.0)
	self:ApplyPendingFraction()
end
function gui.Resizer:ApplyPendingFraction()
	if self.m_pendingFraction == nil then return end
	if self:SetRatio(self.m_pendingFraction) then
		self.m_pendingFraction = nil
	end
end
function gui.Resizer:GetFraction()
	local el0, el1 = self:ResolveElements()
	if util.is_valid(el0) and util.is_valid(el1) then
		local parent = self:GetParent()
		local f0, f1 = parent:GetChildFlex(el0), parent:GetChildFlex(el1)
		if f0 + f1 > 0 then return f0 / (f0 + f1) end
	end
	return self.m_pendingFraction or 0.5
end
function gui.Resizer:SetRatio(ratio)
	local el0, el1 = self:ResolveElements()
	if util.is_valid(el0) == false or util.is_valid(el1) == false then
		return false -- target elements don't exist (yet?)
	end
	local parent = self:GetParent()
	ratio = math.clamp(ratio, 0.0001, 0.9999)
	local sum = parent:GetChildFlex(el0) + parent:GetChildFlex(el1)
	if sum <= 0 then sum = 1 end
	parent:SetChildFlex(el0, sum * ratio)
	parent:SetChildFlex(el1, sum * (1.0 - ratio))
	return true
end
function gui.Resizer:GetNonBackgroundChildren(el)
	local children = el:GetChildren()
	for i=#children, 1, -1 do
		local child = children[i]
		if(child:IsBackgroundElement()) then
			table.remove(children, i)
		end
	end
	return children
end
function gui.Resizer:GetExtent(el)
	local mode = self:GetResizeMode()
	return (mode == gui.Resizer.RESIZE_MODE_VERTICAL) and el:GetWidth() or el:GetHeight()
end
function gui.Resizer:GetCoord(el)
	local mode = self:GetResizeMode()
	return (mode == gui.Resizer.RESIZE_MODE_VERTICAL) and el:GetX() or el:GetY()
end
local function get_limits(el, horizontal)
	local fMin, fMax
	if horizontal then fMin, fMax = el.GetMinWidth, el.GetMaxWidth
	else fMin, fMax = el.GetMinHeight, el.GetMaxHeight end
	return (fMin and fMin(el)) or 0, (fMax and fMax(el)) or math.huge
end

function gui.Resizer:MoveCenterTo(center)
	local el0, el1 = self:ResolveElements()
	if util.is_valid(el0) == false or util.is_valid(el1) == false then return end
	local horizontal = self:IsHorizontalResize()
	local r = self:GetExtent(self)
	local rangeStart = self:GetCoord(el0)
	local rangeEnd = self:GetCoord(el1) + self:GetExtent(el1)

	local gap0 = self:GetCoord(self) - (self:GetCoord(el0) + self:GetExtent(el0))
	local gap1 = self:GetCoord(el1) - (self:GetCoord(self) + r)
	local total = (rangeEnd - rangeStart) - r - gap0 - gap1
	if total <= 0 then return end

	local e0 = center - r / 2 - gap0 - rangeStart
	local min0, max0 = get_limits(el0, horizontal)
	local min1, max1 = get_limits(el1, horizontal)
	local lo = math.max(min0, total - max1)
	local hi = math.min(max0, total - min1)
	self:SetRatio(math.clamp(e0, lo, math.max(lo, hi)) / total)
end
function gui.Resizer:MouseCallback(mouseButton, state, mods)
	if mouseButton ~= input.MOUSE_BUTTON_LEFT then
		return util.EVENT_REPLY_UNHANDLED
	end
	if state == input.STATE_PRESS then
		self:SetCursorMovementCheckEnabled(true)
		if util.is_valid(self.m_cbMove) == false then
			local horizontal = self:IsHorizontalResize()
			local cursor = self:GetCursorPos()
			local grab = horizontal and cursor.x or cursor.y
			self.m_cbMove = self:AddCallback("OnCursorMoved", function(el, x, y)
				local pos = horizontal and x or y
				self:MoveCenterTo(self:GetCoord(self) + self:GetExtent(self) / 2 + (pos - grab))
			end)
		end
	elseif state == input.STATE_RELEASE then
		self:SetCursorMovementCheckEnabled(false)
		if util.is_valid(self.m_cbMove) then self.m_cbMove:Remove() end
	end
	return util.EVENT_REPLY_HANDLED
end
gui.register("resizer", gui.Resizer)
