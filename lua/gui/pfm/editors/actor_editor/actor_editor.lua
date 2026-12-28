-- SPDX-FileCopyrightText: (c) 2023 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/gui/pfm/controls/slider.lua")
include("/gui/pfm/containers/tree_view.lua")
include("/gui/pfm/controls/weight_slider.lua")
include("/gui/pfm/controls_menu/controls_menu.lua")
include("/gui/pfm/dialogs/entry_edit_window.lua")
include("/gui/model_dialog.lua")
include("/gui/containers/collapsible_group.lua")
include("/gui/overlay/optional.lua")
include("/pfm/scene/raycast.lua")
include("/pfm/core/component_manager.lua")
include("/pfm/core/component_actions.lua")
include("/pfm/util/util.lua")
include("/gui/pfm/util/util.lua")
include("/gui/pfm/controls_menu/property_controls.lua")

util.register_class("gui.PFMActorEditor", gui.Base)

include("actor.lua")
include("actor_presets.lua")
include("collections.lua")
include("selection.lua")
include("ui.lua")
include("util.lua")
include("animation.lua")
include("actor_components.lua")
include("draganddrop.lua")
include("constraints.lua")
include("bone_merge.lua")
include("camera_link.lua")
include("clipboard.lua")
include("actor_context_menu.lua")
include("property_controls.lua")
include("property_context_menu.lua")
include("property_icons.lua")

engine.load_library("pr_ik")

function gui.PFMActorEditor:OnInitialize()
	gui.Base.OnInitialize(self)

	self:ApplySize(64, 128)

	self.m_root = gui.create_vbox(self)
		:AddStyleClass("fill")

	self.m_navBar = gui.create_hbox(self.m_root)
		:AddStyleClass("editor__nav-bar")

	self.m_nav = gui.create_hbox(self.m_navBar)
		:AddStyleClass("editor__nav")
	self:InitializeNavigationBar()

	self.m_activeControls = {}

	self.m_btTools = gui.PFMButton.create(self.m_navBar, "gear-fill", function()
		print("TODO")
	end)
	self.m_btTools:SetName("new_actor_button")
	local function addPresetActorOption(id, subMenu, type, locId, callback)
		local subItem = subMenu:AddItem(gui.Loc(locId), function()
			local actor = self:CreatePresetActor(type)
			if callback ~= nil then
				callback()
			end

			pfm.undoredo.push("add_actor", pfm.create_command("add_actor", self:GetFilmClip(), { actor }))
		end)
		subItem:SetTooltip(gui.Loc(locId .. "_desc"))
		subItem:SetName(id)
	end
	local function addPresetModelActorOption(id, subMenu, type, locId)
		local subItem = subMenu:AddItem(gui.Loc(locId), function()
			gui.pfm.open_model_dialog(function(dialogResult, mdlName)
				if dialogResult ~= gui.DIALOG_RESULT_OK then
					return
				end
				if self:IsValid() == false then
					return
				end
				local actor = self:CreatePresetActor(type, { ["modelName"] = mdlName })
				pfm.undoredo.push("add_actor", pfm.create_command("add_actor", self:GetFilmClip(), { actor }))
			end)
		end)
		subItem:SetTooltip(gui.Loc(locId .. "_desc"))
		subItem:SetName(id)
	end
	self.m_btTools:SetupContextMenu(function(pContext)
		pfm.get_project_manager():CallCallbacks("PopulateActorCreationMenu", self, pContext)

		local filmClip = self:GetFilmClip()
		local hasSkyComponent = false
		local hasFogComponent = false
		local hasLightmapperComponent = false
		local hasVrManagerComponent = false
		if filmClip ~= nil then
			for _, actor in ipairs(filmClip:GetActorList()) do
				local c = actor:FindComponent("pfm_sky")
				if c ~= nil then
					hasSkyComponent = true
				end
				local c = actor:FindComponent("fog_controller")
				if c ~= nil then
					hasFogComponent = true
				end
				local c = actor:FindComponent("pfm_baked_lighting")
				if c ~= nil then
					hasLightmapperComponent = true
				end
				local c = actor:FindComponent("pfm_vr_manager")
				if c ~= nil then
					hasVrManagerComponent = true
				end
			end
		end

		-- Scene
		local sceneItem, sceneMenu = pContext:AddSubMenu(gui.Loc("pfm_scene"))
		sceneItem:SetName("scene")

		addPresetModelActorOption(
			"articulated_actor",
			sceneMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_ARTICULATED_ACTOR,
			"pfm_create_new_articulated_actor"
		)
		addPresetActorOption("camera", sceneMenu, gui.PFMActorEditor.ACTOR_PRESET_TYPE_CAMERA, "pfm_create_new_camera")
		if hasSkyComponent == false then
			addPresetActorOption("sky", sceneMenu, gui.PFMActorEditor.ACTOR_PRESET_TYPE_SKY, "pfm_add_sky")
		end

		local subItem = sceneMenu:AddItem(gui.Loc("pfm_create_new_scene"), function()
			local pFileDialog = pfm.create_file_open_dialog(function(el, fileName)
				if fileName == nil then
					return
				end
				if self:IsValid() == false then
					return
				end
				local actor = self:CreatePresetActor(gui.PFMActorEditor.ACTOR_PRESET_TYPE_SCENEBUILD, {
					["project"] = fileName,
				})
				pfm.undoredo.push("add_actor", pfm.create_command("add_actor", self:GetFilmClip(), { actor }))
			end)
			pFileDialog:SetRootPath("projects")
			pFileDialog:SetExtensions({
				pfm.Project.FORMAT_EXTENSION_BINARY,
				pfm.Project.FORMAT_EXTENSION_ASCII,
			})
			pFileDialog:Update()
		end)
		subItem:SetTooltip(gui.Loc("pfm_create_new_scene_desc"))
		subItem:SetName("scene")

		-- Props
		local propItem, propMenu = pContext:AddSubMenu(gui.Loc("pfm_props"))
		propItem:SetName("prop")

		addPresetModelActorOption(
			"static_prop",
			propMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_STATIC_PROP,
			"pfm_create_new_static_prop"
		)
		addPresetModelActorOption(
			"dynamic_prop",
			propMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_DYNAMIC_PROP,
			"pfm_create_new_dynamic_prop"
		)

		-- Effects
		local effectsItem, effectsMenu = pContext:AddSubMenu(gui.Loc("pfm_effects"))
		effectsItem:SetName("effects")

		addPresetActorOption(
			"particle_system",
			effectsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_PARTICLE_SYSTEM,
			"pfm_create_new_particle_system"
		)
		addPresetActorOption("decal", effectsMenu, gui.PFMActorEditor.ACTOR_PRESET_TYPE_DECAL, "pfm_create_new_decal")
		if hasFogComponent == false then
			addPresetActorOption(
				"fog_controller",
				effectsMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_FOG,
				"pfm_create_new_fog_controller"
			)
		end
		addPresetActorOption(
			"shader_override",
			effectsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_SHADER_OVERRIDE,
			"pfm_create_new_shader_override"
		)
		addPresetActorOption(
			"shader_input",
			effectsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_SHADER_INPUT,
			"pfm_create_new_shader_input"
		)

		--[[pContext:AddItem(gui.Loc("pfm_create_new_volume_simple"),function()
			local actor = self:CreateNewActor()
			if(actor == nil) then return end
			local mdlC = self:CreateNewActorComponent(actor,"pfm_model",false,function(mdlC) actor:ChangeModel("cube_volumetric") end)
			self:CreateNewActorComponent(actor,"pfm_volumetric",false)

			local transform = actor:GetTransform()
			transform:SetScale(Vector(10,10,10))
			actor:SetTransform(transform)
			self:UpdateActorComponents(actor)
		end)]]
		addPresetActorOption(
			"volume",
			effectsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_VOLUME,
			"pfm_create_new_volume"
		)

		-- Lights
		local lightsItem, lightsMenu = pContext:AddSubMenu(gui.Loc("pfm_lights"))
		lightsItem:SetName("lights")

		addPresetActorOption(
			"spot_light",
			lightsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_SPOT_LIGHT,
			"pfm_create_new_spot_light"
		)
		addPresetActorOption(
			"point_light",
			lightsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_POINT_LIGHT,
			"pfm_create_new_point_light"
		)
		addPresetActorOption(
			"directional_light",
			lightsMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_DIRECTIONAL_LIGHT,
			"pfm_create_new_directional_light"
		)

		local pBakingItem, pBakingMenu = pContext:AddSubMenu(gui.Loc("pfm_baking"))
		pBakingItem:SetName("baking")
		if hasLightmapperComponent == false then
			addPresetActorOption(
				"lightmapper",
				pBakingMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_LIGHTMAPPER,
				"pfm_create_lightmapper"
			)
		end
		addPresetActorOption(
			"reflection_probe",
			pBakingMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_REFLECTION_PROBE,
			"pfm_create_reflection_probe"
		)

		if hasVrManagerComponent == false then
			local pVrItem, pVrMenu = pContext:AddSubMenu(gui.Loc("virtual_reality"))
			pVrItem:SetName("virtual_reality")
			addPresetActorOption(
				"vr_manager",
				pVrMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_VR_MANAGER,
				"pfm_create_vr_manager",
				function()
					local actor = self:CreatePresetActor(gui.PFMActorEditor.ACTOR_PRESET_TYPE_CAMERA, {
						name = "vr_camera",
						collection = gui.PFMActorEditor.COLLECTION_VR,
						updateActorComponents = false,
					})
					self:CreateNewActorComponent(actor, "pfm_vr_camera", false)
					self:UpdateActorComponents(actor)
				end
			)
			pVrMenu:Update()
		end

		-- Misc
		local miscItem, miscMenu = pContext:AddSubMenu(gui.Loc("pfm_misc"))
		miscItem:SetName("misc")

		addPresetActorOption("actor", miscMenu, gui.PFMActorEditor.ACTOR_PRESET_TYPE_ACTOR, "pfm_create_new_actor")

		addPresetActorOption(
			"greenscreen",
			miscMenu,
			gui.PFMActorEditor.ACTOR_PRESET_TYPE_GREENSCREEN,
			"pfm_create_greenscreen"
		)

		if tool.get_filmmaker():IsDeveloperModeEnabled() then
			local pConstraintItem, pConstraintMenu = pContext:AddSubMenu(gui.Loc("pfm_constraints"))
			pConstraintItem:SetName("constraints")
			addPresetActorOption(
				"copy_location_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_COPY_LOCATION,
				"pfm_create_copy_location_constraint"
			)
			addPresetActorOption(
				"copy_rotation_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_COPY_ROTATION,
				"pfm_create_copy_rotation_constraint"
			)
			addPresetActorOption(
				"copy_scale_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_COPY_SCALE,
				"pfm_create_copy_scale_constraint"
			)
			addPresetActorOption(
				"limit_distance_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_LIMIT_DISTANCE,
				"pfm_create_limit_distance_constraint"
			)
			addPresetActorOption(
				"limit_location_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_LIMIT_LOCATION,
				"pfm_create_limit_location_constraint"
			)
			addPresetActorOption(
				"limit_rotation_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_LIMIT_ROTATION,
				"pfm_create_limit_rotation_constraint"
			)
			addPresetActorOption(
				"limit_scale_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_LIMIT_SCALE,
				"pfm_create_limit_scale_constraint"
			)
			addPresetActorOption(
				"look_at_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_LOOK_AT,
				"pfm_create_look_at_constraint"
			)
			addPresetActorOption(
				"child_of_constraint",
				pConstraintMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_CONSTRAINT_CHILD_OF,
				"pfm_create_child_of_constraint"
			)
			pConstraintMenu:Update()

			addPresetActorOption(
				"animation_driver",
				miscMenu,
				gui.PFMActorEditor.ACTOR_PRESET_TYPE_ANIMATION_DRIVER,
				"pfm_create_animation_driver"
			)
		end
		sceneMenu:Update()
		propMenu:Update()
		effectsMenu:Update()
		lightsMenu:Update()
		pBakingMenu:Update()
		miscMenu:Update()

		--[[local pEntsItem,pEntsMenu = pContext:AddSubMenu(gui.Loc("pfm_add_preset"))
		local types = ents.get_registered_entity_types()
		table.sort(types)
		for _,typeName in ipairs(types) do
			pEntsMenu:AddItem(typeName,function()
				local actor = self:CreateNewActor()
				if(actor == nil) then return end
				-- TODO: Add entity core components

				self:AddActorToScene(actor)
			end)
		end
		pEntsMenu:Update()]]

		--[[local history = self:GetHistory()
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
		pContext:AddItem(gui.Loc("pfm_reset_history"),function()
			history:Clear()
		end)]]
	end, true)

	self.m_contents = gui.create_hbox(self.m_root)
		:AddStyleClass("editor__tree")

	local treeScrollContainer = gui.create("WIScrollContainer", self.m_contents)
		:AddStyleClass("editor__scene-graph")
	self.m_treeScrollContainer = treeScrollContainer

	local resizer = gui.create("resizer", self.m_contents)
	self.m_centralDivider = resizer

	local dataVBox
	local scrollContainer =
		gui.create("WIScrollContainer", self.m_contents)
		:AddStyleClass("editor__properties")
	-- TODO: Use style?
	scrollContainer:AddCallback("OnSizeChanged", function(el)
		if self:IsValid() and util.is_valid(dataVBox) then
			dataVBox:SetWidth(el:GetWidth())
		end
	end)

	dataVBox = gui.create_vbox(scrollContainer)
		:SetFixedWidth(true)

	self.m_propertyContainer = dataVBox
	self.m_componentPropertyGroups = {}
	self.m_sliderControls = {}

	self.m_tree = gui.create("pfm_tree_view",treeScrollContainer)
	self.m_tree:SetSelectable(gui.Table.SELECTABLE_MODE_MULTI)
	self.m_tree:SetName("actor_tree")
	self.m_tree:SetAutoSizeToContents(true)
	self.m_treeElementToActorData = {}
	self.m_collectionItems = {}
	self.m_actorUniqueIdToTreeElement = {}
	self.m_tree:AddCallback("OnItemSelectChanged", function(tree, el, selected)
		local queue = {}
		if self.m_dirtyActorEntries ~= nil then
			for uniqueId, _ in pairs(self.m_dirtyActorEntries) do
				table.insert(queue, uniqueId)
			end
		end
		for _, uniqueId in ipairs(queue) do
			self:InitializeDirtyActorComponents(uniqueId)
		end
		self:ScheduleUpdateSelectedEntities()
	end)
	--[[self.m_data = gui.create("WITable",dataVBox,0,0,dataVBox:GetWidth(),dataVBox:GetHeight(),0,0,1,1)

	self.m_data:SetRowHeight(self.m_tree:GetRowHeight())
	self.m_data:SetSelectableMode(gui.Table.SELECTABLE_MODE_SINGLE)]]

	self.m_componentManager = pfm.ComponentManager()

	-- self.m_leftRightWeightSlider = gui.create("pfm_weight_slider", self.m_animSetControls)
	self.m_specialPropertyIcons = {}

	local pm = tool.get_filmmaker()
	pm:AddCallback("OnGameViewReloaded", function()
		self:InitAnimManagerListeners()
	end)
	self:InitAnimManagerListeners()

	self:SetMouseInputEnabled(true)
end
function gui.PFMActorEditor:ClearAnimManagerListeners()
	if self.m_animManagerListeners == nil then
		return
	end
	util.remove(self.m_animManagerListeners)
	self.m_animManagerListeners = nil
end
function gui.PFMActorEditor:InitAnimManagerListeners()
	self:ClearAnimManagerListeners()

	self.m_animManagerListeners = {}
	local pm = pfm.get_project_manager()
	local animManager = pm:GetAnimationManager()
	if animManager == nil then
		return
	end
	table.insert(
		self.m_animManagerListeners,
		animManager:AddEventListener(ents.PFMAnimationManager.EVENT_ON_CHANNEL_ADDED, function(actor, path)
			local componentName, pathName = ents.PanimaComponent.parse_component_channel_path(panima.Channel.Path(path))
			local componentId = (componentName ~= nil) and ents.get_component_id(componentName) or nil
			if componentId == nil then
				return
			end
			self:UpdatePropertyIcons(
				actor:GetUniqueId(),
				componentId,
				"ec/" .. componentName .. "/" .. pathName:GetString()
			)
		end)
	)
	table.insert(
		self.m_animManagerListeners,
		animManager:AddEventListener(ents.PFMAnimationManager.EVENT_ON_CHANNEL_REMOVED, function(actor, path)
			local componentName, pathName = ents.PanimaComponent.parse_component_channel_path(panima.Channel.Path(path))
			local componentId = (componentName ~= nil) and ents.get_component_id(componentName) or nil
			if componentId == nil then
				return
			end
			self:UpdatePropertyIcons(
				actor:GetUniqueId(),
				componentId,
				"ec/" .. componentName .. "/" .. pathName:GetString()
			)
		end)
	)
end
function gui.PFMActorEditor:GetToolIconElement()
	return self.m_btTools
end
function gui.PFMActorEditor:GetCentralDivider()
	return self.m_centralDivider
end
function gui.PFMActorEditor:GetTree()
	return self.m_tree
end
function gui.PFMActorEditor:GetActorItem(actor)
	return self.m_actorUniqueIdToTreeElement[tostring(actor:GetUniqueId())]
end
function gui.PFMActorEditor:GetActorItems()
	local t = {}
	for item, actorData in pairs(self.m_treeElementToActorData) do
		if item:IsValid() then
			table.insert(t, item)
		end
	end
	return t
end
function gui.PFMActorEditor:TagRenderSceneAsDirty(dirty)
	tool.get_filmmaker():TagRenderSceneAsDirty(dirty)
end
function gui.PFMActorEditor:GetTimelineMode()
	return tool.get_filmmaker():GetTimelineMode()
end
function gui.PFMActorEditor:GetMemberInfo(actor, path)
	return pfm.get_member_info(path, actor:FindEntity())
end
function gui.PFMActorEditor:ScheduleUpdateSelectedEntities()
	if self.m_updateSelectedEntities then
		return
	end
	self:EnableThinking()
	self.m_updateSelectedEntities = true
end
function gui.PFMActorEditor:OnThink()
	if self.m_updateSelectedEntities then
		self:UpdateSelectedEntities()
	end
	if self.m_clearEmptyComponentPropertyGroups then
		self.m_clearEmptyComponentPropertyGroups = nil
		self:ClearEmptyComponentPropertyGroups()
	end
	if self.m_dirtyActorComponents ~= nil then
		for uniqueId, components in pairs(self.m_dirtyActorComponents) do
			for componentId, _ in pairs(components) do
				self:RemoveActorComponentEntry(uniqueId, componentId)
			end
			self:SetActorDirty(uniqueId)
			self:InitializeDirtyActorComponents(uniqueId)
		end
		self.m_dirtyActorComponents = nil
		self:ResolveConstraintItems()
	end
	if self.m_constraintItemsDirty ~= nil then
		self.m_constraintItemsDirty = nil
		self:ResolveConstraintItems()
	end
	if self.m_updatePropertyIcons then
		self.m_updatePropertyIcons = nil
		self:UpdateConstraintPropertyIcons()
	end
	self:DisableThinking()
end
function gui.PFMActorEditor:SetConstraintPropertyIconsDirty()
	self.m_updatePropertyIcons = true
	self:EnableThinking()
end
function gui.PFMActorEditor:GetFilmClip()
	return self.m_filmClip
end
function gui.PFMActorEditor:SetActorDirty(uniqueId)
	if type(uniqueId) ~= "string" then
		uniqueId = tostring(uniqueId)
	end
	self.m_dirtyActorEntries = self.m_dirtyActorEntries or {}
	self.m_dirtyActorEntries[uniqueId] = true
end
function gui.PFMActorEditor:SetActorComponentDirty(uniqueId, componentId)
	if type(uniqueId) ~= "string" then
		uniqueId = tostring(uniqueId)
	end
	self.m_dirtyActorComponents = self.m_dirtyActorComponents or {}
	self.m_dirtyActorComponents[uniqueId] = self.m_dirtyActorComponents[uniqueId] or {}
	self.m_dirtyActorComponents[uniqueId][componentId] = true
	self:EnableThinking()
end
function gui.PFMActorEditor:OnActorPropertyChanged(entActor)
	local pm = pfm.get_project_manager()
	local vp = util.is_valid(pm) and pm:GetViewport() or nil
	local rt = util.is_valid(vp) and vp:GetRealtimeRaytracedViewport() or nil
	if rt == nil then
		return
	end
	rt:MarkActorAsDirty(entActor)
end
function gui.PFMActorEditor:DeleteSelectedActors()
	local ids = {}
	for _, actor in ipairs(self:GetSelectedActors()) do
		if actor:IsValid() then
			table.insert(ids, tostring(actor:GetUniqueId()))
		end
	end

	self:RemoveActors(ids)
end
function gui.PFMActorEditor:WriteActorsToUdmElement(...)
	return pfm.get_project_manager():WriteActorsToUdmElement(...)
end
function gui.PFMActorEditor:RestoreActorsFromUdmElement(...)
	return pfm.get_project_manager():RestoreActorsFromUdmElement(...)
end
function gui.PFMActorEditor:MouseCallback(button, state, mods)
	if button == input.MOUSE_BUTTON_RIGHT and state == input.STATE_PRESS then
		local pContext = gui.open_context_menu(self)
		if util.is_valid(pContext) == false then
			return
		end

		pContext
			:AddItem(gui.Loc("pfm_copy_actors"), function()
				self:CopyToClipboard()
			end)
			:SetName("copy_actors")
		pContext
			:AddItem(gui.Loc("pfm_paste_actors"), function()
				self:PasteFromClipboard()
			end)
			:SetName("paste_actors")
		pContext:Update()
		return util.EVENT_REPLY_HANDLED
	end
end
function gui.PFMActorEditor:Reload()
	if self.m_filmClip == nil then
		return
	end
	self:Setup(self.m_filmClip)
end
function gui.PFMActorEditor:Clear()
	-- if(util.is_same_object(filmClip,self.m_filmClip)) then return end
	util.remove(self.m_filmClipCallbacks)

	debug.start_profiling_task("pfm_populate_actor_editor")
	asset.clear_unused()
	self.m_tree:Clear()
	self.m_treeElementToActorData = {}
	self.m_collectionItems = {}
	self.m_actorUniqueIdToTreeElement = {}
	self.m_filmClipCallbacks = {}
end
function gui.PFMActorEditor:OnEditorChannelKeyframeAdded(actor, targetPath, valueBaseIndex)
	local pm = pfm.get_project_manager()
	local animManager = pm:GetAnimationManager()

	animManager:SetAnimationDirty(actor) -- TODO: Move this to core filmmaker
	pfm.tag_render_scene_as_dirty()

	self:UpdateActorProperty(actor, targetPath)
end
function gui.PFMActorEditor:OnAnimationChannelMathExpressionChanged(channel, track, animationClip, oldExpr, expr)
	local actor = animationClip:GetActor()
	local targetPath = channel:GetTargetPath()
	local componentName, pathName = ents.PanimaComponent.parse_component_channel_path(panima.Channel.Path(targetPath))
	local componentId = (componentName ~= nil) and ents.get_component_id(componentName) or nil
	if componentId == nil then
		return
	end
	self:UpdatePropertyIcons(tostring(actor:GetUniqueId()), componentId, targetPath)
end
function gui.PFMActorEditor:OnGraphCurveAnimationDataChanged(filmClip, graphCurve, animClip, channel, valueBaseIndex)
	local pm = pfm.get_project_manager()
	local animManager = pm:GetAnimationManager()

	local actor = animClip:GetActor()
	local targetPath = channel:GetTargetPath()
	animManager:SetAnimationDirty(actor) -- TODO: Move this to core filmmaker
	pfm.tag_render_scene_as_dirty()

	self:UpdateActorProperty(actor, targetPath)
end
function gui.PFMActorEditor:Setup(filmClip)
	self:Clear()
	self.m_filmClip = filmClip

	local function add_change_listener(identifier, fc)
		table.insert(self.m_filmClipCallbacks, filmClip:AddChangeListener(identifier, fc))
	end
	add_change_listener("OnActorRemoved", function(filmClip, uuid, partOfBatch)
		if partOfBatch then
			return
		end
		self:OnActorsRemoved(filmClip, { uuid })
	end)
	add_change_listener("OnActorsRemoved", function(filmClip, uuids)
		self:OnActorsRemoved(filmClip, uuids)
	end)
	add_change_listener("OnGroupAdded", function(filmClip, group)
		self:OnCollectionAdded(group)
	end)
	add_change_listener("OnGroupRemoved", function(filmClip, groupUuid)
		self:OnCollectionRemoved(groupUuid)
	end)
	add_change_listener("OnActorComponentAdded", function(filmClip, actor, componentType)
		if self.m_skipComponentCallbacks then
			return
		end
		self:OnActorComponentAdded(filmClip, actor, componentType)
	end)
	add_change_listener("OnActorComponentRemoved", function(filmClip, actor, componentType)
		if self.m_skipComponentCallbacks then
			return
		end
		self:OnActorComponentRemoved(filmClip, actor, componentType)
	end)
	add_change_listener(
		"OnEditorChannelKeyframeAdded",
		function(filmClip, track, animationClip, editorChannel, keyData, keyframeIndex, valueBaseIndex)
			self:OnEditorChannelKeyframeAdded(animationClip:GetActor(), editorChannel:GetTargetPath(), valueBaseIndex)
		end
	)
	add_change_listener(
		"OnAnimationChannelMathExpressionChanged",
		function(filmClip, track, animationClip, channel, oldExpr, expr)
			self:OnAnimationChannelMathExpressionChanged(channel, track, animationClip, oldExpr, expr)
		end
	)
	add_change_listener(
		"OnGraphCurveAnimationDataChanged",
		function(filmClip, graphCurve, animClip, channel, valueBaseIndex)
			self:OnGraphCurveAnimationDataChanged(filmClip, graphCurve, animClip, channel, valueBaseIndex)
		end
	)

	local function add_actors(parent, parentItem, root)
		local itemGroup = self:AddCollectionItem(parentItem or self.m_tree, parent, root)
		if root then
			itemGroup:SetText("Scene")
		end
		for _, group in ipairs(parent:GetGroups()) do
			add_actors(group, itemGroup)
		end
		for _, actor in ipairs(parent:GetActors()) do
			local itemActor = self:AddActor(actor, itemGroup)
			local itemParent = util.is_valid(itemActor) and itemActor:GetParentItem() or nil
			if util.is_valid(itemParent) then
				itemParent:Collapse()
			end
		end
	end

	local function add_film_clip(filmClip, root)
		add_actors(filmClip:GetScene(), nil, root)
		for _, trackGroup in ipairs(filmClip:GetTrackGroups()) do
			for _, track in ipairs(trackGroup:GetTracks()) do
				for _, filmClip in ipairs(track:GetFilmClips()) do
					add_film_clip(filmClip)
				end
			end
		end
	end
	add_film_clip(filmClip, true)

	-- TODO: Get rid of this timer
	time.create_simple_timer(0.1, function()
		if self:IsValid() then
			local elRoot = self.m_tree:GetRoot()
			local el = elRoot:GetItems()[1]
			elRoot:Update()
			if util.is_valid(el) then
				-- Expand top-most item
				el:Expand()
			end
			self:ResolveConstraintItems()
		end
	end)

	--[[for _,actor in ipairs(filmClip:GetActorList()) do
		self:AddActor(actor)
	end]]
	asset.clear_unused()
	debug.stop_profiling_task()
end
function gui.PFMActorEditor:GetActiveControls()
	return self.m_activeControls
end
function gui.PFMActorEditor:UpdateActorProperty(actor, path)
	local uid = tostring(actor:GetUniqueId())
	if self.m_activeControls[uid] == nil then
		return
	end
	local t = self.m_activeControls[uid]
	if t[path] == nil then
		return
	end
	local ac = t[path]
	self:UpdateControlValue(ac.controlData)
end
function gui.PFMActorEditor:UpdateControlValue(controlData)
	if controlData.updateControlValue == nil then
		return
	end
	self.m_skipUpdateCallback = true
	controlData.updateControlValue()
	self.m_skipUpdateCallback = nil
end
function gui.PFMActorEditor:UpdateControlValues()
	for uid, t in pairs(self.m_activeControls) do
		for path, ac in pairs(t) do
			self:UpdateControlValue(ac.controlData)
		end
	end
end
function gui.PFMActorEditor:ApplyComponentChannelValue(
	actorEditor,
	component,
	controlData,
	udmType,
	oldValue,
	value,
	final
)
	local actor = component:GetActor()
	if actor ~= nil and controlData.path ~= nil then
		actorEditor:UpdateAnimationChannelValue(actor, controlData.path, udmType, oldValue, value, nil, final)
	end
end
function gui.PFMActorEditor:SetComponentPropertyGroupsDirty()
	self.m_clearEmptyComponentPropertyGroups = true
	self:EnableThinking()
end
function gui.PFMActorEditor:AddIkController(actor, boneName, chainLength)
	self:LogDebug(
		"Adding ik controller for bone '"
			.. boneName
			.. "' of actor '"
			.. tostring(actor)
			.. "' with chain length "
			.. chainLength
			.. "..."
	)
	if chainLength <= 1 then
		self:LogDebug("Chain length of " .. chainLength .. " is not long enough! Ik Controller will not be created.")
		return false
	end

	local solverC = self:CreateNewActorComponent(actor, "ik_solver", false)
	self:CreateNewActorComponent(actor, "pfm_fbik", false)
	if solverC == nil then
		self:LogDebug("Failed to add ik_solver component! Ik Controller will not be created.")
		return false
	end

	local ent = actor:FindEntity()
	if util.is_valid(ent) == false then
		self:LogDebug("Actor entity is not valid! Ik Controller will not be created.")
		return false
	end
	local mdl = ent:GetModel()
	local skeleton = mdl:GetSkeleton()
	local boneId = mdl:LookupBone(boneName)
	if boneId == -1 then
		self:LogDebug(
			"Bone '"
				.. boneName
				.. "' could not be found in model '"
				.. mdl:GetName()
				.. "'! Ik Controller will not be created."
		)
		return false
	end

	ent:AddComponent("ik_solver")
	self:UpdateActorComponents(actor)

	ent = actor:FindEntity()
	local ikSolverC = util.is_valid(ent) and ent:AddComponent("ik_solver") or nil
	if ikSolverC == nil then
		self:LogDebug("Actor entity does not have ik_solver component! Ik Controller will not be created.")
		return false
	end
	local bone = skeleton:GetBone(boneId)

	ikSolverC:AddIkSolverByChain(boneName, chainLength)
	solverC:SyncUdmPropertyFromEntity("rigConfig", false)

	local memberId = ikSolverC:GetMemberIndex("IkRig")
	if memberId ~= nil then
		ikSolverC:OnMemberValueChanged(memberId)
	end

	local componentId = ents.find_component_id("ik_solver")
	if componentId ~= nil then
		self:ReloadActorComponentEntries(actor, componentId)
	end

	return true
end
function gui.PFMActorEditor:ReloadActorComponentEntries(actor, componentId)
	self:RemoveActorComponentEntry(tostring(actor:GetUniqueId()), componentId)
	self:SetActorDirty(tostring(actor:GetUniqueId()))
	self:InitializeDirtyActorComponents(tostring(actor:GetUniqueId()))
end
function gui.PFMActorEditor:RemoveActorPropertyGroups(uuid)
	uuid = tostring(uuid)
	local data = self.m_componentPropertyGroups[uuid]
	if data ~= nil then
		util.remove(data.collapsibleGroup)
		self.m_componentPropertyGroups[uuid] = nil
	end
	self.m_activeControls[uuid] = nil
end
function gui.PFMActorEditor:GetActorEntry(uuid)
	return self.m_actorUniqueIdToTreeElement[tostring(uuid)]
end
function gui.PFMActorEditor:GetActorData(uuid)
	local el = self:GetActorEntry(uuid)
	if util.is_valid(el) == false then
		return
	end
	return self.m_treeElementToActorData[el]
end
function gui.PFMActorEditor:GetPropertyEntries(uuid, componentType)
	local elComponent, componentData, actorData = self:GetComponentEntry(uuid, componentType)
	if elComponent == nil then
		return {}
	end
	local t = {}
	for _, itemData in pairs(componentData.items) do
		table.insert(t, itemData.treeElement)
	end
	return t
end
function gui.PFMActorEditor:GetPropertyEntry(uuid, componentType, propertyName)
	local elComponent, componentData, actorData = self:GetComponentEntry(uuid, componentType)
	if elComponent == nil then
		return
	end
	if componentData.items[propertyName] == nil then
		return
	end
	return componentData.items[propertyName].treeElement,
		componentData.items[propertyName].controlData,
		componentData,
		actorData
end
function gui.PFMActorEditor:GetPropertyControl(uuid, componentType, propertyName)
	local elComponent, componentData, actorData = self:GetComponentEntry(uuid, componentType)
	if elComponent == nil then
		return
	end
	if componentData.items[propertyName] == nil then
		return
	end
	return componentData.items[propertyName].control,
		componentData.items[propertyName].controlData,
		componentData,
		actorData
end
function gui.PFMActorEditor:OnRemove()
	util.remove(self.m_cbCamLinkGameplayCb)
	util.remove(self.m_cameraLinkOutlineElement)
	util.remove(self.m_filmClipCallbacks)
	self:ClearAnimManagerListeners()
end
gui.register("pfm_actor_editor", gui.PFMActorEditor)
