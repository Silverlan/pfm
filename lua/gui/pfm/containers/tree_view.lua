-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/pfm/ui/fonts.lua")

util.register_class("gui.PFMTreeView", gui.Base)

function gui.PFMTreeView:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(64, 19)
	self.m_rootElement = gui.create("pfm_tree_view_element", self)
	self.m_rootElement:SetName("root")
	self.m_rootElement:SetWidth(self:GetWidth())
	self.m_rootElement:SetText("ROOT")
	self.m_rootElement.m_treeView = self
	self.m_rootElement.m_collapsed = false
	self.m_selectedElements = {}
	self.m_contentsWidth = 0

	self:SetAutoSizeToContents(true)
	self:SetSelectable(gui.Table.SELECTABLE_MODE_MULTI)
	self:SetAutoSelectChildren(true)
	self:ScheduleUpdate()
end
function gui.PFMTreeView:OnUpdate()
	self:SetContentsWidthDirty()
end
function gui.PFMTreeView:SetContentsWidthDirty()
	if self.m_contentsWidth == nil then
		return
	end
	self.m_contentsWidth = nil
	self:CallCallbacks("OnContentsWidthDirty")
end
function gui.PFMTreeView:CalcContentsWidth()
	if self.m_contentsWidth ~= nil then
		return self.m_contentsWidth
	end
	if util.is_valid(self.m_rootElement) == false then
		self.m_contentsWidth = 0
		return self.m_contentsWidth
	end
	self.m_contentsWidth = self.m_rootElement:CalcContentsWidth()
	return self.m_contentsWidth
end
function gui.PFMTreeView:GetItemHeight()
	return util.is_valid(self.m_rootElement) and self.m_rootElement:GetHeight() or 0
end
function gui.PFMTreeView:CollapseAll()
	if util.is_valid(self.m_rootElement) == false then
		return
	end
	self.m_rootElement:CollapseAll()
end
function gui.PFMTreeView:ExpandAll()
	if util.is_valid(self.m_rootElement) == false then
		return
	end
	self.m_rootElement:ExpandAll()
end
function gui.PFMTreeView:Clear()
	if util.is_valid(self.m_rootElement) == false then
		return
	end
	self.m_rootElement:Clear()
end
function gui.PFMTreeView:RemoveItem(item, updateUi)
	if util.is_valid(item) == false then
		return false
	end
	local parentItem = item:GetParentItem()
	if util.is_valid(parentItem) then
		return parentItem:RemoveItem(item, updateUi)
	end
	item:Remove()
	self:ScheduleUpdate()
	return true
end
function gui.PFMTreeView:AddItem(text, fPopulate, insertIndex, identifier)
	if util.is_valid(self.m_rootElement) == false then
		return
	end
	return self.m_rootElement:AddItem(text, fPopulate, insertIndex, identifier)
end
function gui.PFMTreeView:GetLastSelectedElement()
	return self.m_lastSelectedElement
end
function gui.PFMTreeView:OnElementSelectionChanged(elTgt, selected)
	self.m_selectedElements[elTgt] = selected or nil
	self:CallCallbacks("OnItemSelectChanged", elTgt, selected)
end
function gui.PFMTreeView:SetAutoSelectChildren(autoSelected)
	self.m_autoSelectChildren = autoSelected
end
function gui.PFMTreeView:ShouldAutoSelectChildren()
	return self.m_autoSelectChildren or false
end
function gui.PFMTreeView:SetSelectable(selectableMode)
	self.m_selectableMode = selectableMode

	if selectableMode == gui.Table.SELECTABLE_MODE_NONE then
		self:DeselectAll()
	elseif selectableMode == gui.Table.SELECTABLE_MODE_SINGLE then
		local elSelected
		for el, _ in pairs(self.m_selectedElements) do
			if el:IsValid() then
				elSelected = el
				break
			end
		end
		self:DeselectAll()
		if util.is_valid(elSelected) then
			elSelected:Select()
		end
	end
end
function gui.PFMTreeView:IsSelectable()
	return self:GetSelectableMode() ~= gui.Table.SELECTABLE_MODE_NONE
end
function gui.PFMTreeView:GetSelectableMode()
	return self.m_selectableMode
end
function gui.PFMTreeView:GetSelectedElements()
	return self.m_selectedElements
end
function gui.PFMTreeView:DeselectAll(el, filter)
	if el ~= nil then
		local elsDeselect = {}
		local function getChildren(el)
			if filter ~= nil and filter(el) == false then
				return
			end
			table.insert(elsDeselect, el)
			self.m_selectedElements[el] = nil
			for _, item in ipairs(el:GetItems()) do
				if item:IsValid() then
					getChildren(item)
				end
			end
		end
		getChildren(el)
		for _, el in ipairs(elsDeselect) do
			if el:IsValid() then
				el:SetSelected(false)
			end
		end
		return
	end
	local selectedElements = self.m_selectedElements
	self.m_selectedElements = {}
	for el, data in pairs(selectedElements) do
		if el:IsValid() then
			if filter == nil or filter(el) == true then
				el:SetSelected(false)
			else
				self.m_selectedElements[el] = data
			end
		end
	end
end
function gui.PFMTreeView:OnSizeChanged(w, h)
	if util.is_valid(self.m_rootElement) == false then
		return
	end
	self.m_rootElement:ApplyWidth(w)
end
function gui.PFMTreeView:GetRoot()
	return self.m_rootElement
end
gui.register("pfm_tree_view", gui.PFMTreeView)

------------------------

util.register_class("gui.PFMTreeViewElement", gui.Base)
function gui.PFMTreeViewElement:OnInitialize()
	gui.Base.OnInitialize(self)

	self.m_collapsed = true
	self.m_items = {}
	self.m_itemElements = {}
	self.m_identifierToItem = {}
	self.m_autoSelectChildren = true
	self:ApplySize(64, 19)

	self.m_vBox = gui.create_vbox(self)
		:SetSize(self:GetWidth(), self:GetHeight())
	-- self.m_vBox:SetAutoFillContentsToWidth(true)
	self.m_vBox:SetName("contents_wrapper")

	self.m_header = gui.create_hbox(self.m_vBox)
		:SetSize(self:GetWidth(), self:GetHeight())
		:AddStyleClass("tree-item")
	self.m_header:AddCallback("OnCursorEntered",function()
		self:OnCursorEnteredItem()
	end)
	self.m_header:AddCallback("OnCursorExited",function()
		self:OnCursorExitedItem()
	end)
	--[[self.m_selection =
		gui.create("WIBase", self.m_header, 0, 0, self.m_header:GetWidth(), self.m_header:GetHeight(), 0, 0, 1, 1)
	self.m_selection:SetBackgroundElement(true)
	self.m_selection:AddStyleClass("selection")]]
	self.m_header:SetName("header")
	self.m_header:SetMouseInputEnabled(true)
	self.m_header:AddCallback("OnDoubleClick", function(el)
		self:Toggle()
	end)

	self.m_iconBox = gui.create_hbox(self.m_header)
		:SetSize(0, 14)
		:AddStyleClass("tree-item__icon-container")
		:SetVisible(false)
	self.m_icons = {}

	self:SetMouseInputEnabled(true)
	self:SetAutoSizeToContents(true) -- false, true)
	self:SetSelected(false)

	self:AddCallback("OnRemove", function()
		self.m_removing = true
	end)
end
function gui.PFMTreeViewElement:UpdateHoverStyle()
	--[[local visible = self.m_cursorHover or self:IsSelected()
	self.m_selection:SetVisible(visible)

	if(self.m_cursorHover) then
		self.m_selection:AddStyleClass(self:IsSelected() and "selection_hover" or "hover")
	else
		self.m_selection:RemoveStyleClass("hover")
		self.m_selection:RemoveStyleClass("selection_hover")
	end
	self.m_selection:RefreshSkin()]]
end
function gui.PFMTreeViewElement:OnCursorEnteredItem()
	self.m_cursorHover = true
	self:UpdateHoverStyle()
end
function gui.PFMTreeViewElement:OnCursorExitedItem()
	self.m_cursorHover = false
	self:UpdateHoverStyle()
end
function gui.PFMTreeViewElement:GetSelectedElements(selected)
	selected = selected or {}
	if self:IsSelected() then
		table.insert(selected, self)
	end
	for _, item in ipairs(self:GetItems()) do
		if item:IsValid() then
			item:GetSelectedElements(selected)
		end
	end
	return selected
end
function gui.PFMTreeViewElement:CalcContentsWidth()
	local w = 0
	local elText = self:GetTextElement()
	if util.is_valid(elText) then
		local offset = self.m_vBox:GetX() + self.m_header:GetX()
		w = math.max(w, offset + elText:GetRight())
	end
	if util.is_valid(self.m_childHBox) and self.m_childHBox:IsVisible() then
		local offset = self.m_vBox:GetX() + self.m_vBoxChildren:GetX() + self.m_childHBox:GetX()
		for _, item in ipairs(self:GetItems()) do
			if item:IsValid() then
				local wChild = offset + item:GetX() + item:CalcContentsWidth()
				w = math.max(w, wChild)
			end
		end
	end
	return w
end
function gui.PFMTreeViewElement:SetAutoSelectChildren(autoSelected)
	self.m_autoSelectChildren = autoSelected
end
function gui.PFMTreeViewElement:ShouldAutoSelectChildren()
	return self.m_autoSelectChildren or false
end
function gui.PFMTreeViewElement:MouseCallback(button, state, mods)
	if
		button ~= input.MOUSE_BUTTON_LEFT
		or state ~= input.STATE_PRESS
		or self.m_header:IsValid() == false
		or self.m_header:IsCursorInBounds() == false
	then
		return util.EVENT_REPLY_UNHANDLED
	end
	local treeView = self:GetTreeView()
	if util.is_valid(treeView) == false or treeView:GetSelectableMode() == gui.Table.SELECTABLE_MODE_NONE then
		return util.EVENT_REPLY_UNHANDLED
	end
	local isShiftDown = input.get_key_state(input.KEY_LEFT_SHIFT) ~= input.STATE_RELEASE
		or input.get_key_state(input.KEY_RIGHT_SHIFT) ~= input.STATE_RELEASE
	if isShiftDown and treeView:GetSelectableMode() == gui.Table.SELECTABLE_MODE_MULTI then
		-- Get element that was last selected (without shift) and select all elements between that and this element
		local treeView = self:GetTreeView()
		local elStart = treeView:GetLastSelectedElement()
		local elEnd = self

		local function getIndices(el)
			local indices = {}
			local parent = el:GetParentItem()
			while parent ~= nil do
				local idx = parent:FindItemIndex(el)
				if idx ~= nil then
					table.insert(indices, 1, idx)
				end
				el = parent
				parent = parent:GetParentItem()
			end
			return indices
		end
		-- If elEnd lies above elStart, swap them
		local indicesStart = getIndices(elStart)
		local indicesEnd = getIndices(elEnd)
		for i = 1, #indicesStart do
			local idxStart = indicesStart[i]
			local idxEnd = indicesEnd[i]
			if idxEnd == nil then
				break
			end
			if idxStart < idxEnd then
				break
			elseif idxStart > idxEnd then
				local tmp = elStart
				elStart = elEnd
				elEnd = tmp
				break
			end
		end

		local el0
		local elementsToSelect = {}
		local function traverse(el)
			if el:IsValid() == false or el:IsHidden() then
				return false
			end
			if el0 == nil and el == elStart then
				el0 = el
			end
			if el0 ~= nil then
				table.insert(elementsToSelect, el)
				if el == elEnd then
					return true
				end
			end
			for _, item in ipairs(el:GetItems()) do
				if traverse(item) then
					return true
				end
			end
			return false
		end
		traverse(treeView:GetRoot())

		treeView:DeselectAll()
		for _, el in ipairs(elementsToSelect) do
			el:Select()
		end
		return util.EVENT_REPLY_HANDLED
	end
	local isCtrlDown = input.get_key_state(input.KEY_LEFT_CONTROL) ~= input.STATE_RELEASE
		or input.get_key_state(input.KEY_RIGHT_CONTROL) ~= input.STATE_RELEASE
	if treeView:GetSelectableMode() == gui.Table.SELECTABLE_MODE_SINGLE or isCtrlDown == false then
		treeView:DeselectAll()
	end

	local select = true
	if isCtrlDown then
		select = not self:IsSelected()
	end

	self:SetSelected(select, self:ShouldAutoSelectChildren())
	local treeView = self:GetTreeView()
	if util.is_valid(treeView) then
		treeView.m_lastSelectedElement = self
	end
	return util.EVENT_REPLY_HANDLED
end
function gui.PFMTreeViewElement:IsRoot()
	return self:GetParentItem() == nil
end
function gui.PFMTreeViewElement:RemoveItem(item, updateUi)
	if util.is_valid(item) == false then
		return false
	end
	util.remove(item)
	return true
end
function gui.PFMTreeViewElement:UpdateUi()
	if util.is_valid(self.m_vBoxChildren) then
		self.m_vBoxChildren:Update()
	end
	if util.is_valid(self.m_childHBox) then
		self.m_childHBox:Update()
	end
	self:ScheduleUpdate()
	self:FullUpdate()
end
function gui.PFMTreeViewElement:GetIcons()
	return self.m_icons
end
function gui.PFMTreeViewElement:ClearIcons()
	util.remove(self.m_icons)
end
function gui.PFMTreeViewElement:AddIcon(material, styleClass)
	local icon = gui.create("WITexturedRect", self.m_iconBox)
	icon:SetSize(14, 14)
	icon:SetMaterial(material)
	table.insert(self.m_icons, icon)

	self.m_iconBox:SetVisible(true)

	styleClass = styleClass or {}
	if(type(styleClass) ~= "table") then styleClass = {styleClass} end
	for _, sc in ipairs(styleClass) do icon:AddStyleClass(sc) end
	return icon
end
function gui.PFMTreeViewElement:AddUniqueIcon(material, styleClass)
	for _, icon in ipairs(self.m_icons) do
		if
			icon:IsValid()
			and icon:GetMaterial():GetName() == asset.get_normalized_path(material, asset.TYPE_MATERIAL)
		then
			return icon
		end
	end
	return self:AddIcon(material, styleClass)
end
function gui.PFMTreeViewElement:GetHeader()
	return self.m_header
end
function gui.PFMTreeViewElement:GetTreeView()
	return self.m_treeView
end
function gui.PFMTreeViewElement:GetChildContainer()
	return self.m_childHBox
end
function gui.PFMTreeViewElement:InitializeChildBox()
	if util.is_valid(self.m_childHBox) then
		return
	end
	self.m_childHBox = gui.create_hbox(self.m_vBox)
		:SetName("child contents box with prefix")
	-- self.m_childHBox:SetAutoFillContentsToWidth(true)

	self.m_childPrefix = gui.create("WIBase", self.m_childHBox, 0, 0, 18, 0)
	self.m_childPrefix:SetName("child prefix rect")

	self.m_vLine = gui.create("WIRect", self.m_childPrefix, 0, 0, 1, 1)
	self.m_vLine:SetColor(Color(58, 58, 58))
	self.m_vLine:SetName("child vertical line indicator")
	self.m_vLine:SetHorizontalAlignment(gui.ALIGNMENT_CENTER)

	self.m_vBoxChildren = gui.create_vbox(self.m_childHBox)
		:SetName("child contents box")

	self.m_vBoxChildren:AddCallback("OnSizeChanged", function()
		self:SyncChildPrefixHeight()
	end)

	if self:IsCollapsed() then
		self.m_childHBox:SetVisible(false)
	end
end
function gui.PFMTreeViewElement:SyncChildPrefixHeight()
	if util.is_valid(self.m_childPrefix) == false or util.is_valid(self.m_vBoxChildren) == false then
		return
	end
	local h = self.m_vBoxChildren:GetHeight()
	if self.m_childPrefix:GetHeight() ~= h then
		self.m_childPrefix:SetHeight(h)
	end
end
function gui.PFMTreeViewElement:GetChildContentsBox()
	return self.m_childHBox
end
function gui.PFMTreeViewElement:OnSizeChanged(w, h)
	--[[if util.is_valid(self.m_vBox) then
		self.m_vBox:ApplyWidth(w)
		-- We need to update immediately to avoid some weird twitching effects
		self.m_vBox:Update()
	end
	if self.m_skipSizeUpdateSchedule then
		return
	end
	self:ScheduleUpdate()]]
end
function gui.PFMTreeViewElement:OnUpdate()
	if util.is_valid(self.m_vLine) == false then
		return
	end
	if self:IsRoot() and util.is_valid(self.m_header) then
		self.m_header:SetVisible(false)
	end
	self:PruneItems()

	local lastItem = self.m_items[#self.m_items]
	if util.is_valid(lastItem) then
		local y = lastItem:GetY() + lastItem:GetHeader():GetCenterY()
		self.m_vLine:SetVisible(true)
		self.m_vLine:ApplyHeight(y + 1)
	else
		self.m_vLine:SetVisible(false) -- no children left
	end

	for _, els in ipairs(self.m_itemElements) do
		local item = els[1]
		local line = els[2]
		local expandIcon = els[3]
		if item:IsValid() then
			local y = item:GetY() + item:GetHeader():GetCenterY()
			if line:IsValid() then
				line:ApplyX(self.m_vLine:GetX() + 1)
				line:ApplyY(y)
			end
			if #item:GetItems() > 0 or item.m_fPopulate ~= nil then
				local expandIcon = self:InitializeExpandIcon(item)
				if util.is_valid(expandIcon) then
					expandIcon:ApplyX(self.m_vLine:GetX() - expandIcon:GetHalfWidth() + 1)
					expandIcon:ApplyY(y - expandIcon:GetHalfHeight())
				end
			else util.remove(item.m_expandIcon) end
		end
	end

	self:SyncChildPrefixHeight()
	self.m_skipSizeUpdateSchedule = true
	self:SizeToContents(true, true, gui.CHANGE_SOURCE_LAYOUT)
	self.m_skipSizeUpdateSchedule = nil
end
function gui.PFMTreeViewElement:InitializeExpandIcon(item)
	if util.is_valid(item.m_expandIcon) then
		return item.m_expandIcon
	end
	local expandIcon = gui.create("pfm_tree_expand_icon", self.m_childPrefix)
	expandIcon:AddStyleClass("tree__expansion-icon")
	expandIcon:AddCallback("OnExpand", function()
		if item:IsValid() == false then
			return
		end
		local itemParent = item:GetParentItem()
		if util.is_valid(itemParent) == false then
			return
		end
		if item.m_fPopulate then
			item.m_fPopulate(item)
		end
		if util.is_valid(item.m_childHBox) then
			item.m_childHBox:SetVisible(true)
		end
		item:GetTreeView():SetContentsWidthDirty()
		item.m_collapsed = false
		item:CallCallbacks("OnExpand")

		itemParent:FullUpdate()
	end)
	expandIcon:AddCallback("OnCollapse", function()
		if item:IsValid() == false then
			return
		end
		local itemParent = item:GetParentItem()
		if util.is_valid(itemParent) == false then
			return
		end
		if item.m_fPopulate then
			for _, child in ipairs(item:GetItems()) do
				if child:IsValid() then
					child:Remove()
				end
			end
		end
		if util.is_valid(item.m_childHBox) then
			item.m_childHBox:SetVisible(false)
		end
		item:GetTreeView():SetContentsWidthDirty()
		item.m_collapsed = true
		item:CallCallbacks("OnCollapse")

		itemParent:FullUpdate()
	end)
	item:RemoveElementOnRemoval(expandIcon)
	item.m_expandIcon = expandIcon
	if item.m_collapsed then
		expandIcon:Collapse()
	else
		expandIcon:Expand()
	end
	return item.m_expandIcon
end
function gui.PFMTreeViewElement:GetParentItem()
	return self.m_parent
end
function gui.PFMTreeViewElement:GetItems()
	return self.m_items
end
function gui.PFMTreeViewElement:GetItemCount()
	return #self.m_items
end
function gui.PFMTreeViewElement:IsExpanded()
	return not self:IsCollapsed()
end
function gui.PFMTreeViewElement:IsCollapsed()
	return self.m_collapsed
end
function gui.PFMTreeViewElement:Toggle()
	if self:IsCollapsed() then
		self:Expand()
	else
		self:Collapse()
	end
end
function gui.PFMTreeViewElement:CollapseAll()
	self:Collapse()
	for _, item in ipairs(self:GetItems()) do
		if item:IsValid() then
			item:CollapseAll()
		end
	end
end
function gui.PFMTreeViewElement:ExpandAll()
	-- Don't expand if this element would expand dynamically, because this can potentially cause infinite recursions!
	if self.m_fPopulate ~= nil then
		return
	end
	self:Expand()
	for _, item in ipairs(self:GetItems()) do
		if item:IsValid() then
			item:ExpandAll()
		end
	end
end
function gui.PFMTreeViewElement:Collapse()
	if self:IsRoot() then
		return
	end -- Root item can never be collapsed
	if util.is_valid(self.m_expandIcon) then
		self.m_expandIcon:Collapse()
	end
end
function gui.PFMTreeViewElement:FullUpdate()
	if util.is_valid(self.m_treeView) == false then
		return
	end
	self.m_treeView:GetRoot():ScheduleUpdate()
	local parent = self:GetParentItem()
	if parent ~= nil then
		for _, item in ipairs(parent:GetItems()) do
			if item:IsValid() then
				item:ScheduleUpdate()
			end
		end
	end
	while util.is_valid(parent) do
		parent:ScheduleUpdate()
		parent = parent:GetParentItem()
	end
end
function gui.PFMTreeViewElement:Expand(expandParents)
	if util.is_valid(self.m_expandIcon) then
		self.m_expandIcon:Expand()
	end

	if expandParents then
		local parent = self:GetParentItem()
		if util.is_valid(parent) then
			parent:Expand(expandParents)
		end
	end
end
function gui.PFMTreeViewElement:GetExpandIcon()
	return self.m_expandIcon
end
function gui.PFMTreeViewElement:Clear()
	for _, item in ipairs(self.m_items) do
		if item:IsValid() then
			util.remove(item.m_cbRemoved)
			item:Remove()
		end
	end
	self.m_items = {}
	self.m_itemElements = {}
	self.m_identifierToItem = {}
	if util.is_valid(self.m_treeView) then
		self.m_treeView:SetContentsWidthDirty()
	end
	self:ScheduleUpdate()
	self:FullUpdate()
end
function gui.PFMTreeViewElement:GetTextElement()
	return self.m_text
end
function gui.PFMTreeViewElement:GetText()
	return util.is_valid(self.m_text) and self.m_text:GetText() or ""
end
function gui.PFMTreeViewElement:SetText(text)
	if util.is_valid(self.m_text) == false then
		self.m_text = gui.create("WIText", self.m_header)
		self.m_text:SetVerticalAlignment(gui.ALIGNMENT_CENTER)
	end
	self.m_text:SetText(text)

	local treeView = self:GetTreeView()
	if util.is_valid(treeView) then
		treeView:SetContentsWidthDirty()
	end
end
function gui.PFMTreeViewElement:IsSelected()
	return self.m_selected or false
end
function gui.PFMTreeViewElement:Select(selectChildren)
	self:SetSelected(true, selectChildren)
end
function gui.PFMTreeViewElement:Deselect()
	self:SetSelected(false)
end
function gui.PFMTreeViewElement:SetSelected(selected, selectChildren)
	if selected == self.m_selected then
		return
	end
	self.m_selected = selected
	self:UpdateHoverStyle()
	local treeView = self:GetTreeView()
	if util.is_valid(treeView) then
		treeView:OnElementSelectionChanged(self, selected)
	end
	self.m_header:SetState(gui.STATE_SELECTED, selected)
	if selected then
		self:CallCallbacks("OnSelected")
	else
		self:CallCallbacks("OnDeselected")
	end
	self:CallCallbacks("OnSelectionChanged", selected)

	if selected == false or self:ShouldAutoSelectChildren() == false then
		return
	end
	if selectChildren ~= true then
		return
	end
	for _, item in ipairs(self:GetItems()) do
		if item:IsValid() then
			item:Select()
		end
	end
end
function gui.PFMTreeViewElement:GetItemByIdentifier(identifier, recursive)
	local item = self.m_identifierToItem[identifier]
	if item ~= nil or recursive ~= true then
		return item, self
	end
	for _, child in ipairs(self.m_items) do
		if child:IsValid() then
			local item, c = child:GetItemByIdentifier(identifier, recursive)
			if item ~= nil then
				return item, c
			end
		end
	end
end
function gui.PFMTreeViewElement:FindItem(condition, recursive)
	for _, child in ipairs(self.m_items) do
		if child:IsValid() then
			if condition(child) then
				return child
			end
			if recursive then
				local c = child:FindItem(condition, recursive)
				if c ~= nil then
					return c
				end
			end
		end
	end
end
function gui.PFMTreeViewElement:FindItemByText(text, recursive)
	return self:FindItem(function(el)
		return el:GetText() == text
	end, recursive)
end
function gui.PFMTreeViewElement:FindItemByIdentifier(identifier, recursive)
	return self:FindItem(function(el)
		return el:GetIdentifier() == identifier
	end, recursive)
end
function gui.PFMTreeViewElement:SetIdentifier(identifier)
	self.m_identifier = identifier
	if util.is_valid(self.m_parent) then
		self.m_parent.m_identifierToItem[identifier] = self
	end
end
function gui.PFMTreeViewElement:GetIdentifier()
	return self.m_identifier
end
function gui.PFMTreeViewElement:PruneItems(removedItem)
	local function dead(el)
		return el == removedItem or el:IsValid() == false
	end
	for i = #self.m_items, 1, -1 do
		if dead(self.m_items[i]) then
			table.remove(self.m_items, i)
		end
	end
	for i = #self.m_itemElements, 1, -1 do
		local els = self.m_itemElements[i]
		if dead(els[1]) then
			util.remove(els[2])
			table.remove(self.m_itemElements, i)
		end
	end
	self.m_identifierToItem = {}
	for _, item in ipairs(self.m_items) do
		local id = item:GetIdentifier()
		if id ~= nil then
			self.m_identifierToItem[id] = item
		end
	end
end

function gui.PFMTreeViewElement:OnItemRemoved(item)
	if self.m_removing then
		return
	end
	self:PruneItems(item)
	if util.is_valid(self.m_treeView) then
		self.m_treeView:SetContentsWidthDirty()
	end
	self:ScheduleUpdate()
	self:FullUpdate()
end
function gui.PFMTreeViewElement:DetachItem(item, updateUi)
	if updateUi == nil then
		updateUi = true
	end
	if util.is_valid(item.m_treeView) == false then
		return
	end

	util.remove(item.m_cbRemoved)
	item.m_cbRemoved = nil

	local identifier = item:GetIdentifier()
	if util.is_valid(item.m_parent) then
		for i, itemOther in ipairs(item.m_parent.m_items) do
			if itemOther:IsValid() and itemOther == item then
				if identifier ~= nil then
					item.m_parent.m_identifierToItem[identifier] = nil
				end
				table.remove(item.m_parent.m_items, i)
				break
			end
		end

		for i, itemEls in ipairs(item.m_parent.m_itemElements) do
			if itemEls[1]:IsValid() and itemEls[1] == item then
				util.remove(itemEls[2])
				table.remove(item.m_parent.m_itemElements, i)
				break
			end
		end

		if util.is_valid(item.m_expandIcon) then
			item.m_expandIcon:ResetParent()
		end

		item.m_parent:ScheduleUpdate()
	end

	item:ResetParent()
	item.m_treeView = nil
	item.m_parent = nil

	if updateUi then
		self:GetTreeView():SetContentsWidthDirty()
		self:ScheduleUpdate()
		self.m_treeView:GetRoot():ScheduleUpdate()
	end
end
function gui.PFMTreeViewElement:FindItemIndex(item)
	for i, itemOther in ipairs(self.m_items) do
		if util.is_same_object(itemOther, item) then
			return i - 1
		end
	end
end
function gui.PFMTreeViewElement:AttachItem(item, insertIndex)
	local parent = item:GetParentItem()
	if util.is_valid(parent) then
		parent:DetachItem(item)
	end

	self:InitializeChildBox()
	if insertIndex == nil then
		item:SetParent(self.m_vBoxChildren)
	else
		item:SetParent(self.m_vBoxChildren, insertIndex)
	end
	item.m_treeView = self.m_treeView
	item.m_parent = self

	local hLine = gui.create("WIRect", self.m_childPrefix)
	hLine:SetSize(9, 1)
	hLine:SetColor(Color(58, 58, 58))
	item:RemoveElementOnRemoval(hLine)

	if insertIndex ~= nil then
		assert(insertIndex + 1 <= #self.m_itemElements + 1)
		assert(insertIndex + 1 <= #self.m_items + 1)
		table.insert(self.m_itemElements, insertIndex + 1, { item, hLine })
		table.insert(self.m_items, insertIndex + 1, item)
	else
		table.insert(self.m_itemElements, { item, hLine })
		table.insert(self.m_items, item)
	end
	local identifier = item:GetIdentifier()
	if identifier ~= nil then
		self.m_identifierToItem[identifier] = item
	end

	if util.is_valid(item.m_expandIcon) then
		item.m_expandIcon:SetParent(self.m_childPrefix)
	end

	item.m_cbRemoved = item:AddCallback("OnRemove", function()
		if self:IsValid() then
			self:OnItemRemoved(item)
		end
	end)

	self:GetTreeView():SetContentsWidthDirty()
	self:ScheduleUpdate()
	self.m_treeView:GetRoot():ScheduleUpdate()
end
function gui.PFMTreeViewElement:AddItem(text, fPopulate, insertIndex, identifier)
	self:InitializeChildBox()
	local item = gui.create("pfm_tree_view_element")
	item:SetText(text)
	item.m_fPopulate = fPopulate
	self:AttachItem(item, insertIndex)

	if identifier ~= nil then
		item:SetIdentifier(identifier)
		item:SetName(identifier:replace("/", "_"))
	end
	return item
end
gui.register("pfm_tree_view_element", gui.PFMTreeViewElement)

------------------------

util.register_class("gui.PFMTreeExpandIcon", gui.Base)
function gui.PFMTreeExpandIcon:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(9, 9)

	self:AddStyleClass("expansion-icon")

	self:SetMouseInputEnabled(true)
	self:Collapse(true)
end
function gui.PFMTreeExpandIcon:IsCollapsed()
	return self.m_collapsed or false
end
function gui.PFMTreeExpandIcon:Expand()
	if self:IsCollapsed() == false then
		return
	end
	self:RemoveStyleClass("expansion-icon--expand")
	self:AddStyleClass("expansion-icon--collapse")
	self.m_collapsed = false
	self:CallCallbacks("OnExpand")
	self:RefreshSkin()
end
function gui.PFMTreeExpandIcon:Collapse(force)
	if self:IsCollapsed() and not force then
		return
	end
	self:RemoveStyleClass("expansion-icon--collapse")
	self:AddStyleClass("expansion-icon--expand")
	self.m_collapsed = true
	self:CallCallbacks("OnCollapse")
	self:RefreshSkin()
end
function gui.PFMTreeExpandIcon:Toggle()
	if self:IsCollapsed() then
		self:Expand()
	else
		self:Collapse()
	end
end
function gui.PFMTreeExpandIcon:MouseCallback(button, state, mods)
	if button == input.MOUSE_BUTTON_LEFT then
		if state == input.STATE_RELEASE then
			self:Toggle()
		end
		return util.EVENT_REPLY_HANDLED
	end
	return util.EVENT_REPLY_UNHANDLED
end
gui.register("pfm_tree_expand_icon", gui.PFMTreeExpandIcon)
