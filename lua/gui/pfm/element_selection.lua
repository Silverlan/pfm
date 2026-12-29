-- SPDX-FileCopyrightText: (c) 2023 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("arrow_indicator.lua")

local Element = util.register_class("gui.ElementSelectionOutline", gui.Base)
Element.OUTLINE_TYPE_MAJOR = 0
Element.OUTLINE_TYPE_MINOR = 1
Element.OUTLINE_TYPE_MEDIUM = 2
Element.OUTLINE_TYPE_CLEAR = 3

local OUTLINE_CLASSES = {
	[Element.OUTLINE_TYPE_MAJOR] = "selection-outline--major",
	[Element.OUTLINE_TYPE_MEDIUM] = "selection-outline--medium",
	[Element.OUTLINE_TYPE_MINOR] = "selection-outline--minor",
	[Element.OUTLINE_TYPE_CLEAR] = "selection-outline--clear",
}

function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(64, 64)

	local elOutline = gui.create("WIOutlinedRect", self, 0, 0, self:GetWidth(), self:GetHeight(), 0, 0, 1, 1)
	elOutline:SetColor(pfm.get_color_scheme_color("red"))
	elOutline:SetOutlineWidth(2)
	elOutline:SetZPos(1)
	self.m_elOutline = elOutline

	self.m_targetElements = {}
	self.m_elCallbacks = {}

	self:SetAlwaysUpdate(true)
	self:SetThinkingEnabled(true)
end
function Element:SetFilledIn(filledInColor)
	if filledInColor ~= false then
		if util.is_valid(self.m_elFilledIn) == false then
			local el = gui.create("WIRect", self, 0, 0, self:GetWidth(), self:GetHeight(), 0, 0, 1, 1)
			el:SetColor(filledInColor)
			self.m_elFilledIn = el
		end
	else
		util.remove(self.m_elFilledIn)
	end
end
function Element:SetOutlineType(type)
	for _, class in pairs(OUTLINE_CLASSES) do
		self.m_elOutline:RemoveStyleClass(class)
	end
	self.m_elOutline:AddStyleClass(OUTLINE_CLASSES[type])
	self.m_elOutline:SetOutlineWidth(type == Element.OUTLINE_TYPE_MINOR and 1 or 2)
	self.m_elOutline:RefreshSkin()
end
function Element:OnRemove()
	util.remove(self.m_elCallbacks)
end
function Element:OnThink()
	local isValid = false
	local allHidden = true
	for _, el in ipairs(self.m_targetElements) do
		if el:IsValid() then
			isValid = true
			if el:IsHidden() == false then
				allHidden = false
			end
		end
	end
	if isValid == false then
		self:RemoveSafely()
	else
		self:SetVisible(not allHidden)
	end
end
function Element:SetTargetElement(el)
	local els = el
	if type(els) ~= "table" then
		els = { els }
	end
	util.remove(self.m_elCallbacks)
	self.m_targetElements = els
	for _, el in ipairs(els) do
		table.insert(
			self.m_elCallbacks,
			el:AddCallback("OnSizeChanged", function()
				self:ScheduleUpdate()
			end)
		)
		table.insert(
			self.m_elCallbacks,
			el:AddCallback("OnPosChanged", function()
				self:ScheduleUpdate()
			end)
		)
		table.insert(
			self.m_elCallbacks,
			el:GetVisibilityProperty():AddCallback(function(wasVisible, isVisible)
				if self:IsValid() then
					self:ScheduleUpdate()
				end
			end)
		)
		local parent = el:GetParent()
		while parent ~= nil do
			table.insert(
				self.m_elCallbacks,
				parent:AddCallback("OnSizeChanged", function()
					self:ScheduleUpdate()
				end)
			)
			table.insert(
				self.m_elCallbacks,
				parent:AddCallback("OnPosChanged", function()
					self:ScheduleUpdate()
				end)
			)
			table.insert(
				self.m_elCallbacks,
				parent:GetVisibilityProperty():AddCallback(function(wasVisible, isVisible)
					if self:IsValid() then
						self:ScheduleUpdate()
					end
				end)
			)
			parent = parent:GetParent()
		end
	end

	self:ScheduleUpdate()
end
function Element:GetTargetElementBounds() end
function Element:GetTargetElement()
	return self.m_targetElements[1]
end
function Element:IsOutOfBounds()
	return self.m_outOfBounds or false
end
function Element:UpdateBounds()
	local min = Vector2(math.huge, math.huge)
	local max = Vector2(-math.huge, -math.huge)
	for i, el in ipairs(self.m_targetElements) do
		if util.is_valid(el) ~= false then
			if i == 1 and el:IsHidden() then
				self:SetVisible(false)
				return
			end
			self:SetVisible(true)
			local pos, size = el:GetAbsoluteVisibleBounds()
			self.m_outOfBounds = (size.x == 0 or size.y == 0)
			local endPos = pos + size
			min.x = math.min(min.x, pos.x)
			min.y = math.min(min.y, pos.y)
			max.x = math.max(max.x, endPos.x)
			max.y = math.max(max.y, endPos.y)
		end
	end
	if min.x == math.huge then
		return
	end
	self:SetAbsolutePos(min)
	self:SetSize(max - min)
end
function Element:OnUpdate()
	self:UpdateBounds()
end
gui.register("element_selection_outline", Element)

-----------------

local Element = util.register_class("gui.GameObjectSelectionOutline", gui.Base)
function Element:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(64, 64)

	local elOutline = gui.create("WIOutlinedRect", self)
	elOutline:SetVisible(false)
	self.m_elOutline = elOutline
	self:SetOutlineType(Element.OUTLINE_TYPE_MAJOR)

	self.m_elCallbacks = {}

	self:SetThinkingEnabled(true)

	local arrow = gui.create("pfm_arrow_indicator", self)
	self.m_arrow = arrow
end
function Element:SetOutlineType(type)
	if type == Element.OUTLINE_TYPE_MINOR then
		self.m_elOutline:SetOutlineWidth(1)
		self.m_elOutline:SetColor(pfm.get_color_scheme_color("grey"))
	elseif type == Element.OUTLINE_TYPE_MEDIUM then
		self.m_elOutline:SetColor(pfm.get_color_scheme_color("orange"))
	else
		self.m_elOutline:SetColor(pfm.get_color_scheme_color("red"))
	end
end
function Element:OnRemove()
	util.remove(self.m_elCallbacks, self.m_arrow)
end
function Element:SetTarget(vp, ent)
	self.m_viewport = vp
	self.m_targetEntity = ent

	self:SetParent(vp)
	self:SetSize(vp:GetSize())
	self:SetAnchor(0, 0, 1, 1)

	self:ScheduleUpdate()
end
function Element:GetTargetPoints()
	if util.is_valid(self.m_targetEntity) == false then
		return {}
	end
	local renderC = self.m_targetEntity:GetComponent(ents.COMPONENT_RENDER)
	if renderC == nil then
		return {}
	end
	local min, max = renderC:GetAbsoluteRenderBounds()
	return {
		Vector(min.x, min.y, min.z),
		Vector(min.x, min.y, max.z),
		Vector(min.x, max.y, min.z),
		Vector(min.x, max.y, max.z),
		Vector(max.x, min.y, min.z),
		Vector(max.x, min.y, max.z),
		Vector(max.x, max.y, min.z),
		Vector(max.x, max.y, max.z),
	}
end
function Element:IsTargetInView()
	if
		util.is_valid(self.m_viewport) == false
		or util.is_valid(self.m_targetEntity) == false
		or self.m_targetEntity:HasComponent(ents.COMPONENT_RENDER) == false
	then
		return false
	end
	local vpData = ents.ClickComponent.get_viewport_data(self.m_viewport)
	if util.is_valid(vpData.camera) == false then
		return false, vpData
	end
	local plane = math.Plane(vpData.camera:GetEntity():GetForward(), vpData.camera:GetNearPlaneCenter())
	local points = { self.m_targetEntity:GetPos() }
	for _, p in ipairs(points) do
		local side = geometry.get_side_of_point_to_plane(plane:GetNormal(), plane:GetDistance(), p)
		if side == geometry.PLANE_SIDE_BACK then
			return false, vpData
		end
	end
	return true, vpData
end
function Element:IsPointInView(pos)
	if util.is_valid(self.m_viewport) == false or util.is_valid(self.m_targetEntity) == false then
		return false
	end
	local vpData = ents.ClickComponent.get_viewport_data(self.m_viewport)
	if util.is_valid(vpData.camera) == false then
		return false
	end
	local plane = math.Plane(vpData.camera:GetEntity():GetForward(), vpData.camera:GetNearPlaneCenter())
	local side = geometry.get_side_of_point_to_plane(plane:GetNormal(), plane:GetDistance(), pos)
	if side == geometry.PLANE_SIDE_BACK then
		return false
	end
	return true, vpData
end
function Element:IsTargetInFullView()
	if self.m_elOutline:IsVisible() == false then
		return false
	end
	local function is_point_in_bounds(p)
		return p.x >= 0 and p.y >= 0 and p.x < self:GetWidth() and p.y < self:GetHeight()
	end
	return is_point_in_bounds(self.m_elOutline:GetPos())
		and is_point_in_bounds(Vector2(self.m_elOutline:GetRight(), self.m_elOutline:GetBottom()))
end
function Element:UpdateArrow(centerPoint, visArea)
	local points = self:GetTargetPoints()
	local inView, vpData = self:IsTargetInView()

	local res = math.calc_screenspace_info_from_worldspace_position(
		centerPoint,
		vpData.camera:GetProjectionMatrix() *vpData.camera:GetViewMatrix(),
		vpData.width,
		vpData.height
	)

	local x = res.x -self.m_arrow:GetHalfWidth()
	local y = res.y -self.m_arrow:GetHalfHeight()

	local pos = Vector2(x, y)
	local rot = math.rad(math.deg(res.angle) -90)

	-- If the target is visible, we'll point downwards at it
	local targetPos = Vector2(
		self.m_elOutline:GetCenterX() -self.m_arrow:GetHalfWidth(),
		self.m_elOutline:GetY() -self.m_arrow:GetHeight()
	)
	local targetRot = 0.0

	pos = pos:Lerp(targetPos, visArea)
	rot = math.lerp_angle(rot, targetRot, visArea)

	self.m_arrow:SetPos(pos)
	self.m_arrow:SetArrowRotation(math.deg(rot))
	self.m_arrow:ClampPositionToParentBounds()
	self.m_arrow:SetBounceFactor(1.0) -- visArea)
end
function Element:OnThink()
	local points = self:GetTargetPoints()
	local centerPoint = Vector()
	local maxy = -math.huge
	for _,p in ipairs(points) do
		maxy = math.max(maxy, p.y)
		centerPoint = centerPoint +p
	end
	centerPoint.y = maxy
	if(#points > 0) then centerPoint = centerPoint /#points end

	local visArea = 0.0

	local inView, vpData = self:IsTargetInView()
	if inView == false then
		self.m_elOutline:SetVisible(false)
		self:UpdateArrow(centerPoint, visArea)
		return
	end

	local min2d = Vector2(math.huge, math.huge)
	local max2d = Vector2(-math.huge, -math.huge)
	local numInBounds = 0
	for _, p in ipairs(points) do
		local uv, dist, inBounds = ents.ClickComponent.world_space_point_to_screen_space_uv(p, nil, vpData)
		local p = Vector2(uv.x * vpData.width, uv.y * vpData.height)
		min2d.x = math.min(min2d.x, p.x)
		min2d.y = math.min(min2d.y, p.y)

		max2d.x = math.max(max2d.x, p.x)
		max2d.y = math.max(max2d.y, p.y)
		if(inBounds) then
			numInBounds = numInBounds +1
		end
	end

	if(numInBounds == 0) then
		self.m_elOutline:SetVisible(false)
		self:UpdateArrow(centerPoint, visArea)
		return
	end
	self.m_elOutline:SetVisible(true)

	local center = (min2d + max2d) / 2.0
	local extent = max2d - center
	extent = extent * 0.75
	min2d = center - extent
	max2d = center + extent

	local fullExtents = max2d - min2d
	local fullArea = fullExtents.x *fullExtents.y
	min2d = min2d:Clamp(Vector2(0, 0), self:GetSize())
	max2d = max2d:Clamp(Vector2(0, 0), self:GetSize())

	local extents = max2d - min2d
	local area = extents.x *extents.y

	if(fullArea < 0.0001) then visArea = 1.0
	else visArea = area /fullArea end
	self.m_elOutline:SetPos(min2d)
	self.m_elOutline:SetSize(extents)
	self:UpdateArrow(centerPoint, visArea)
end
function Element:UpdateBounds()
	if util.is_valid(self.m_targetElement) == false then
		return
	end

	--[[if(self.m_targetElement:IsHidden()) then
		self:SetVisible(false)
		return
	end
	self:SetVisible(true)
	local absPos = self.m_targetElement:GetAbsolutePos()
	local size = self.m_targetElement:GetSize()
	self:SetAbsolutePos(absPos)
	self:ApplySize(size)]]
end
function Element:OnUpdate()
	self:UpdateBounds()
end
gui.register("game_object_selection_outline", Element)
