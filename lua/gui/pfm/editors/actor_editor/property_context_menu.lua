-- SPDX-FileCopyrightText: (c) 2026 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

function gui.PFMActorEditor:PopulatePropertyContextMenu(context, propDatas, clickedPropData)
	local pm = pfm.get_project_manager()
	local animManager = pm:GetAnimationManager()
	if animManager ~= nil then
		--[[local enable_expr_icon
		enable_expr_icon = function(enabled)
			self:DoUpdatePropertyIcons(actorData, clickedControlData)
		end
		local pm = pfm.get_project_manager()
		local animManager = pm:GetAnimationManager()
		if animManager ~= nil and animManager:GetValueExpression(actorData.actor, clickedControlData.path) ~= nil then
			enable_expr_icon(true)
		end]]

		local hasExpr = false
		for _, pd in ipairs(propDatas) do
			if animManager:GetValueExpression(pd.actorData.actor, pd.controlData.path) ~= nil then
				hasExpr = true
				break
			end
		end
		if hasExpr then
			context
				:AddItem(gui.Loc("pfm_clear_expression"), function()
					local cmd = pfm.create_command("composition")
					for _, pd in ipairs(propDatas) do
						cmd:AddSubCommand(
							"set_property_expression",
							tostring(pd.actorData.actor:GetUniqueId()),
							pd.controlData.path,
							nil,
							pd.controlData.type
						)
					end
					pfm.undoredo.push("set_property_expression", cmd)()
				end)
				:SetName("clear_expression")
			if #propDatas == 1 then
				context
					:AddItem(gui.Loc("pfm_copy_expression"), function()
						local expr = animManager:GetValueExpression(
							clickedPropData.actorData.actor,
							clickedPropData.controlData.path
						)
						if expr == nil then
							return
						end
						util.set_clipboard_string(expr)
					end)
					:SetName("copy_expression")
			end
		end
		if #propDatas == 1 then
			context
				:AddItem(gui.Loc("pfm_set_expression"), function()
					self:OpenPropertyExpressionWindow(clickedPropData.actorData, clickedPropData.controlData)
				end)
				:SetName("set_expression")
		end
		if #propDatas == 1 and clickedPropData.controlData.path ~= nil then
			context
				:AddItem(gui.Loc("pfm_copy_property_path"), function()
					util.set_clipboard_string(
						ents.create_uri(clickedPropData.actorData.actor:GetUniqueId(), clickedPropData.controlData.path)
					)
				end)
				:SetName("copy_property_path")
		end
		local cdsWithAnimData = {}
		local cdsWithoutAnimData = {}
		for _, pd in ipairs(propDatas) do
			local anim, channel = animManager:FindAnimationChannel(pd.actorData.actor, pd.controlData.path, false)
			if channel ~= nil then
				table.insert(cdsWithAnimData, {
					actorData = pd.actorData,
					controlData = pd.controlData,
					anim = anim,
					channel = channel,
				})
			else
				table.insert(cdsWithoutAnimData, {
					actorData = pd.actorData,
					controlData = pd.controlData,
				})
			end
		end
		if #cdsWithAnimData > 0 then
			context
				:AddItem(gui.Loc("pfm_clear_animation"), function()
					tool.get_filmmaker()
					local cmd = pfm.create_command("composition")
					local actors = {}
					for _, cdData in ipairs(cdsWithAnimData) do
						local controlData = cdData.controlData
						tool.get_filmmaker():MakeActorPropertyAnimated(
							cdData.actorData.actor,
							controlData.path,
							controlData.type,
							false,
							nil,
							cmd
						)
						actors[cdData.actorData.actor] = true
					end
					pfm.undoredo.push("clear_property_animation", cmd)()
					for actor, _ in pairs(actors) do
						tool.get_filmmaker():UpdateActorAnimationState(actor, false)
					end
				end)
				:SetName("clear_animation")
		end
		if #cdsWithoutAnimData > 0 then
			context
				:AddItem(gui.Loc("pfm_make_animated"), function()
					local cmd = pfm.create_command("composition")
					local actors = {}
					for _, cdData in ipairs(cdsWithoutAnimData) do
						tool.get_filmmaker():MakeActorPropertyAnimated(
							cdData.actorData.actor,
							cdData.controlData.path,
							cdData.controlData.type,
							nil,
							nil,
							cmd
						)
						actors[cdData.actorData.actor] = true
					end
					pfm.undoredo.push("make_property_animated", cmd)()
					for actor, _ in pairs(actors) do
						tool.get_filmmaker():UpdateActorAnimationState(actor, true)
					end
				end)
				:SetName("make_animated")

			local controlDataMemberInfos = {}
			for _, pd in ipairs(propDatas) do
				local memberInfo = self:GetMemberInfo(pd.actorData.actor, pd.controlData.path)
				if memberInfo ~= nil and memberInfo.default ~= nil then
					table.insert(controlDataMemberInfos, {
						memberInfo = memberInfo,
						actorData = pd.actorData,
						controlData = pd.controlData,
					})
				end
			end

			if #controlDataMemberInfos > 0 then
				context
					:AddItem(gui.Loc("pfm_set_to_default"), function()
						local cmd = pfm.create_command("composition")
						for _, cdInfo in ipairs(controlDataMemberInfos) do
							local controlData = cdInfo.controlData
							local memberInfo = self:GetMemberInfo(cdInfo.actorData.actor, controlData.path)
							if memberInfo ~= nil and memberInfo.default ~= nil then
								tool.get_filmmaker():ChangeActorPropertyValue(
									cdInfo.actorData.actor,
									controlData.path,
									memberInfo.type,
									controlData.getValue(),
									memberInfo.default,
									nil,
									nil,
									cmd
								)
							end
						end
						pfm.undoredo.push("change_animation_value", cmd)()
					end)
					:SetName("reset_to_base_value")
			end
		end
	end

	local function init_props(props)
		local hasControlData = false
		for i, propOther in ipairs(props) do
			if propOther.controlData == clickedPropData.controlData then
				if i ~= 1 then
					-- Make sure that the context menu property is the first in the list
					local tmp = props[1]
					props[1] = propOther
					props[i] = tmp
				end
				hasControlData = true
				break
			end
		end

		if hasControlData == false then
			table.insert(props, 1, { actorData = clickedPropData.actorData, controlData = clickedPropData.controlData })
		end
	end

	local props = self:GetSelectedPoseProperties()
	init_props(props)
	if #props > 0 then
		local constraintProps = props
		if #constraintProps > 2 then
			constraintProps = { { actorData = clickedPropData.actorData, controlData = clickedPropData.controlData } }
		end -- If more than two properties are selected, we'll only show self-contained constraints for the property that was clicked
		if constraintProps[1].controlData == clickedPropData.controlData then
			local t = {}
			for _, propData in ipairs(constraintProps) do
				table.insert(t, {
					actor = propData.actorData.actor,
					path = propData.controlData.path,
				})
			end

			local ctItem, ctMenu = context:AddSubMenu(gui.Loc("pfm_add_constraint"))
			ctItem:SetName("add_constraint")
			if self:AddContextMenuConstraintOptions(context, t[1], t[2]) == false then
				context:RemoveSubMenu(ctMenu)
			else
				ctMenu:Update()
			end
		end
	end

	props = self:GetSelectedProperties()
	init_props(props)
	if
		#propDatas == 1
		and util.is_valid(clickedPropData.controlData.treeElement)
		and clickedPropData.controlData.treeElement.__elDriverActorData ~= nil
		and util.is_valid(clickedPropData.controlData.treeElement.__elDriverActorData.icon)
	then
		-- Don't allow adding driver if there already is one
	elseif #props > 0 then
		local prop = props[1]
		if clickedPropData.controlData.type < udm.TYPE_COUNT then
			context
				:AddItem(gui.Loc("pfm_add_driver"), function()
					local actor = self:CreatePresetActor(gui.PFMActorEditor.ACTOR_PRESET_TYPE_ANIMATION_DRIVER, {
						["updateActorComponents"] = false,
					})
					local ctC = actor:FindComponent("animation_driver")
					if ctC ~= nil then
						ctC:SetMemberValue(
							"drivenObject",
							udm.TYPE_STRING,
							ents.create_uri(prop.actorData.actor:GetUniqueId(), prop.controlData.path)
						)
						self:UpdateActorComponents(actor)

						local nameCountMap = {}
						local function get_var_name(baseName)
							if nameCountMap[baseName] == nil then
								nameCountMap[baseName] = 1
								return baseName
							end
							nameCountMap[baseName] = nameCountMap[baseName] + 1
							return baseName .. nameCountMap[baseName]
						end

						local ctrl, ctrlData, componentData, actorData = self:GetPropertyControl(
							actor:GetUniqueId(),
							"animation_driver",
							"ec/animation_driver/parameters"
						)
						local elUdm = ctrlData.getValue()
						local params = ctC:GetMemberValue("parameters")
						if util.is_valid(params) then
							local udmConstants = params:Add("constants")
							local udmReferences = params:Add("references")

							-- Add the selected properties, components and actors as input parameters for the expression
							local actors = {}
							for _, propParam in ipairs(props) do
								local uuid = propParam.actorData.actor:GetUniqueId()
								local uri = ents.create_uri(uuid, propParam.controlData.path)
								udmReferences:SetValue(
									get_var_name(util.Path.CreateFilePath(propParam.controlData.path):GetFileName()),
									udm.TYPE_STRING,
									uri
								)

								local componentName, memberName = ents.PanimaComponent.parse_component_channel_path(
									panima.Channel.Path(propParam.controlData.path)
								)
								actors[tostring(uuid)] = actors[tostring(uuid)] or {}
								actors[tostring(uuid)][componentName] = true
							end

							local pm = pfm.get_project_manager()
							local session = pm:GetSession()
							local schema = session:GetSchema()
							for uuid, components in pairs(actors) do
								local actor = udm.dereference(schema, uuid)
								if actor ~= nil then
									udmReferences:SetValue(
										get_var_name("e_" .. actor:GetName()),
										udm.TYPE_STRING,
										ents.create_entity_uri(util.Uuid(uuid))
									)

									for componentName, _ in pairs(components) do
										udmReferences:SetValue(
											get_var_name("c_" .. componentName),
											udm.TYPE_STRING,
											ents.create_component_uri(util.Uuid(uuid), componentName)
										)
									end
								end
							end

							if clickedPropData.controlData.set ~= nil then
								elUdm:Clear()
								elUdm:Merge(params, udm.MERGE_FLAG_BIT_DEEP_COPY)

								ctrlData.set(actorData.actor:FindComponent("animation_driver"), elUdm)
							end
						end
					end
				end)
				:SetName("driver")
		end
	end

	if #propDatas == 1 and clickedPropData.controlData.type == ents.MEMBER_TYPE_COMPONENT_PROPERTY then
		context
			:AddItem(gui.Loc("pfm_go_to_property"), function()
				local val = clickedPropData.controlData.getValue()
				if val == nil then
					return
				end
				local uuid = tostring(val:GetUuid())
				local componentName = val:GetComponentName()
				local propName = val:GetMemberName()
				if componentName == nil or propName == nil then
					return
				end
				local pm = pfm.get_project_manager()
				local session = pm:GetSession()
				local schema = session:GetSchema()
				local actor = udm.dereference(schema, uuid)
				if actor == nil then
					return
				end
				self:SelectActor(actor, true, "ec/" .. componentName .. "/" .. propName)
			end)
			:SetName("go_to_property")
	end
end
