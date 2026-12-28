-- SPDX-FileCopyrightText: (c) 2026 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

function gui.PFMActorEditor:OnControlSelected(actor, actorData, udmComponent, controlData)
	local memberInfo = self:GetMemberInfo(actor, controlData.path)
	if memberInfo == nil then
		-- TODO: Members can become invalid if, for example, an actor's model has changed. In this case, the entire tree in the actor editor should be reloaded!
		console.print_warning(
			"Attempted to access member info for property '"
				.. controlData.path
				.. "' for actor '"
				.. tostring(actor)
				.. "', but member is no longer valid!"
		)
		return
	end

	local baseMemberName = memberInfo.name
	local t = string.split(baseMemberName, "/")
	baseMemberName = t[#t]

	local function get_translated_value(controlData)
		local val = controlData.getValue()
		if val ~= nil then
			if controlData.translateToInterface ~= nil then
				val = controlData.translateToInterface(val)
			end
		end
		return val
	end

	local ctrl
	local container
	local animSetControls = self:AddComponentPropertyGroup(actor, udmComponent).controlElement
	if controlData.path ~= nil then
		local displayName, description = pfm.util.get_localized_property_name(udmComponent:GetType(), memberInfo.name)
		if memberInfo:HasFlag(ents.ComponentInfo.MemberInfo.FLAG_READ_ONLY_BIT) then
			local elText, wrapper, c = animSetControls:AddText(baseMemberName, displayName, controlData.default or "")
			if controlData.getValue ~= nil then
				controlData.updateControlValue = function()
					if elText:IsValid() == false then
						return
					end
					local val = get_translated_value(controlData)
					if val ~= nil then
						elText:SetText(val)
					end
				end
			end
			ctrl = wrapper
			container = c
		elseif memberInfo.type == ents.MEMBER_TYPE_ELEMENT then
			local bt, wrapper, c = animSetControls:AddButton(
				locale.get_text("edit") .. " " .. displayName:Resolve(),
				memberInfo.name,
				function()
					local filmmaker = tool.get_filmmaker()
					local tab, el = filmmaker:OpenWindow("element_viewer")
					filmmaker:GoToWindow("element_viewer")
					if util.is_valid(el) then
						local elUdm = controlData.getValue()
						local rootPath
						if memberInfo.metaData ~= nil then
							rootPath = memberInfo.metaData:GetValue("rootPath", udm.TYPE_STRING)
						end
						el:InitializeFromUdmElement(elUdm, nil, function()
							local entActor, c, memberIdx, info = controlData.getActor()
							if info == nil then
								return true
							end
							if controlData.set ~= nil then
								controlData.set(udmComponent, elUdm)
								udmComponent:SyncUdmPropertyToEntity(memberInfo.name, true)
							end
							-- c:OnMemberValueChanged(memberIdx)
							return true
						end, rootPath)
					end
				end
			)
			ctrl = bt
			container = c
		else
			local propInfo = {}
			if memberInfo:IsEnum() then
				local enumValues = {}
				for i, v in ipairs(memberInfo:GetEnumValues()) do
					local name = memberInfo:ValueToEnumName(v)
					if name ~= "Count" then
						table.insert(enumValues, { tostring(v), name })
					end
				end
				propInfo.enumValues = enumValues
			end
			propInfo.defaultValue = controlData.default
			propInfo.minValue = memberInfo.minValue
			propInfo.maxValue = memberInfo.maxValue
			propInfo.unit = controlData.unit
			propInfo.specializationType = memberInfo.specializationType
			local translateToInterface = function(val)
				if controlData.translateToInterface ~= nil then
					val = controlData.translateToInterface(val)
				end
				return val
			end
			local translateFromInterface = function(val)
				if controlData.translateFromInterface ~= nil then
					val = controlData.translateFromInterface(val)
				end
				return val
			end
			if udm.is_numeric_type(memberInfo.type) then
				local channel = self:GetAnimationChannel(actorData.actor, controlData.path, false)
				local hasExpression = (channel ~= nil and channel:GetExpression() ~= nil)
				if hasExpression == false then
					if memberInfo.specializationType == ents.ComponentInfo.MemberInfo.SPECIALIZATION_TYPE_DISTANCE then
						propInfo.unit = locale.get_text("symbol_meters")
						translateToInterface = function(val)
							return util.units_to_metres(val)
						end
						translateFromInterface = function(val)
							return util.metres_to_units(val)
						end
					elseif
						memberInfo.specializationType
						== ents.ComponentInfo.MemberInfo.SPECIALIZATION_TYPE_LIGHT_INTENSITY
					then
						-- TODO
						propInfo.unit = locale.get_text("symbol_lumen") --(self:GetIntensityType() == ents.LightComponent.INTENSITY_TYPE_CANDELA) and locale.get_text("symbol_candela") or locale.get_text("symbol_lumen")
					end
				end
			end
			if memberInfo.specializationType == ents.ComponentInfo.MemberInfo.SPECIALIZATION_TYPE_FILE then
				local meta = memberInfo.metaData or udm.create_element()
				propInfo.basePath = meta:GetValue("basePath")
				propInfo.rootPath = meta:GetValue("rootPath")
				propInfo.stripExtension = meta:GetValue("stripExtension")
				propInfo.extensions = meta:Get("extensions"):ToTable()
				propInfo.assetType = meta:GetValue("assetType")
			end
			local wrapper = animSetControls:AddPropertyControl(memberInfo.type, memberInfo.name, displayName, propInfo)
			if wrapper ~= nil then
				pfm.call_event_listeners(
					"OnActorPropertyControlAdded",
					actor,
					controlData.path,
					{
						type = memberInfo.type,
						flags = memberInfo:GetFlags()
					},
					wrapper,
					animSetControls
				)
				wrapper:SetValueTranslationFunctions(translateToInterface, translateFromInterface)

				ctrl = wrapper:GetWrapperElement()
				container = wrapper:GetContainerElement()
				local val = false
				if controlData.getValue ~= nil then
					val = controlData.getValue()
				end
				wrapper:SetValue(val)
				wrapper:SetOnChangeValueHandler(function(val, isFinal, initialValue)
					if self.m_skipUpdateCallback then
						return
					end
					if controlData.set ~= nil then
						local inputData
						if initialValue ~= nil then
							inputData = {
								initialValue = initialValue,
							}
						end
						controlData.set(udmComponent, val, nil, nil, isFinal, inputData)
					end
				end)

				controlData.updateControlValue = function()
					local val = controlData.getValue()
					if val ~= nil then
						wrapper:SetValue(val)
					end
				end
			end
		end
	end
	if util.is_valid(ctrl) == false then
		if controlData.addControl then
			ctrl = controlData.addControl(animSetControls, function(value)
				self:ApplyComponentChannelValue(self, udmComponent, controlData, nil, value)
			end)
		else
			ctrl = self:AddSliderControl(udmComponent, controlData)
			if controlData.unit then
				ctrl:SetUnit(controlData.unit)
			end
		end
	end
	if ctrl ~= nil then
		ctrl:AddCallback("PopulateContextMenu", function(ctrl, context)
			local propData = { actorData = actorData, controlData = controlData }
			self:PopulatePropertyContextMenu(context, { propData }, propData)
		end)

		local identifier = memberInfo.name:replace("/", "_")
		ctrl:SetName(identifier)

		local metaInfoOpt = memberInfo:FindTypeMetaData(ents.ComponentInfo.MemberInfo.TYPE_META_DATA_OPTIONAL)
		if metaInfoOpt ~= nil and util.is_valid(container) then
			local elCheckbox = gui.create("WICheckbox")
			elCheckbox:SetTooltip(gui.Loc("pfm_click_toggle_property"))
			container:AddIcon(elCheckbox)

			local componentName, memberName =
				ents.PanimaComponent.parse_component_channel_path(panima.Channel.Path(controlData.path))
			local optPropName = "ec/" .. componentName .. "/" .. metaInfoOpt.enabledProperty
			local elOverlay
			local cb
			local function initCallback()
				if cb ~= nil then
					return
				end
				local c = actor:FindComponent(componentName)
				cb = c:AddChangeListener(metaInfoOpt.enabledProperty, function(c, newVal)
					elOverlay:SetVisible(not newVal)
					elCheckbox:SetChecked(newVal)
				end)
			end
			initCallback()

			local toggling = false
			local function toggle()
				if toggling then
					return
				end
				toggling = true
				local curVal = actor:GetMemberValue(optPropName) or false
				local cmd =
					pfm.create_command("set_actor_property", actor, optPropName, curVal, not curVal, udm.TYPE_BOOLEAN)

				cmd:Execute()

				initCallback()
				toggling = false
			end

			local curVal = actor:GetMemberValue(optPropName) or false
			elOverlay = gui.create("optional_overlay", ctrl, 0, 0, ctrl:GetWidth(), ctrl:GetHeight(), 0, 0, 1, 1)
			elOverlay:SetZPos(100)
			elOverlay:SetVisible(not curVal)
			elCheckbox:SetChecked(curVal)
			elOverlay:AddCallback("OnRemove", function()
				util.remove(cb)
			end)
			elOverlay:AddCallback("OnClicked", toggle)
			elOverlay:SetText(memberName:GetBack())

			elCheckbox:AddCallback("OnChange", toggle)
		end
	end
	self:SetComponentPropertyGroupsDirty()
	self:UpdateControlValue(controlData)
	self:CallCallbacks("OnControlSelected", actor, udmComponent, controlData, ctrl, container)
	return ctrl, container
end

function gui.PFMActorEditor:AddControl(
	entActor,
	component,
	actorData,
	componentData,
	udmComponent,
	item,
	controlData,
	identifier
)
	local actor = udmComponent:GetActor()
	local memberInfo = (actor ~= nil) and self:GetMemberInfo(actor, controlData.path) or nil
	if memberInfo == nil then
		return
	end
	controlData.translateToInterface = controlData.translateToInterface or function(val)
		return val
	end
	controlData.translateFromInterface = controlData.translateFromInterface or function(val)
		return val
	end

	local isBaseProperty = false -- not ents.is_member_type_animatable(memberInfo.type)
	local baseItem = item -- isBaseProperty and componentData.itemBaseProps or item

	local componentName, memberName =
		ents.PanimaComponent.parse_component_channel_path(panima.Channel.Path(controlData.path))
	local isAnimatedComponent = (componentName == "animated")

	local memberComponents = string.split(memberName:GetString(), "/")
	local isBone = (#memberComponents >= 2 and memberComponents[1] == "bone")

	local propertyPathComponents = string.split(controlData.name, "/")
	local subPath = "ec/" .. componentName .. "/"

	--[[local metaInfo = memberInfo:FindTypeMetaData(ents.ComponentInfo.MemberInfo.TYPE_META_DATA_PARENT)
	if(metaInfo ~= nil) then
		local id = "ec/" .. componentName .. "/" .. metaInfo.parentProperty
		id = util.Path.CreateFilePath(id)
		id:PopBack()
		id = id:GetString()
		id = id:sub(1,#id -1)
		local item = self.m_tree:GetRoot():GetItemByIdentifier(id,true)
		if(item ~= nil) then subPath = subPath .. "bone/" table.remove(propertyPathComponents,1) baseItem = item end
	end]]

	local iPathPropName = 2
	if isBone then
		-- We want the bones to show in a hierarchical order.
		-- This is currently not possible with the component property system, so
		-- for now it's hardcoded here.
		local boneName = memberComponents[2]
		local mdl = entActor:GetModel()
		local skeleton = (mdl ~= nil) and mdl:GetSkeleton() or nil
		local bone = (skeleton ~= nil) and skeleton:GetBone(skeleton:LookupBone(boneName)) or nil
		local parent = (bone ~= nil) and bone:GetParent() or nil
		if parent ~= nil then
			local id = "ec/animated/bone/" .. parent:GetName()
			local itemActor = self:GetActorEntry(tostring(entActor:GetUuid()))
			local item = util.is_valid(itemActor) and itemActor:GetItemByIdentifier(id, true) or nil
			if item ~= nil then
				subPath = subPath .. "bone/"
				table.remove(propertyPathComponents, 1)
				iPathPropName = iPathPropName - 1
				baseItem = item
			end
		end
	end

	for i = 1, #propertyPathComponents - 1 do
		local cname = propertyPathComponents[i]
		subPath = subPath .. cname

		local cnameItem = baseItem:GetItemByIdentifier(subPath)
		local childItem
		if util.is_valid(cnameItem) then
			childItem = cnameItem
		else
			childItem = baseItem:AddItem(cname, nil, nil, subPath)
			childItem:SetName(util.Path.CreateFilePath(subPath):GetBack())
		end
		baseItem = childItem
		subPath = subPath .. "/"
		if isBone and i == iPathPropName then
			childItem.__boneMouseEvent = childItem.__boneMouseEvent
				or childItem:AddCallback("OnMouseEvent", function(tex, button, state, mods)
					if button == input.MOUSE_BUTTON_RIGHT then
						if state == input.STATE_PRESS then
							local boneName = memberComponents[2]
							local mdlName = actor:GetModel()
							local mdl = (mdlName ~= nil) and game.load_model(mdlName) or nil
							local boneId = (mdl ~= nil) and mdl:LookupBone(boneName) or -1
							if boneId ~= -1 then
								local skeleton = mdl:GetSkeleton()
								local bone = skeleton:GetBone(boneId)
								local numParents = 0
								local parent = bone:GetParent()

								while parent ~= nil do
									numParents = numParents + 1
									parent = parent:GetParent()
								end

								if numParents >= 2 then
									local pContext = gui.open_context_menu(self)
									if util.is_valid(pContext) == false then
										return
									end

									local ikItem, ikMenu =
										pContext:AddSubMenu(gui.Loc("pfm_actor_editor_add_ik_control"))
									ikItem:SetName("add_ik_control")
									parent = bone:GetParent():GetParent()
									for i = 2, numParents do
										local subItem = ikMenu:AddItem(
											gui.Loc(
												"pfm_actor_editor_add_ik_control_chain",
												{ i + 1, parent:GetName() }
											),
											function()
												self:AddIkController(actor, boneName, i + 1)
											end
										)
										subItem:SetName("ik_control_chain_" .. tostring(i + 1))
										parent = parent:GetParent()
									end
									ikMenu:Update()

									pContext:Update()
								end
							end
						end
						return util.EVENT_REPLY_HANDLED
					end
				end)
		end
	end

	local displayName, description = pfm.util.get_localized_property_name(identifier)

	local child = baseItem:AddItem(displayName, nil, nil, identifier)
	child:AddStyleClass("editor__actor-property")
	child:SetName(util.Path.CreateFilePath(identifier):GetBack())
	if description ~= nil then
		child:SetTooltip(description)
	end
	child:AddCallback("OnMouseEvent", function(tex, button, state, mods)
		if button == input.MOUSE_BUTTON_RIGHT then
			local pContext = gui.open_context_menu(self)
			if util.is_valid(pContext) == false then
				return
			end

			self:PopulatePropertyContextMenu(pContext, self:GetSelectedProperties(), {
				actorData = actorData,
				controlData = controlData,
			})
			pContext:Update()
			return util.EVENT_REPLY_HANDLED
		elseif button == input.MOUSE_BUTTON_LEFT then
			if state == input.STATE_PRESS then
				self:StartConstraintDragAndDropMode(child, controlData.path)
			else
				self:EndConstraintDragAndDropMode()
			end
		end
	end)

	local ctrl
	local container
	local selectedCount = 0
	local uid = tostring(actor:GetUniqueId())
	local function releaseControl()
		if self:IsValid() == false then
			return
		end
		if util.is_valid(ctrl) then
			self:CallCallbacks("OnControlDeselected", udmComponent, controlData, ctrl)
		end
		self:UnregisterActiveControl(uid, controlData.path)
		if util.is_valid(container) then
			container:Remove()
		end
		ctrl = nil
		container = nil
		selectedCount = 0
		self:SetComponentPropertyGroupsDirty()
	end
	local fOnDeselected = function()
		self:CallCallbacks("OnPropertySelected", udmComponent, item, controlData.name, false)
		selectedCount = selectedCount - 1
		if selectedCount > 0 then
			return
		end
		releaseControl()
	end
	local fOnSelected = function(item)
		self:CallCallbacks("OnPropertySelected", udmComponent, item, controlData.name, true)
		local itemParent = item:GetParentItem()
		while util.is_valid(itemParent) do
			local udmEl = self:GetCollectionUdmObject(itemParent)
			if util.get_type_name(udmEl) == "Actor" then
				local itemActor = self:GetCollectionTreeItem(tostring(udmEl:GetUniqueId()))
				if util.is_valid(itemActor) then
					itemActor:SetSelected(true, false)
				end
				break
			end
			itemParent = itemParent:GetParentItem()
		end

		selectedCount = selectedCount + 1
		if selectedCount > 1 or util.is_valid(ctrl) then
			return
		end
		ctrl, container = self:OnControlSelected(actor, actorData, udmComponent, controlData)
		if ctrl ~= nil then
			self:RegisterActiveControl(uid, controlData.path, {
				actor = actor,
				control = ctrl,
				container = container,
				controlData = controlData,
			})
		end
	end
	if controlData.type == "bone" then
		local function add_item(parent, name)
			local item = parent:AddItem(name)
			item:AddCallback("OnSelected", fOnSelected)
			item:AddCallback("OnDeselected", fOnDeselected)
			return item
		end

		local childPos = child:AddItem("pos")
		add_item(childPos, "x")
		add_item(childPos, "y")
		add_item(childPos, "z")

		local childRot = child:AddItem("rot")
		add_item(childRot, "x")
		add_item(childRot, "y")
		add_item(childRot, "z")
	else
		child:AddCallback("OnSelected", fOnSelected)
		child:AddCallback("OnDeselected", fOnDeselected)
	end
	child:AddCallback("OnRemove", releaseControl)
	return ctrl, child
end

function gui.PFMActorEditor:AddComponentPropertyGroup(actor, udmComponent)
	local uuid = tostring(actor:GetUniqueId())
	local ctype = (type(udmComponent) == "string") and udmComponent or udmComponent:GetType()
	if
		self.m_componentPropertyGroups[uuid] ~= nil
		and self.m_componentPropertyGroups[uuid].componentGroups[ctype] ~= nil
	then
		return self.m_componentPropertyGroups[uuid].componentGroups[ctype]
	end
	local actorGroup
	if self.m_componentPropertyGroups[uuid] ~= nil then
		actorGroup = self.m_componentPropertyGroups[uuid].collapsibleGroup
	end
	if util.is_valid(actorGroup) == false then
		local collapsible = gui.create("collapsible_group", self.m_propertyContainer)
		collapsible:AddStyleClass("editor__actor")
		collapsible:SetHorizontalAlignment(gui.ALIGNMENT_FILL)
		collapsible:SetGroupName(actor:GetName())
		collapsible:Expand()
		actorGroup = collapsible
		self.m_componentPropertyGroups[uuid] = { collapsibleGroup = collapsible, componentGroups = {} }
	end
	local collapsible = actorGroup:AddGroup(locale.get_text("c_" .. ctype))
	collapsible:AddStyleClass("editor__actor-component")
	collapsible:Expand()
	local collapsibleContents = collapsible:GetContents()

	local animSetControls = gui.create(
		"pfm_property_controls",
		collapsibleContents,
		0,
		0,
		collapsibleContents:GetWidth(),
		collapsibleContents:GetHeight()
	)
	animSetControls:AddStyleClass("editor__actor-property")
	animSetControls:SetHorizontalAlignment(gui.ALIGNMENT_FILL)
	animSetControls:SetName("property_controls")
	animSetControls:GetControlsMenu():AddCallback("OnControlAdded", function(el, name, ctrl, wrapper)
		if wrapper ~= nil then
			wrapper:AddCallback("OnValueChanged", function()
				local filmmaker = tool.get_filmmaker()
				filmmaker:TagRenderSceneAsDirty()
			end)
		end
	end)

	self.m_componentPropertyGroups[uuid].componentGroups[ctype] = {
		collapsibleGroup = collapsible,
		controlElement = animSetControls:GetControlsMenu(),
	}
	return self.m_componentPropertyGroups[uuid].componentGroups[ctype]
end

function gui.PFMActorEditor:ClearEmptyComponentPropertyGroups()
	local tNew = {}
	for uuid, actorGroupData in pairs(self.m_componentPropertyGroups) do
		local tNewGroups = {}
		local n = 0
		for ctype, group in pairs(actorGroupData.componentGroups) do
			if not group.collapsibleGroup:IsValid() or group.controlElement:GetControlCount() == 0 then
				util.remove(group.collapsibleGroup)
			else
				tNewGroups[ctype] = group
				n = n + 1
			end
		end
		if n == 0 then
			util.remove(actorGroupData.collapsibleGroup)
		else
			actorGroupData.componentGroups = tNewGroups
			tNew[uuid] = actorGroupData
		end
	end
	self.m_componentPropertyGroups = tNew
end
function gui.PFMActorEditor:RegisterActiveControl(uid, path, data)
	self.m_activeControls[uid] = self.m_activeControls[uid] or {}
	self.m_activeControls[uid][path] = data
end
function gui.PFMActorEditor:UnregisterActiveControl(uid, path)
	local t = self.m_activeControls[uid]
	if t == nil then
		return
	end
	t[path] = nil
	if table.is_empty(t) then
		self.m_activeControls[uid] = nil
	end
end
