-- SPDX-FileCopyrightText: (c) 2023 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

local LINE_WIDTH, CASING_WIDTH, DOT_SIZE = 2, 2, 10

local Element = util.register_class("gui.ElementConnectorLine", gui.Base)
function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	local function createParts(class)
		local parts = { segments = {} }
		for i = 1, 3 do
			parts.segments[i] = gui.create("WIRect", self)
				:AddStyleClass(class)
		end
		parts.dot = gui.create("WITexturedRect", self)
			:AddStyleClass("connector-dot")
			:AddStyleClass(class)
		return parts
	end

	self.m_casing = createParts("connector-casing")
	self.m_line = createParts("connector-line")

	self.m_lineTunnel = gui.create("WIRect", self)
		:AddStyleClass("connector-line")
	self.m_lineTunnel:SetVisible(false)

	self.m_elCallbacks = {}
	self:SetThinkingEnabled(true)
	self:SetPointToVisibleBounds(true)
	self:SetSkinCallbacksEnabled(true)
end
function Element:OnSkinApplied() self:Update() end
function Element:Setup(src, tgt)
	util.remove(self.m_elCallbacks)
	self.m_elSrc = src
	self.m_elTgt = tgt

	table.insert(
		self.m_elCallbacks,
		src:AddCallback("OnSizeChanged", function()
			self:ScheduleUpdate()
		end)
	)
	table.insert(
		self.m_elCallbacks,
		src:AddCallback("OnPosChanged", function()
			self:ScheduleUpdate()
		end)
	)
	table.insert(
		self.m_elCallbacks,
		tgt:AddCallback("OnSizeChanged", function()
			self:ScheduleUpdate()
		end)
	)
	table.insert(
		self.m_elCallbacks,
		tgt:AddCallback("OnPosChanged", function()
			self:ScheduleUpdate()
		end)
	)
	self:ScheduleUpdate()
end
function Element:OnRemove()
	util.remove(self.m_elCallbacks)
end
function Element:OnThink()
	if util.is_valid(self.m_elTgt) then
		local absTgt = self.m_elTgt:GetAbsolutePos()
		if self.m_lastAbsTgtPos == nil or self.m_lastAbsTgtPos:Distance(absTgt) > 0.001 then
			self:ScheduleUpdate()
			return
		end
	end
	if util.is_valid(self.m_elSrc) then
		local absTgt = self.m_elSrc:GetAbsolutePos()
		if self.m_lastAbsSrcPos == nil or self.m_lastAbsSrcPos:Distance(absTgt) > 0.001 then
			self:ScheduleUpdate()
		end
	end
end
function Element:SetPointToVisibleBounds(pointToVisBounds)
	self.m_pointToVisibleBounds = pointToVisBounds or false
end
function Element:SetArrowScale(scale)
	self.m_arrowScale = scale
end
function Element:OnUpdate()
	if util.is_valid(self.m_elSrc) == false or util.is_valid(self.m_elTgt) == false then
		return
	end
	local absSrc = self.m_elSrc:GetAbsolutePos()
	local absTgt = self.m_elTgt:GetAbsolutePos()
	local absSrcEnd = absSrc + self.m_elSrc:GetSize()
	local absTgtEnd = absTgt + self.m_elTgt:GetSize()
	self.m_lastAbsSrcPos = absSrc
	self.m_lastAbsTgtPos = absTgt

	local absVisPos, absVisSize
	if self.m_pointToVisibleBounds then
		absVisPos, absVisSize = self.m_elTgt:GetAbsoluteVisibleBounds()
	else
		absVisPos = self.m_elTgt:GetAbsolutePos()
		absVisSize = self.m_elTgt:GetSize()
	end
	absTgt.x = math.clamp(absTgt.x, absVisPos.x, absVisPos.x + absVisSize.x)
	absTgt.y = math.clamp(absTgt.y, absVisPos.y, absVisPos.y + absVisSize.y)
	absTgtEnd.x = math.clamp(absTgtEnd.x, absVisPos.x, absVisPos.x + absVisSize.x)
	absTgtEnd.y = math.clamp(absTgtEnd.y, absVisPos.y, absVisPos.y + absVisSize.y)

	local startPoint
	local endPoint
	local hwSrc = self.m_elSrc:GetHalfWidth()
	local hhSrc = self.m_elSrc:GetHalfHeight()
	local hwTgt = (absTgtEnd.x - absTgt.x) * 0.5
	local hhTgt = (absTgtEnd.y - absTgt.y) * 0.5

	startPoint = Vector2()
	endPoint = Vector2()
	local horizontal = true
	local invArrow = false
	local hide = false
	if absTgt.x > absSrcEnd.x then
		-- Right
		startPoint = Vector2(absTgt.x, absTgt.y + hhTgt)
		endPoint = Vector2(absSrcEnd.x, absSrc.y + hhSrc)
		invArrow = true
		hide = (endPoint.x > startPoint.x)
	elseif absTgtEnd.x < absSrc.x then
		-- Left
		startPoint = Vector2(absSrc.x, absSrc.y + hhSrc)
		endPoint = Vector2(absTgtEnd.x, absTgt.y + hhTgt)
		hide = (endPoint.x > startPoint.x)
	elseif absTgt.y > absSrcEnd.y then
		-- Down
		startPoint = Vector2(absSrc.x + hwSrc, absSrcEnd.y)
		endPoint = Vector2(absTgt.x + hwTgt, absTgt.y)
		horizontal = false
		hide = (endPoint.y <= startPoint.y)
	else
		-- Up
		startPoint = Vector2(absTgt.x + hwTgt, absTgtEnd.y)
		endPoint = Vector2(absSrc.x + hwSrc, absSrc.y)
		horizontal = false
		invArrow = true
		hide = (endPoint.y <= startPoint.y)
	end

	local pm = tool.get_filmmaker()
	if util.is_valid(pm) then
		-- Clamp to filmmaker bounds
		endPoint.x = math.min(endPoint.x, pm:GetRight())
		endPoint.y = math.min(endPoint.y, pm:GetBottom())
	end

	local posParent = self:GetParent():GetAbsolutePos()
	local function toRel(x, y) return Vector2(x - posParent.x, y - posParent.y) end
	local mid = (startPoint + endPoint) * 0.5
	local points = {
		toRel(startPoint.x, startPoint.y),
		horizontal and toRel(mid.x, startPoint.y) or toRel(startPoint.x, mid.y),
		horizontal and toRel(mid.x, endPoint.y) or toRel(endPoint.x, mid.y),
		toRel(endPoint.x, endPoint.y),
	}
	local tip = invArrow and points[1] or points[4]

	local function place(parts, width, dotSize)
		for i, el in ipairs(parts.segments) do
			local a, b = points[i], points[i + 1]
			el:ApplyPos(math.min(a.x, b.x) - width / 2, math.min(a.y, b.y) - width / 2)
			el:ApplySize(math.abs(b.x - a.x) + width, math.abs(b.y - a.y) + width)
			el:SetVisible(not hide)
		end
		parts.dot:ApplyPos(tip.x - dotSize / 2, tip.y - dotSize / 2)
		parts.dot:ApplySize(dotSize, dotSize)
		parts.dot:SetVisible(not hide)
	end
	place(self.m_casing, LINE_WIDTH + CASING_WIDTH * 2, DOT_SIZE + CASING_WIDTH * 2)
	place(self.m_line, LINE_WIDTH, DOT_SIZE)
	local showTunnel = (hwTgt == 0 or hhTgt == 0)
	self.m_lineTunnel:SetVisible(showTunnel)
	if showTunnel then
		if horizontal then
			self.m_lineTunnel:ApplySize(1, 20)
			self.m_lineTunnel:ApplyPos(endPoint.x, endPoint.y - self.m_lineTunnel:GetHalfHeight())
		else
			self.m_lineTunnel:ApplySize(20, 1)
			self.m_lineTunnel:ApplyPos(endPoint.x - self.m_lineTunnel:GetHalfWidth(), endPoint.y)
		end
	end
end
gui.register("element_connector_line", Element)
