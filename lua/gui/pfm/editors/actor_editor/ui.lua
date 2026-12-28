-- SPDX-FileCopyrightText: (c) 2023 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

function gui.PFMActorEditor:InitializeNavigationBar()
	self.m_btHome = gui.PFMButton.create(self.m_nav,"nav-home",function()
		if(self.m_rootNode == nil) then return end
		self:GetHistory():Clear()
		self:GetHistory():Add(self.m_rootNode)
	end)
	self.m_btHome:SetEnabled(false)

	self.m_btUp = gui.PFMButton.create(self.m_nav,"nav-up",function()
		print("TODO")
	end)
	self.m_btUp:SetupContextMenu(function(pContext)
		print("TODO")
	end)
	self.m_btUp:SetEnabled(false)

	self.m_btBack = gui.PFMButton.create(self.m_nav,"nav-back",function()
		self:GetHistory():GoBack()
	end)
	self.m_btBack:SetupContextMenu(function(pContext)
		local history = self:GetHistory()
		local pos = history:GetCurrentPosition()
		if(pos > 1) then
			for i=pos -1,1,-1 do
				local el = history:Get(i)
				pContext:AddItem(el:GetName(),function()
					history:SetCurrentPosition(i)
				end)
			end
		end
		pContext:AddLine()
		pContext:AddItem(locale.get_text("pfm_reset_history"),function()
			history:Clear()
		end)
	end)
	self.m_btBack:SetEnabled(false)

	self.m_btForward = gui.PFMButton.create(self.m_nav,"nav-forward",function()
		self:GetHistory():GoForward()
	end)
	self.m_btForward:SetupContextMenu(function(pContext)
		local history = self:GetHistory()
		local pos = history:GetCurrentPosition()
		local numItems = #history
		if(pos < numItems) then
			for i=pos +1,numItems do
				local el = history:Get(i)
				pContext:AddItem(el:GetName(),function()
					history:SetCurrentPosition(i)
				end)
			end
		end
		pContext:AddLine()
		pContext:AddItem(locale.get_text("pfm_reset_history"),function()
			history:Clear()
		end)
	end)
	self.m_btForward:SetEnabled(false)
end

function gui.PFMActorEditor:SaveUiState(data)
	local udmTree = data:Add("tree")
	local function get_items(parent)
		local t = {}
		for _, item in ipairs(parent:GetItems()) do
			if item:IsValid() and (item:IsExpanded() or item:IsSelected()) then
				local tChildren = get_items(item)
				table.insert(t, {
					item = item,
					children = tChildren,
				})
			end
		end
		return t
	end

	local function write_items(t, udmParent)
		for _, itemInfo in ipairs(t) do
			local item = itemInfo.item
			local identifier = item:GetIdentifier()
			local udmItem = udmParent:Add(identifier)
			if item:IsExpanded() then
				udmItem:SetValue("expanded", udm.TYPE_BOOLEAN, true)
			end
			if item:IsSelected() then
				udmItem:SetValue("selected", udm.TYPE_BOOLEAN, true)
			end
			if item:IsExpanded() and #itemInfo.children > 0 then
				local udmChild = udmItem:Add("children")
				write_items(itemInfo.children, udmChild)
			end
		end
	end
	local targetItems = get_items(self.m_tree:GetRoot())
	write_items(targetItems, udmTree)
end
function gui.PFMActorEditor:RestoreUiState(data)
	local udmTree = data:Get("tree")
	if udmTree:IsValid() == false then
		return
	end
	local function read_items(parent, udmParent)
		for name, udmChild in pairs(udmParent:GetChildren()) do
			local child = parent:GetItemByIdentifier(name, false)
			if util.is_valid(child) then
				if udmChild:GetValue("expanded") then
					child:Expand()
					child:Update()
				end
				if udmChild:GetValue("selected") then
					child:Select(false)
				end
				read_items(child, udmChild:Get("children"))
			end
		end
	end
	read_items(self.m_tree:GetRoot(), udmTree)
end
