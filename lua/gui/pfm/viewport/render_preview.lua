-- SPDX-FileCopyrightText: (c) 2019 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

include("/gui/layout/aspect_ratio.lua")
include("/gui/resizer.lua")
include("/gui/pfm/controls/slider.lua")
include("/gui/pfm/controls/button.lua")
include("/gui/pfm/controls_menu/controls_menu.lua")
include("/gui/pfm/viewport/base_viewport.lua")
include("/gui/controls/editable_entry.lua")
include("/gui/wifiledialog.lua")
include("/gui/controls/toggle_option.lua")
include("/gui/pfm/viewport/raytraced_animation_viewport.lua")
include("/pfm/rendering/renderers.lua")

util.register_class("gui.PFMRenderPreview", gui.PFMBaseViewport)

gui.PFMRenderPreview.IMAGE_TYPE_FLAT = 0
gui.PFMRenderPreview.IMAGE_TYPE_MONO = 1
gui.PFMRenderPreview.IMAGE_TYPE_STEREO = 2

gui.PFMRenderPreview.VIEWPORT_MODE_FLAT = 0
gui.PFMRenderPreview.VIEWPORT_MODE_360_LEFT_EYE = 1
gui.PFMRenderPreview.VIEWPORT_MODE_360_RIGHT_EYE = 2

gui.PFMRenderPreview.PREVIEW_QUALITY_LOW = 0
gui.PFMRenderPreview.PREVIEW_QUALITY_MEDIUM = 1
gui.PFMRenderPreview.PREVIEW_QUALITY_HIGH = 2

function gui.PFMRenderPreview:__init()
	gui.PFMBaseViewport.__init(self)
end
function gui.PFMRenderPreview:OnInitialize()
	gui.PFMBaseViewport.OnInitialize(self)

	self.m_cbOnTimeOffsetChanged = tool.get_filmmaker():AddCallback("OnTimeOffsetChanged", function(fm, offset)
		if self:IsRendering() == false then
			self:LoadPreviewImage()
		end
		--self:UpdateDepthOfField()
		-- self.m_test = true
		self:EnableThinking()
	end)
	self.m_settingsBox:ResetControls()

	self:LoadPreviewImage()
end
function gui.PFMRenderPreview:LoadPreviewImage()
	local imgFilePath = self:GetFrameRenderOutputPath()
	if imgFilePath == nil then
		self.m_rt:ClearTexture()
		return
	end
	self.m_rt:SetPreviewImage(imgFilePath)
end
function gui.PFMRenderPreview:InitializeViewport(parent)
	gui.PFMBaseViewport.InitializeViewport(self, parent)
	self.m_rt = gui.create("pfm_raytraced_animation_viewport", parent)
	self.m_rt:SetProjectManager(tool.get_filmmaker())
	self.m_rt:SetName("render_viewport")
	self.m_rt:GetToneMappedImageElement():SetVRCamera(game.get_primary_camera())
	self.m_rt:AddCallback("OnFrameStart", function()
		local pm = tool.get_filmmaker()
		if util.is_valid(pm) then
			util.remove(self.m_renderProgressBar)
			self.m_renderProgressBar = pm:AddProgressStatusBar("render", locale.get_text("render"), locale.get_text("pfm_notify_render_complete"))
		end
	end)
	self.m_rt:AddCallback("OnProgressChanged", function(rt, progress)
		self:CallCallbacks("OnProgressChanged", progress)
		if util.is_valid(self.m_renderProgressBar) then
			self.m_renderProgressBar:SetProgress(progress)
		end
	end)
	self.m_rt:AddCallback("OnFrameComplete", function(rt, state, job)
		local rtJob = self.m_rt:GetRTJob()
		local tRender = rtJob:GetRenderTime()
		print("Frame complete! Rendering took " .. tRender .. " seconds!")

		-- Save the image if it's not a preview render
		local renderSettings = self.m_rt:GetRenderSettings()
		if renderSettings:IsRenderPreview() == false and renderSettings:IsPreStageOnly() == false then
			local outputPath = self:GetRTOutputPath()
			if outputPath == nil then
				return
			end
			local path = file.get_file_path(outputPath)
			if file.exists(path) == false then
				file.create_path(path)
			end
			print("Saving image as " .. outputPath .. "...")
			self.m_rt:ClearCachedPreview()
			local res, fileName =
				self.m_rt:SaveImage(outputPath, self.m_rt:GetImageSaveFormat(), renderSettings:GetHDROutput())

			if fileName ~= nil then
				pfm.util.delete_thumbnail_image(fileName)
			end
		end

		util.remove(self.m_renderProgressBar)
	end)
	self.m_rt:AddCallback("OnSceneComplete", function(rt, scene)
		local outputPath = self:GetRTOutputPath()
		if outputPath == nil then
			return
		end
		local path = file.get_file_path(outputPath)
		if file.exists(path) == false then
			file.create_path(path)
		end
		outputPath = util.Path.CreateFilePath(outputPath)

		local udmData, err = udm.create(unirender.PRT_IDENTIFIER, unirender.PRT_VERSION)
		local serializationData = unirender.Scene.SerializationData()
		serializationData.outputFileName = outputPath:GetString()
		scene:Save(udmData:GetAssetData(), outputPath:GetPath(), serializationData)
		local res, err = udmData:Save(outputPath:GetString() .. "." .. unirender.PRT_EXTENSION_BINARY)
		if(res == false) then return end

		self.m_sceneFiles = self.m_sceneFiles or {}
		table.insert(self.m_sceneFiles, outputPath:GetString() .. "." .. unirender.PRT_EXTENSION_BINARY)
	end)
	self.m_rt:AddCallback("OnComplete", function(rt, state)
		local renderSettings = self.m_rt:GetRenderSettings()
		if
			renderSettings:IsRenderPreview() == false
			and renderSettings:IsPreStageOnly()
			and self.m_sceneFiles ~= nil
		then
			local outputPath = self:GetRTOutputPath()
			if outputPath ~= nil then
				outputPath = util.Path(outputPath)
				pfm.RaytracingRenderJob.generate_job_batch_script(self.m_sceneFiles)
			end
		end
		self.m_sceneFiles = nil

		self.m_renderBtContainer:SetVisible(true)
		self.m_btCancel:SetVisible(false)
		self.m_btStop:SetVisible(false)
		console.run("cl_max_fps", tostring(console.get_convar_int("pfm_max_fps"))) -- Unclamp FPS

		self.m_rt
			:GetToneMappedImageElement()
			:SetStereo(self.m_renderedImageType == gui.PFMRenderPreview.IMAGE_TYPE_STEREO)

		self:CallCallbacks("OnRenderComplete", rt, state)
	end)
end
function gui.PFMRenderPreview:InitializeToneMapControls(p, settings)
	local pTm = p:AddCollapsibleSubMenu(gui.Loc("tone_mapping"), "tm")
	local toneMapping, wrapper, container = pTm:AddDropDownMenu("tonemapping", "tonemapping", {
		-- {"-1",toneMapping:AddOption(gui.Loc("pfm_cycles_tone_mapping_none_hdr")},
		{ tostring(shader.TONE_MAPPING_NONE), gui.Loc("none") },
		{ tostring(shader.TONE_MAPPING_GAMMA_CORRECTION), gui.Loc("gamma_correction") },
		{ tostring(shader.TONE_MAPPING_REINHARD), "Reinhard" },
		{ tostring(shader.TONE_MAPPING_HEJIL_RICHARD), "Hejil-Richard" },
		{ tostring(shader.TONE_MAPPING_UNCHARTED), "Uncharted" },
		{ tostring(shader.TONE_MAPPING_ACES), "Aces" },
		{ tostring(shader.TONE_MAPPING_GRAN_TURISMO), "Gran Turismo" },

		{ tostring(shader.PFMTonemapping.TONE_MAPPING_WARD), "Ward" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_FERWERDA), "Ferwerda" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_SCHLICK), "Schlick" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_TUMBLIN_RUSHMEIER), "Tumblin-Rushmeier" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_DRAGO), "Drago" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_REINHARD_DEVLIN), "Reinhard-Devlin" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_FILMLIC1), "Filmic 1" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_FILMLIC2), "Filmic 2" },
		{ tostring(shader.PFMTonemapping.TONE_MAPPING_INSOMNIAC), "Insomniac" },
	}, 0)
	container:SetVisible(false)
	wrapper:SetTooltip(gui.Loc("pfm_cycles_tone_mapping_desc"))
	toneMapping:AddCallback("OnOptionSelected", function(el, option)
		pTm:SetControlVisible("exposure", false)
		pTm:SetControlVisible("tm_ldmax", false)
		pTm:SetControlVisible("tm_cmax", false)
		pTm:SetControlVisible("tm_curve_param", false)
		pTm:SetControlVisible("tm_gamma_slope", false)
		pTm:SetControlVisible("tm_gamma_start", false)
		pTm:SetControlVisible("tm_bias", false)
		pTm:SetControlVisible("tm_compression_curve_adjustment_param", false)
		pTm:SetControlVisible("tm_intensity_adjustment_param_desc", false)
		pTm:SetControlVisible("tm_chromatic_adaptation", false)
		pTm:SetControlVisible("tm_light_adaptation", false)
		pTm:SetControlVisible("tm_cutoff", false)
		pTm:SetControlVisible("tm_white_point", false)
		pTm:SetControlVisible("tm_black_point", false)
		pTm:SetControlVisible("tm_toe_strength", false)
		pTm:SetControlVisible("tm_shoulder_strength", false)
		pTm:SetControlVisible("tm_cross_over_point", false)

		option = tonumber(toneMapping:GetOptionValue(option))
		self:ApplyToneMappingSettings(option)
		-- self.m_rt:SetToneMapping(option)
		if option == -1 then
			return
		end

		pTm:SetControlVisible("exposure", true)
		if option == shader.PFMTonemapping.TONE_MAPPING_WARD then
			pTm:SetControlVisible("tm_ldmax", true)

			self.m_ctrlLdMax:SetRange(0, 200)
			self.m_ctrlLdMax:SetDefault(100)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_FERWERDA then
			pTm:SetControlVisible("tm_ldmax", true)

			self.m_ctrlLdMax:SetRange(0, 160)
			self.m_ctrlLdMax:SetDefault(80)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_SCHLICK then
			pTm:SetControlVisible("tm_curve_param", true)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_TUMBLIN_RUSHMEIER then
			pTm:SetControlVisible("tm_ldmax", true)
			pTm:SetControlVisible("tm_cmax", true)

			self.m_ctrlLdMax:SetRange(1, 200)
			self.m_ctrlLdMax:SetDefault(86)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_DRAGO then
			pTm:SetControlVisible("tm_ldmax", true)

			self.m_ctrlLdMax:SetRange(0, 200)
			self.m_ctrlLdMax:SetDefault(100)

			pTm:SetControlVisible("tm_gamma_slope", true)
			pTm:SetControlVisible("tm_gamma_start", true)
			pTm:SetControlVisible("tm_bias", true)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_REINHARD_DEVLIN then
			pTm:SetControlVisible("tm_compression_curve_adjustment_param", true)
			pTm:SetControlVisible("tm_intensity_adjustment_param_desc", true)
			pTm:SetControlVisible("tm_chromatic_adaptation", true)
			pTm:SetControlVisible("tm_light_adaptation", true)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_FILMLIC1 then
		elseif option == shader.PFMTonemapping.TONE_MAPPING_FILMLIC2 then
			pTm:SetControlVisible("tm_cutoff", true)
		elseif option == shader.PFMTonemapping.TONE_MAPPING_INSOMNIAC then
			pTm:SetControlVisible("tm_white_point", true)
			pTm:SetControlVisible("tm_black_point", true)
			pTm:SetControlVisible("tm_toe_strength", true)
			pTm:SetControlVisible("tm_shoulder_strength", true)
			pTm:SetControlVisible("tm_cross_over_point", true)
		end
	end)
	if tool.get_filmmaker():IsDeveloperModeEnabled() == false then
		pTm:SetControlVisible("tonemapping", false)
	end -- Tonemapping currently disabled, since Cycles now handles tonemapping internally. This may be re-enabled in the future to allow a wider variety of tonemapping algorithms to be used.
	self.m_ctrlToneMapping = toneMapping

	-- Exposure factor
	local fApplyToneMappingSettings = function()
		self:ApplyToneMappingSettings(self.m_rt:GetToneMapping())
	end
	self.m_ctrlExposure = pTm:AddSliderControl(
		gui.Loc("pfm_exposure"),
		"exposure",
		settings:GetExposure(),
		0,
		100,
		fApplyToneMappingSettings
	)
	self.m_ctrlExposure:SetTooltip(gui.Loc("pfm_render_setting_exposure"))
	pTm:LinkToUDMProperty("exposure", settings, "exposure")

	-- Max luminance capability of the display
	self.m_ctrlLdMax =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_ldmax"), "tm_ldmax", 100, 0, 200, fApplyToneMappingSettings)

	-- Maximum contrast ratio between on-screen luminances
	self.m_ctrlCMax =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_cmax"), "tm_cmax", 50, 1, 500, fApplyToneMappingSettings)

	-- Rational mapping curve parameter
	self.m_ctrlCurveParam =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_curve_param"), "tm_curve_param", 200, 1, 1000, fApplyToneMappingSettings)

	-- Gamma slope
	self.m_ctrlGammaSlope =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_gamma_slope"), "tm_gamma_slope", 4.5, 0, 10, fApplyToneMappingSettings)

	-- Gamma start
	self.m_ctrlGammaStart =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_gamma_start"), "tm_gamma_start", 0.018, 0, 2, fApplyToneMappingSettings)

	-- Bias
	self.m_ctrlBias =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_bias"), "tm_bias", 0.85, 0, 1, fApplyToneMappingSettings)

	-- Compression curve adjustment parameter
	self.m_ctrlCompressionCurveParam = pTm:AddSliderControl(
		gui.Loc("pfm_tone_mapping_compression_curve_adjustment_param"),
		"tm_compression_curve_adjustment_param",
		0.5,
		0,
		1,
		fApplyToneMappingSettings
	)

	-- Compression curve adjustment parameter
	self.m_ctrlIntensityAdjustmentParam = pTm:AddSliderControl(
		gui.Loc("pfm_tone_mapping_intensity_adjustment_param_desc"),
		"tm_intensity_adjustment_param_desc",
		1,
		0,
		1000,
		fApplyToneMappingSettings
	)

	-- Chromatic adaptation
	self.m_ctrlChromaticAdapation =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_chromatic_adaptation"), "tm_chromatic_adaptation", 0, 0, 1, fApplyToneMappingSettings)

	-- Light adaptation
	self.m_ctrlLightAdaptation =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_light_adaptation"), "tm_light_adaptation", 1, 0, 1, fApplyToneMappingSettings)

	-- Cutoff
	self.m_ctrlCutoff =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_cutoff"), "tm_cutoff", 0.025, 0, 0.5, fApplyToneMappingSettings)

	-- White point
	self.m_ctrlWhitePoint =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_white_point"), "tm_white_point", 10, 0, 20, fApplyToneMappingSettings)

	-- Black point
	self.m_ctrlBlackPoint =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_black_point"), "tm_black_point", 0.1, 0, 2, fApplyToneMappingSettings)

	-- Toe strength
	self.m_ctrlToeStrength =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_toe_strength"), "tm_toe_strength", 0.7, 0, 1, fApplyToneMappingSettings)

	-- Shoulder strength
	self.m_ctrlShoulderStrength =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_shoulder_strength"), "tm_shoulder_strength", 0.8, 0, 1, fApplyToneMappingSettings)

	-- Cross-over point
	self.m_ctrlCrossOverPoint =
		pTm:AddSliderControl(gui.Loc("pfm_tone_mapping_cross_over_point"), "tm_cross_over_point", 2, 0, 10, fApplyToneMappingSettings)

	toneMapping:SelectOption(4)
end
function gui.PFMRenderPreview:ApplyToneMappingSettings(toneMapping)
	-- self.m_rt:SetExposure(self.m_ctrlExposure:GetValue())

	local args = {}
	if toneMapping == shader.PFMTonemapping.TONE_MAPPING_WARD then
		table.insert(args, self.m_ctrlLdMax:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_FERWERDA then
		table.insert(args, self.m_ctrlLdMax:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_SCHLICK then
		table.insert(args, self.m_ctrlCurveParam:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_TUMBLIN_RUSHMEIER then
		table.insert(args, self.m_ctrlLdMax:GetValue())
		table.insert(args, self.m_ctrlCMax:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_DRAGO then
		table.insert(args, self.m_ctrlLdMax:GetValue())
		table.insert(args, self.m_ctrlBias:GetValue())
		table.insert(args, self.m_ctrlGammaStart:GetValue())
		table.insert(args, self.m_ctrlGammaSlope:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_REINHARD_DEVLIN then
		table.insert(args, self.m_ctrlChromaticAdapation:GetValue())
		table.insert(args, self.m_ctrlLightAdaptation:GetValue())
		table.insert(args, self.m_ctrlIntensityAdjustmentParam:GetValue())
		table.insert(args, self.m_ctrlCompressionCurveParam:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_FILMLIC1 then
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_FILMLIC2 then
		table.insert(args, self.m_ctrlCutoff:GetValue())
	elseif toneMapping == shader.PFMTonemapping.TONE_MAPPING_INSOMNIAC then
		table.insert(args, self.m_ctrlCrossOverPoint:GetValue())
		table.insert(args, self.m_ctrlBlackPoint:GetValue())
		table.insert(args, self.m_ctrlShoulderStrength:GetValue())
		table.insert(args, self.m_ctrlWhitePoint:GetValue())
		table.insert(args, self.m_ctrlToeStrength:GetValue())
	end
	self.m_rt:SetToneMappingArguments(args)
end
function gui.PFMRenderPreview:UpdateViewport(settings, camRot)
	self.m_rt:GetToneMappedImageElement():SetHorizontalRange(settings:GetPanoramaHorizontalRange())
	self.m_rt:GetToneMappedImageElement():SetHorizontalRange(settings:GetPanoramaHorizontalRange())
	self.m_rt:GetToneMappedImageElement():SetStereo(false)
	self.m_rt:GetToneMappedImageElement():SetReferenceCameraRotation(camRot)
	self.m_rt:GetToneMappedImageElement():SetToneMappingAlgorithm(
		settings:GetHDROutput() and shader.TONE_MAPPING_GAMMA_CORRECTION or shader.TONE_MAPPING_NONE
	)
	self.m_rt:GetToneMappedImageElement():SetExposure(1.0) -- Exposure was already applied
	self.m_rt:SetSaveAsHDR(settings:GetHDROutput())
	self:UpdateVRMode()
end
function gui.PFMRenderPreview:UpdateVRMode()
	local enableVrView = (
		self.m_renderedImageType ~= gui.PFMRenderPreview.IMAGE_TYPE_FLAT
		and tonumber(self.m_ctrlPreviewMode:GetOptionValue(self.m_ctrlPreviewMode:GetSelectedOption()))
			~= gui.PFMRenderPreview.VIEWPORT_MODE_FLAT
	)
	self.m_rt:GetToneMappedImageElement():SetVRView(enableVrView, tool.get_filmmaker())
end
function gui.PFMRenderPreview:GetRTOutputPath()
	local rtJob = self.m_rt:GetRTJob()
	local renderSettings = self.m_rt:GetRenderSettings()
	if renderSettings:IsRenderPreview() == true then
		return
	end
	local outputPath = tool.get_filmmaker():GetFrameRenderOutputPath(rtJob:GetRenderResultFrameIndex())
	local remainingSubStages = rtJob:GetRenderResultRemainingSubStages()
	if remainingSubStages > 0 then
		outputPath = outputPath .. "_" .. remainingSubStages
	end
	return outputPath
end
function gui.PFMRenderPreview:OnRemove()
	self:CancelRendering()
	if util.is_valid(self.m_cbOnTimeOffsetChanged) then
		self.m_cbOnTimeOffsetChanged:Remove()
	end
	util.remove(self.m_renderProgressBar)
end
function gui.PFMRenderPreview:InitializeSettings(parent)
	gui.PFMBaseViewport.InitializeSettings(self, parent)
	local p = self.m_settingsBox

	local generalMenu = p:AddCollapsibleSubMenu(gui.Loc("pfm_general"), "general")
	-- Preset
	local settings = tool.get_filmmaker():GetSettings()
	settings = (settings ~= nil) and settings:GetRenderSettings()
		or udm.create_property_from_schema(pfm.udm.SCHEMA, "RenderSettings")
	local ctrl, wrapper = generalMenu:AddDropDownMenu(gui.Loc("preset"), "preset", {
		{ "standard", gui.Loc("pfm_rt_preset_standard") },
		-- {"cinematic",gui.Loc("pfm_rt_preset_cinematic")},
		{ "vr", gui.Loc("pfm_rt_preset_vr") },
	}, settings:GetPreset())
	self.m_ctrlPreset = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_preset"))

	local rendererSettingsEl, renderSettingsCollapsible
	-- Render Engine
	local rendererOptions = {}
	for _, rendererInfo in ipairs(pfm.get_renderers()) do
		local identifier = rendererInfo:GetIdentifier()
		table.insert(rendererOptions, {
			identifier,
			rendererInfo:GetName(),
		})
	end
	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_render_engine"),
		"render_engine",
		rendererOptions,
		"cycles",
		function()
			util.remove(renderSettingsCollapsible)
			local rendererInfo = self:GetRendererInfo()
			if rendererInfo ~= nil then
				rendererSettingsEl, renderSettingsCollapsible = rendererInfo:InitializeUIRenderSettingControls(p, settings)
				if util.is_valid(rendererSettingsEl) then
					rendererSettingsEl:ResetControls()
					rendererSettingsEl:SetWidth(renderSettingsCollapsible:GetWidth())
					self.m_rendererSettingsElement = rendererSettingsEl
				end
				self.m_btPrepare:SetEnabled(rendererInfo:HasCapability("renderJobs"))
			end
		end
	)
	self.m_ctrlRenderEngine = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_render_engine"))
	generalMenu:LinkToUDMProperty("render_engine", settings, "renderEngine")

	-- Render Mode
	ctrl, wrapper = generalMenu:AddDropDownMenu(gui.Loc("pfm_render_mode"), "render_mode", {
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_COMBINED),
			gui.Loc("pfm_cycles_bake_type_combined"),
		},
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_ALBEDO),
			gui.Loc("pfm_cycles_bake_type_albedo"),
		},
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_NORMALS),
			gui.Loc("pfm_cycles_bake_type_normals"),
		},
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DEPTH), gui.Loc("pfm_cycles_bake_type_depth") },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_ALPHA), "Alpha" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_GEOMETRY_NORMAL), "Geometry Normal" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_SHADING_NORMAL), "Shading Normal" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_DIFFUSE), "Direct Diffuse" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_DIFFUSE_REFLECT), "Direct Diffuse Reflect" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_DIFFUSE_TRANSMIT), "Direct Diffuse Transmit" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_GLOSSY), "Direct Glossy" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_GLOSSY_REFLECT), "Direct Glossy Reflect" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_DIRECT_GLOSSY_TRANSMIT), "Direct Glossy Transmit" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_EMISSION), "Emission" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_DIFFUSE), "Indirect Diffuse" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_DIFFUSE_REFLECT), "Indirect Diffuse Reflect" },
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_DIFFUSE_TRANSMIT),
			"Indirect Diffuse Transmit",
		},
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_GLOSSY), "Indirect Glossy" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_GLOSSY_REFLECT), "Indirect Glossy Reflect" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_GLOSSY_TRANSMIT), "Indirect Glossy Transmit" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_SPECULAR), "Indirect Specular" },
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_SPECULAR_REFLECT),
			"Indirect Specular Reflect",
		},
		{
			tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_INDIRECT_SPECULAR_TRANSMIT),
			"Indirect Specular Transmit",
		},
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_UV), "UV" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_IRRADIANCE), "Irradiance" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_NOISE), "Noise" },
		{ tostring(pfm.RaytracingRenderJob.Settings.RENDER_MODE_CAUSTIC), "Caustic" },
	}, tostring(settings:GetMode()))
	self.m_ctrlRenderMode = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_render_mode"))
	generalMenu:LinkToUDMProperty("render_mode", settings, "mode")
	if tool.get_filmmaker():IsDeveloperModeEnabled() == false then
		generalMenu:SetControlVisible("render_mode", false)
	end

	-- Camera type
	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_cycles_cam_type"),
		"cam_type",
		{
			{
				tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_PERSPECTIVE),
				gui.Loc("pfm_cycles_cam_type_perspective"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_ORTHOGRAPHIC),
				gui.Loc("pfm_cycles_cam_type_orthographic"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA),
				gui.Loc("pfm_cycles_cam_type_panorama"),
			},
		},
		tostring(settings:GetCameraType()),
		function(camType, idx)
			generalMenu:SetControlVisible("panorama_type", idx == pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA)
			generalMenu:SetControlVisible("panorama_range", idx == pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA)
			generalMenu:SetControlVisible("equirect_mode", idx == pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA)
			self:UpdateVROptions()
		end
	)
	self.m_ctrlCamType = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_cam_type"))
	generalMenu:LinkToUDMProperty("cam_type", settings, "cameraType")

	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_cycles_cam_panorama"),
		"panorama_type",
		{
			{
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_EQUIRECTANGULAR),
				gui.Loc("pfm_cycles_cam_panorama_type_equirectangular"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_FISHEYE_EQUIDISTANT),
				gui.Loc("pfm_cycles_cam_panorama_type_equidistant"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_FISHEYE_EQUISOLID),
				gui.Loc("pfm_cycles_cam_panorama_type_equisolid"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_MIRRORBALL),
				gui.Loc("pfm_cycles_cam_panorama_type_mirrorball"),
			},
			{
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_CUBEMAP),
				gui.Loc("pfm_cycles_cam_panorama_type_cubemap"),
			},
		},
		tostring(settings:GetPanoramaType()),
		function()
			self:UpdateVROptions()
		end
	)
	self.m_ctrlPanoramaType = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_panorama_type"))
	generalMenu:LinkToUDMProperty("panorama_type", settings, "panoramaType")
	generalMenu:SetControlVisible("panorama_type", false)

	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_cycles_cam_equirect_mode"),
		"equirect_mode",
		{
			{ "mono", gui.Loc("mono") },
			{ "stereo", gui.Loc("stereo") },
		},
		settings:IsStereoscopic() and 1 or 0,
		function()
			self:UpdateVROptions()
		end
	)
	self.m_ctrlEquirectMode = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_equirect_mode"))
	generalMenu:LinkToUDMProperty("equirect_mode", settings, "stereoscopic", function(value)
		return (value == "stereo") and true or false
	end, function(value)
		return value and "stereo" or "mono"
	end)
	generalMenu:SetControlVisible("equirect_mode", false)

	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_cycles_preview_mode"),
		"preview_mode",
		{
			{ tostring(gui.PFMRenderPreview.VIEWPORT_MODE_FLAT), gui.Loc("pfm_cycles_preview_mode_flat") },
			{
				tostring(gui.PFMRenderPreview.VIEWPORT_MODE_360_LEFT_EYE),
				gui.Loc("pfm_cycles_preview_mode_360_left"),
			},
			{
				tostring(gui.PFMRenderPreview.VIEWPORT_MODE_360_RIGHT_EYE),
				gui.Loc("pfm_cycles_preview_mode_360_right"),
			},
		},
		tostring(settings:GetViewportMode()),
		function()
			self:UpdateViewportMode()
		end
	)
	self.m_ctrlPreviewMode = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_preview_mode"))
	generalMenu:LinkToUDMProperty("preview_mode", settings, "viewportMode")
	generalMenu:SetControlVisible("preview_mode", false)

	-- Horizontal panorama range
	ctrl, wrapper = generalMenu:AddDropDownMenu(gui.Loc("pfm_cycles_cam_panorama_range"), "panorama_range", {
		{ tostring(360), gui.Loc("pfm_cycles_degrees", { 360 }) },
		{ tostring(180), gui.Loc("pfm_cycles_degrees", { 180 }) },
	}, tostring(settings:GetPanoramaRange()))
	self.m_ctrlPanoramaRange = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_panorama_range"))
	generalMenu:LinkToUDMProperty("panorama_range", settings, "panoramaRange")
	generalMenu:SetControlVisible("panorama_range", false)

	-- Quality preset
	local presets = {
		{
			name = "very_low",
			emission_strength = 0.0,
			samples = 20.0,
			max_transparency_bounces = 32,
			supersampling = 1,
		},
		{
			name = "low",
			emission_strength = 0.0,
			samples = 40.0,
			max_transparency_bounces = 32,
			supersampling = 2,
		},
		{
			name = "medium",
			emission_strength = 0.0,
			samples = 80.0,
			max_transparency_bounces = 32,
			supersampling = 2,
		},
		{
			name = "high",
			emission_strength = 1.0,
			samples = 120.0,
			max_transparency_bounces = 64,
			supersampling = 4,
		},
		{
			name = "very_high",
			emission_strength = 1.0,
			samples = 200.0,
			max_transparency_bounces = 128,
			supersampling = 4,
		},
	}
	local options = {}
	for _, preset in ipairs(presets) do
		table.insert(options, { preset.name, gui.Loc("pfm_cycles_quality_preset_" .. preset.name) })
	end

	local qualityPreset, wrapper =
		generalMenu:AddDropDownMenu(gui.Loc("pfm_cycles_quality_preset"), "quality_preset", options, 0)
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_quality_preset"))

	-- Resolution
	local skipResolutionAttrCallbacks = false
	local function onResolutionChanged()
		local width, height = self:GetResolution()
		skipResolutionAttrCallbacks = true
		settings:SetWidth(width)
		settings:SetHeight(height)
		skipResolutionAttrCallbacks = false
	end
	local ctrlCustomWidth
	local ctrlCustomWidthWrapper
	local ctrlCustomHeight
	local ctrlCustomHeightWrapper
	local ctrlResolution
	ctrlResolution, ctrlResolutionWrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_resolution"),
		"resolution",
		{
			{ "1280x720", gui.Loc("pfm_resolution_hd_ready") },
			{ "1920x1080", gui.Loc("pfm_resolution_full_hd") },
			{ "2560x1440", gui.Loc("pfm_resolution_quad_hd") },
			{ "2048x1080", gui.Loc("pfm_resolution_2k") },
			{ "3840x2160", gui.Loc("pfm_resolution_4k") },
			{ "7680x4320", gui.Loc("pfm_resolution_8k") },
			{ "custom", gui.Loc("custom") }
		},
		0,
		function()
			onResolutionChanged()
			local selectedOption = self.m_ctrlResolution:GetSelectedOption()
			local resolution = self.m_ctrlResolution:GetOptionValue(selectedOption)
			local custom = (resolution == "custom")
			ctrlCustomWidthWrapper:SetVisible(custom)
			ctrlCustomHeightWrapper:SetVisible(custom)
		end
	)
	self.m_ctrlResolution = ctrlResolution
	ctrlResolutionWrapper:SetTooltip(gui.Loc("pfm_render_setting_resolution"))

	ctrlCustomWidth, ctrlCustomWidthWrapper = generalMenu:AddTextEntry(
		gui.Loc("pfm_width"),
		"custom_width",
		"1920",
		onResolutionChanged, true
	)
	ctrlCustomWidthWrapper:SetVisible(false)
	ctrlCustomWidth:SetRange(0, 65536)
	ctrlCustomWidth:SetIntegerOnly(true)
	ctrlCustomWidth:SetStepArrowsEnabled(false)
	self.m_ctrlCustomWidth = ctrlCustomWidth

	ctrlCustomHeight, ctrlCustomHeightWrapper = generalMenu:AddTextEntry(
		gui.Loc("pfm_height"),
		"custom_height",
		"1200",
		onResolutionChanged, true
	)
	ctrlCustomHeightWrapper:SetVisible(false)
	ctrlCustomHeight:SetRange(0, 65536)
	ctrlCustomHeight:SetIntegerOnly(true)
	ctrlCustomHeight:SetStepArrowsEnabled(false)
	self.m_ctrlCustomHeight = ctrlCustomHeight

	local function update_resolution()
		if skipResolutionAttrCallbacks then
			return
		end
		local text = tostring(settings:GetWidth()) .. "x" .. tostring(settings:GetHeight())
		self.m_ctrlResolution:ClearSelectedOption()
		if ctrlResolution:HasOption(text) then
			ctrlResolution:SelectOption(text)
		else
			self.m_ctrlResolution:SelectOption("custom")
			ctrlCustomWidth:SetText(tostring(settings:GetWidth()))
			ctrlCustomHeight:SetText(tostring(settings:GetHeight()))
		end
		ctrlResolutionWrapper:UpdateText()
	end
	--settings:GetWidthAttr():AddChangeListener(update_resolution)
	--settings:GetHeightAttr():AddChangeListener(update_resolution)

	local w = settings:GetWidth()
	local h = settings:GetHeight()
	self.m_ctrlResolution:SelectOption(1)
	-- TODO: Add VR resolution options

	-- Number of frames
	ctrl = generalMenu:AddSliderControl(
		gui.Loc("pfm_number_of_frames_to_render"),
		"frame_count",
		settings:GetNumberOfFrames(),
		1,
		100,
		nil,
		1.0,
		true
	)
	self.m_ctrlFrameCount = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_frame_count"))
	generalMenu:LinkToUDMProperty("frame_count", settings, "numberOfFrames")
	self.m_ctrlFrameCount:AddCallback("PopulateContextMenu", function(p, pContext)
		pContext
			:AddItem(gui.Loc("pfm_number_of_frames_set_to_end_of_clip"), function()
				if self:IsValid() == false then
					return
				end
				local pfm = tool.get_filmmaker()
				local numFrames = 0
				local startFrame, endFrame = pfm:GetPlayheadClipRange()
				startFrame = pfm:GetFrameOffset()
				if startFrame ~= nil and endFrame ~= nil then
					numFrames = math.max(endFrame - startFrame + 1, 1)
				end
				self.m_ctrlFrameCount:GrowRangeToValue(numFrames)
				self.m_ctrlFrameCount:SetValue(numFrames)
			end)
			:SetName("to_end_of_clip")
		pContext
			:AddItem(gui.Loc("pfm_number_of_frames_set_to_end_of_session"), function()
				if self:IsValid() == false then
					return
				end
				local pfm = tool.get_filmmaker()
				local numFrames = math.max(pfm:GetLastFrameIndex() - pfm:GetFrameOffset() + 1, 1)
				self.m_ctrlFrameCount:GrowRangeToValue(numFrames)
				self.m_ctrlFrameCount:SetValue(numFrames)
			end)
			:SetName("to_end_of_session")
	end)

	local _, colorTransforms = file.find("modules/open_color_io/configs/*")
	local colorTransformOptions = { { "none", "none" } }
	for _, ct in ipairs(colorTransforms) do
		table.insert(colorTransformOptions, { ct, ct })
	end
	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_color_transform"),
		"color_transform",
		colorTransformOptions,
		settings:GetColorTransform()
	)
	self.m_ctrlColorTransform = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_color_transform"))
	generalMenu:LinkToUDMProperty("color_transform", settings, "colorTransform")

	-- TODO: Allow custom looks for custom color transforms!
	ctrl, wrapper = generalMenu:AddDropDownMenu(gui.Loc("pfm_color_transform_look"), "color_transform_look", {
		{ "None", gui.Loc("none") },
		{ "Very High Contrast", gui.Loc("pfm_color_transform_filmic_blender_very_high_contrast") },
		{ "High Contrast", gui.Loc("pfm_color_transform_filmic_blender_high_contrast") },
		{ "Medium High Contrast", gui.Loc("pfm_color_transform_filmic_blender_medium_high_contrast") },
		{ "Medium Contrast", gui.Loc("pfm_color_transform_filmic_blender_medium_contrast") },
		{ "Medium Low Contrast", gui.Loc("pfm_color_transform_filmic_blender_medium_low_contrast") },
		{ "Low Contrast", gui.Loc("pfm_color_transform_filmic_blender_low_contrast") },
		{ "Very Low Contrast", gui.Loc("pfm_color_transform_filmic_blender_very_low_contrast") },
	}, settings:GetColorTransformLook())
	self.m_ctrlColorTransformLook = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_color_transform_look"))
	generalMenu:LinkToUDMProperty("color_transform_look", settings, "colorTransformLook")

	-- Output format
	local gammaCorrection = 2.2
	ctrl, wrapper = generalMenu:AddDropDownMenu(
		gui.Loc("pfm_cycles_output_format"),
		"output_format",
		{
			{ tostring(util.IMAGE_FORMAT_HDR), "HDR" },
			{
				tostring(util.IMAGE_FORMAT_PNG),
				"PNG (" .. locale.get_text("pfm_gamma_corrected", { gammaCorrection }) .. ")",
			},
			{
				tostring(util.IMAGE_FORMAT_BMP),
				"BMP (" .. locale.get_text("pfm_gamma_corrected", { gammaCorrection }) .. ")",
			},
			{
				tostring(util.IMAGE_FORMAT_TGA),
				"TGA (" .. locale.get_text("pfm_gamma_corrected", { gammaCorrection }) .. ")",
			},
			{
				tostring(util.IMAGE_FORMAT_JPG),
				"JPG (" .. locale.get_text("pfm_gamma_corrected", { gammaCorrection }) .. ")",
			},
		},
		tostring(settings:GetOutputFormat()),
		function(el, option)
			local format = tonumber(self.m_ctrlOutputFormat:GetOptionValue(self.m_ctrlOutputFormat:GetSelectedOption()))
			self.m_rt:SetImageSaveFormat(format)
		end
	)
	self.m_ctrlOutputFormat = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_output_format"))
	generalMenu:LinkToUDMProperty("output_format", settings, "outputFormat")

	-- Preview quality
	ctrl, wrapper = generalMenu:AddDropDownMenu(gui.Loc("pfm_cycles_preview_quality"), "preview_quality", {
		{ tostring(gui.PFMRenderPreview.PREVIEW_QUALITY_LOW), gui.Loc("low") },
		{ tostring(gui.PFMRenderPreview.PREVIEW_QUALITY_MEDIUM), gui.Loc("medium") },
		{ tostring(gui.PFMRenderPreview.PREVIEW_QUALITY_HIGH), gui.Loc("high") },
	}, tostring(gui.PFMRenderPreview.PREVIEW_QUALITY_LOW))
	self.m_ctrlPreviewQuality = ctrl
	wrapper:SetTooltip(gui.Loc("pfm_render_setting_preview_quality"))
	generalMenu:LinkToUDMProperty("preview_quality", settings, "previewQuality")

	-- Output directory
	--[[local outputDir = gui.create("file_entry",p)
	outputDir:SetBrowseHandler(function(resultHandler)
		local pFileDialog = pfm.create_file_open_dialog(function(el,fileName)
			if(fileName == nil) then return end
			resultHandler(fileName)
		end)
		pFileDialog:MakeDirectoryExplorer()
		pFileDialog:SetRootPath(util.get_addon_path())
		pFileDialog:SetPath(outputDir:GetValue())
		pFileDialog:Update()
	end)
	outputDir:SetValue("render/")
	outputDir:SetTooltip(gui.Loc("pfm_output_directory_desc"))
	self.m_ctrlOutputDir = outputDir

	outputDir:Wrap("editable_entry"):SetText(gui.Loc("pfm_output_directory"))]]

	-- self.m_ctrlPreStage = generalMenu:AddToggleControl(locale.get_text("pfm_prestage_only","prestage",false)
	ctrl, wrapper = generalMenu:AddToggleControl(gui.Loc("pfm_render_world"), "render_world", settings:ShouldRenderWorld())
	self.m_ctrlRenderWorld = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_render_world"))
	ctrl, wrapper = generalMenu:AddToggleControl(
		gui.Loc("pfm_render_game_objects"),
		"render_game_entities",
		settings:ShouldRenderGameObjects()
	)
	self.m_ctrlRenderGameEntities = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_render_game_entities"))
	ctrl, wrapper = generalMenu:AddToggleControl(gui.Loc("pfm_render_player"), "render_player", settings:ShouldRenderPlayer())
	self.m_ctrlRenderPlayer = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_render_player"))
	ctrl, wrapper = generalMenu:AddToggleControl(
		gui.Loc("pfm_render_frustum_culling"),
		"frustum_culling",
		settings:IsCameraFrustumCullingEnabled()
	)
	self.m_ctrlFrustumCulling = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_frustum_culling"))
	ctrl, wrapper =
		generalMenu:AddToggleControl(gui.Loc("pfm_render_pvs_culling"), "pvs_culling", settings:IsPvsCullingEnabled())
	self.m_ctrlPVSCulling = ctrl
	ctrl:SetTooltip(gui.Loc("pfm_render_setting_pvs_culling"))

	generalMenu:LinkToUDMProperty("render_world", settings, "renderWorld")
	generalMenu:LinkToUDMProperty("render_game_entities", settings, "renderGameObjects")
	generalMenu:LinkToUDMProperty("render_player", settings, "renderPlayer")
	generalMenu:LinkToUDMProperty("frustum_culling", settings, "cameraFrustumCullingEnabled")
	generalMenu:LinkToUDMProperty("pvs_culling", settings, "pvsCullingEnabled")

	-- Presets
	qualityPreset:AddCallback("OnOptionSelected", function(el, option)
		local preset = presets[option + 1]
		if preset == nil then
			return
		end
		local rendererInfo = self:GetRendererInfo()
		if rendererInfo ~= nil and util.is_valid(self.m_rendererSettingsElement) then
			rendererInfo:ApplyUIRenderSettingsPreset(self.m_rendererSettingsElement, settings, preset)
		end
	end)
	-- qualityPreset:SelectOption(2)

	self.m_ctrlPreset:AddCallback("OnOptionSelected", function(el, option)
		local opt = self.m_ctrlPreset:GetOptionValue(option)
		if opt == "standard" then
			self.m_ctrlCamType:SelectOption(tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_PERSPECTIVE))
		elseif opt == "cinematic" then
			self.m_ctrlCamType:SelectOption(tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_PERSPECTIVE))
		elseif opt == "vr" then
			self.m_ctrlCamType:SelectOption(tostring(pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA))
			self.m_ctrlPanoramaType:SelectOption(
				tostring(pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_EQUIRECTANGULAR)
			)
			self.m_ctrlEquirectMode:SelectOption("stereo")
		end
		self:UpdateVROptions()
	end)
	self.m_ctrlPreset:SelectOption(0)

	self:InitializeToneMapControls(p, settings)

	skipResolutionAttrCallbacks = true
	settings:SetWidth(w)
	settings:SetHeight(h)
	skipResolutionAttrCallbacks = false
	update_resolution()
end
function gui.PFMRenderPreview:GetRendererInfo()
	local renderer = self.m_ctrlRenderEngine:GetOptionValue(self.m_ctrlRenderEngine:GetSelectedOption())
	return pfm.get_renderer_info(renderer)
end
function gui.PFMRenderPreview:SetRenderer(renderer)
	self.m_ctrlRenderEngine:SelectOption(renderer)
end
function gui.PFMRenderPreview:GetResolution()
	local width = 0
	local height = 0
	if(self.m_ctrlCustomWidth:IsVisible()) then
		width = toint(self.m_ctrlCustomWidth:GetText())
		height = toint(self.m_ctrlCustomHeight:GetText())
	else
		local selectedOption = self.m_ctrlResolution:GetSelectedOption()
		local resolution = self.m_ctrlResolution:GetOptionValue(selectedOption)
		resolution = string.split(resolution, "x")
		if resolution[1] ~= nil then
			width = tonumber(resolution[1]) or 0
		end
		if resolution[2] ~= nil then
			height = tonumber(resolution[2]) or 0
		end
	end
	return width, height
end
function gui.PFMRenderPreview:IsInVRMode()
	return tonumber(self.m_ctrlCamType:GetOptionValue(self.m_ctrlCamType:GetSelectedOption()))
			== pfm.RaytracingRenderJob.Settings.CAM_TYPE_PANORAMA
		and tonumber(self.m_ctrlPanoramaType:GetOptionValue(self.m_ctrlPanoramaType:GetSelectedOption()))
			== pfm.RaytracingRenderJob.Settings.PANORAMA_TYPE_EQUIRECTANGULAR
	--and self.m_ctrlEquirectMode:GetOptionValue(self.m_ctrlEquirectMode:GetSelectedOption()) == "stereo"
end
function gui.PFMRenderPreview:UpdateViewportMode()
	self.m_rt:GetToneMappedImageElement():SetStereoImage(
		(
			tonumber(self.m_ctrlPreviewMode:GetOptionValue(self.m_ctrlPreviewMode:GetSelectedOption()))
			== gui.PFMRenderPreview.VIEWPORT_MODE_360_RIGHT_EYE
		)
				and gui.VRView.STEREO_IMAGE_RIGHT
			or gui.VRView.STEREO_IMAGE_LEFT
	)
	self:UpdateVRMode()
end
function gui.PFMRenderPreview:UpdateVROptions()
	local vrMode = self:IsInVRMode()
	self:UpdateVRMode()
	self.m_settingsBox:SetControlVisible("preview_mode", vrMode)

	local newOptions
	local selectedOption
	if vrMode == false then
		if self.m_usesVrResolutions == true then
			self.m_usesVrResolutions = false
			newOptions = {
				{ "1280x720", gui.Loc("pfm_resolution_hd_ready") },
				{ "1920x1080", gui.Loc("pfm_resolution_full_hd") },
				{ "2560x1440", gui.Loc("pfm_resolution_quad_hd") },
				{ "2048x1080", gui.Loc("pfm_resolution_2k") },
				{ "3840x2160", gui.Loc("pfm_resolution_4k") },
				{ "7680x4320", gui.Loc("pfm_resolution_8k") },
			}
			selectedOption = 1
		end
	else
		if self.m_usesVrResolutions ~= true then
			self.m_usesVrResolutions = true
			newOptions = {
				{ "1080x1200", gui.Loc("pfm_resolution_vr_vive") },
				{ "1440x1600", gui.Loc("pfm_resolution_vr_vive_pro_and_index") },
				{ "1440x1700", gui.Loc("pfm_resolution_vr_vive_cosmo") },
				{ "1832x1920", gui.Loc("pfm_resolution_vr_oculus_quest") },
				{ "1280x1440", gui.Loc("pfm_resolution_vr_oculus_rift_s_and_go") },
			}
			selectedOption = 0
		end
	end
	if newOptions == nil then
		return
	end
	self.m_ctrlResolution:ClearOptions()
	for _, option in pairs(newOptions) do
		self.m_ctrlResolution:AddOption(option[2], option[1])
	end
	self.m_ctrlResolution:SelectOption(selectedOption)
end
function gui.PFMRenderPreview:GetFrameRenderOutputPath(frameIndex)
	local path = tool.get_filmmaker():GetFrameRenderOutputPath(frameIndex)
	if path == nil then
		return
	end
	return path .. "." .. util.get_image_format_file_extension(self.m_rt:GetImageSaveFormat())
end
function gui.PFMRenderPreview:InitializeControls()
	gui.PFMBaseViewport.InitializeControls(self)

	local controlsWrapper = gui.create("WIBase", self.m_vpContents)
	controlsWrapper:SetSize(64, 35)

	self.m_playControls = gui.create("playback_controls", controlsWrapper)
	self.m_playControls:SetName("playback_controls")
	self.m_playControls:CenterToParentX()
	self.m_playControls:SetAnchor(0.5, 0, 0.5, 0)
	self.m_playControls:LinkToPFMProject(tool.get_filmmaker())

	local controlsLeft = gui.create_hbox(controlsWrapper)
	self.m_controlsLeft = controlsLeft

	local controlsRight = gui.create_hbox(controlsWrapper)
	self.m_controlsRight = controlsRight
	controlsWrapper:AddCallback("OnSizeChanged", function()
		controlsRight:SetX(controlsWrapper:GetWidth() - controlsRight:GetWidth())
	end)

	local function create_button(parent, id, text, onPress)
		local bt = gui.create("pfm_button", parent)
		bt:AddCallback("OnPressed", onPress)
		bt:SetName(id)
		bt:SetText(text)
		bt:SetHeight(28)
		bt:SizeToContents()
		return bt
	end

	self.m_btCancel = create_button(controlsLeft, "bt_cancel", gui.Loc("pfm_cancel_rendering"), function()
		if self.m_rt:GetState() == gui.RaytracedViewport.STATE_RENDERING then
			self:CancelRendering()
		end
		self.m_btCancel:SetVisible(false)
		self.m_btStop:SetVisible(false)
		self.m_renderBtContainer:SetVisible(true)
	end)
	self.m_btCancel:SetVisible(false)

	self.m_btStop = create_button(controlsLeft, "bt_stop", gui.Loc("pfm_stop_rendering"), function()
		local scene = self.m_rt:GetRenderScene()
		if scene == nil or scene:IsValid() == false then
			return
		end
		scene:StopRendering()
		self.m_btCancel:SetVisible(false)
		self.m_btStop:SetVisible(false)
	end)
	self.m_btStop:SetVisible(false)

	local btContainer = gui.create_hbox(controlsLeft)
	self.m_renderBtContainer = btContainer
	self.m_btRefreshPreview = create_button(
		btContainer,
		"bt_render_preview",
		gui.Loc("pfm_render_preview"),
		function()
			self:Refresh(true)
		end
	)
	self.m_btRefreshPreview:SetTooltip(gui.Loc("pfm_refresh_preview"))

	self.m_btRefresh = create_button(btContainer, "bt_render_image", gui.Loc("pfm_render_image"), function()
		self:Refresh()
	end)
	self.m_btRefresh:SetTooltip(gui.Loc("pfm_render_frame"))

	self.m_btPrepare = create_button(
		controlsRight,
		"bt_create_render_job",
		gui.Loc("pfm_create_render_job"),
		function()
			self:Refresh(false, true)
		end
	)
	self.m_btPrepare:SetTooltip(gui.Loc("pfm_create_render_job_desc"))

	local btTools = gui.PFMButton.create(controlsRight, "gear-fill", function() end)
	self.m_btTools = btTools
	btTools:SetName("misc_options")
	btTools:SetupContextMenu(function(pContext)
		pContext
			:AddItem(gui.Loc("pfm_open_output_dir"), function()
				self:OpenOutputDirectory()
			end)
			:SetName("open_output_dir")
	end, true)

	--[[self.m_btApplyPostProcessing = gui.PFMButton.create(controls,"gui/pfm/icon_cp_generic_button_large","gui/pfm/icon_cp_generic_button_large_activated",function()
		local filmmaker = tool.get_filmmaker()
		local frameStart = filmmaker:GetClampedFrameOffset()
		local frameEnd = math.max(math.min(frameStart +self.m_ctrlFrameCount:GetValue() -1,filmmaker:GetLastFrameIndex()),frameStart)
		self.m_applyPostProcessing = {
			startFrame = frameStart,
			endFrame = frameEnd,
			curFrame = frameStart,
			nextUpdate = time.cur_time() +4 -- TODO: A smaller update time can cause discrepancies between the game frame and the render frame. Why? FIXME
		}
		filmmaker:GoToFrame(frameStart)
		self:EnableThinking()
	end)
	self.m_btApplyPostProcessing:SetText(gui.Loc("pfm_apply_post_processing"))]]

	controlsLeft:Update()
end
function gui.PFMRenderPreview:OpenOutputDirectory()
	local frameFilePath = self:GetFrameRenderOutputPath()
	if frameFilePath == nil then
		return
	end
	local path = util.Path.CreateFilePath(frameFilePath)
	if file.exists(frameFilePath) then
		util.open_path_in_explorer(path:GetPath(), path:GetFileName())
	else
		util.open_path_in_explorer(path:GetPath())
	end
end
function gui.PFMRenderPreview:GetMiscOptionsButton()
	return self.m_btTools
end
function gui.PFMRenderPreview:OnThink()
	gui.PFMBaseViewport.OnThink(self)

	if self.m_applyPostProcessing == nil then
		return
	end

	local t = time.cur_time()
	if t < self.m_applyPostProcessing.nextUpdate then
		return
	end
	self.m_applyPostProcessing.nextUpdate = time.cur_time() + 4

	-- self:UpdateDepthOfField()
	local filmmaker = tool.get_filmmaker()
	local outputPath = filmmaker:GetFrameRenderOutputPath(filmmaker:GetClampedFrameOffset())
	self.m_rt:SaveImage(outputPath)

	local nextFrame = self.m_applyPostProcessing.curFrame + 1
	self.m_applyPostProcessing.curFrame = nextFrame
	if nextFrame > self.m_applyPostProcessing.endFrame then
		self.m_applyPostProcessing = nil
		self:DisableThinking()
		return
	end
	filmmaker:GoToFrame(nextFrame)
end
function gui.PFMRenderPreview:IsRendering()
	return self.m_rt:IsRendering()
end
function gui.PFMRenderPreview:GetRenderSettings(preview, prepareOnly)
	preview = preview or false
	local settings = self.m_rt:GetRenderSettings()
	local renderMode = pfm.RaytracingRenderJob.Settings.RENDER_MODE_COMBINED

	local selectedRenderMode = tonumber(self.m_ctrlRenderMode:GetValue())
	renderMode = selectedRenderMode

	local width, height = self:GetResolution()

	local previewQuality =
		tonumber(self.m_ctrlPreviewQuality:GetOptionValue(self.m_ctrlPreviewQuality:GetSelectedOption()))
	local samples
	if preview then
		local qualityResolutions = {
			[0] = 512,
			[1] = 512,
			[2] = 1024,
		}
		local qualitySamples = {
			[0] = 4,
			[1] = 8,
			[2] = 16,
		}
		samples = qualitySamples[previewQuality]
		local aspectRatio = width / height
		if width > height then
			height = qualityResolutions[previewQuality]
			width = height * aspectRatio
			if (width % 1.0) > 0.001 then
				-- Round to the nearest value dividable by 2
				if (math.floor(width) % 2.0) <= 0.001 then
					width = math.floor(width)
				else
					width = math.ceil(width)
				end
			end
		else
			width = qualityResolutions[previewQuality]
			height = width / aspectRatio
			if (height % 1.0) > 0.001 then
				-- Round to the nearest value dividable by 2
				if (math.floor(height) % 2.0) <= 0.001 then
					height = math.floor(height)
				else
					height = math.ceil(height)
				end
			end
		end
	end

	settings:SetUseProgressiveRefinement(false)

	local rendererInfo = self:GetRendererInfo()
	if rendererInfo ~= nil then
		rendererInfo:ApplyRenderSettings(self.m_rendererSettingsElement, settings, preview)
		if samples ~= nil then
			settings:SetSamples(samples)
		end
	end
	settings:SetRenderMode(renderMode)
	settings:SetRenderEngine(self.m_ctrlRenderEngine:GetValue())
	settings:SetFrameCount(preview and 1 or self.m_ctrlFrameCount:GetValue())
	settings:SetPreStageOnly(prepareOnly == true)
	settings:SetRenderWorld(self.m_ctrlRenderWorld:IsChecked())
	settings:SetRenderGameEntities(self.m_ctrlRenderGameEntities:IsChecked())
	settings:SetRenderPlayer(self.m_ctrlRenderPlayer:IsChecked())
	settings:SetCameraFrustumCullingEnabled(self.m_ctrlFrustumCulling:IsChecked())
	settings:SetPVSCullingEnabled(self.m_ctrlPVSCulling:IsChecked())
	settings:SetCamType(tonumber(self.m_ctrlCamType:GetValue()))
	settings:SetPanoramaType(tonumber(self.m_ctrlPanoramaType:GetValue()))
	settings:SetPanoramaHorizontalRange(
		tonumber(self.m_ctrlPanoramaRange:GetOptionValue(self.m_ctrlPanoramaRange:GetSelectedOption()))
	)
	settings:SetStereoscopic(
		self.m_ctrlEquirectMode:GetOptionValue(self.m_ctrlEquirectMode:GetSelectedOption()) == "stereo"
	)
	settings:SetWidth(width)
	settings:SetHeight(height)
	settings:SetExposure(self.m_ctrlExposure:GetValue())
	settings:SetHDROutput(
		tonumber(self.m_ctrlOutputFormat:GetOptionValue(self.m_ctrlOutputFormat:GetSelectedOption()))
			== util.IMAGE_FORMAT_HDR
	)

	settings:SetColorTransform(self.m_ctrlColorTransform:GetOptionValue(self.m_ctrlColorTransform:GetSelectedOption()))
	settings:SetColorTransformLook(
		self.m_ctrlColorTransformLook:GetOptionValue(self.m_ctrlColorTransformLook:GetSelectedOption())
	)
	return settings
end
function gui.PFMRenderPreview:CancelRendering()
	if self.m_rt:GetState() == gui.RaytracedViewport.STATE_RENDERING then
		self.m_rt:CancelRendering()
	end
	console.run("cl_max_fps", tostring(console.get_convar_int("pfm_max_fps"))) -- Unclamp FPS
end
function gui.PFMRenderPreview:Refresh(preview, prepareOnly)
	local pm = tool.get_filmmaker()
	if util.is_valid(pm) and pm:CheckBuildKernels() then
		return
	end
	if self.m_ctrlRenderEngine:GetValue() == "pragma" then
		local probe = ents.iterator({
			ents.IteratorFilterComponent(ents.COMPONENT_PFM_ACTOR),
			ents.IteratorFilterComponent(ents.COMPONENT_REFLECTION_PROBE),
		})()
		local entLightmapper = ents.iterator({
			ents.IteratorFilterComponent(ents.COMPONENT_PFM_ACTOR),
			ents.IteratorFilterComponent(ents.COMPONENT_PFM_BAKED_LIGHTING),
		})()
		local hasProbe = (probe ~= nil)
		local hasBakedLighting = (entLightmapper ~= nil)
		if hasBakedLighting then
			local lightmapC = entLightmapper:GetComponent(ents.COMPONENT_LIGHT_MAP)
			if lightmapC == nil or #lightmapC:GetMemberValue("lightmapMaterial") == 0 then
				hasBakedLighting = false
			end
		end

		if hasProbe == false then
			if self.m_printedBakedProbeNotification ~= true then
				self.m_printedBakedProbeNotification = true
				local url =
					"https://wiki.pragma-engine.com/books/pragma-filmmaker/page/rendering-animations#bkmrk-reflection-probe"
				pfm.create_popup_message(
					'{[l:url "' .. url .. '"]}' .. locale.get_text("pfm_popup_no_reflection_probe") .. "{[/l]}"
				)
			end
		end
		if hasBakedLighting == false then
			if self.m_printedBakedLightingNotification ~= true then
				self.m_printedBakedLightingNotification = true
				local url =
					"https://wiki.pragma-engine.com/books/pragma-filmmaker/page/rendering-animations#bkmrk-lightmaps"
				pfm.create_popup_message(
					'{[l:url "' .. url .. '"]}' .. locale.get_text("pfm_popup_no_lightmap") .. "{[/l]}"
				)
			end
		end
	end

	self:CancelRendering()
	tool.get_filmmaker():StopLiveRaytracing()
	self.m_btCancel:SetVisible(true)
	self.m_renderBtContainer:SetVisible(false)

	preview = preview or false
	local settings = self:GetRenderSettings(preview, prepareOnly)

	if settings:ShouldUseProgressiveRefinement() then
		self.m_btStop:SetVisible(true)
	end

	self.m_renderedImageType = gui.PFMRenderPreview.IMAGE_TYPE_FLAT
	if self:IsInVRMode() then
		if settings:IsStereoscopic() then
			self.m_renderedImageType = gui.PFMRenderPreview.IMAGE_TYPE_STEREO
		else
			self.m_renderedImageType = gui.PFMRenderPreview.IMAGE_TYPE_MONO
		end
	end

	console.run("cl_max_fps", "4") -- Clamp max fps to make more resources available for the renderer
	self.m_rt:Refresh(preview, function(rtJob)
		self:CallCallbacks("InitializeRender", rtJob, settings, preview)
	end)
	local camRot = Quaternion()
	-- TODO: Can we guarantee that this is the target camera of the render?
	local cam = game.get_render_scene_camera()
	if cam ~= nil then
		camRot = cam:GetEntity():GetRotation()
	end
	self:UpdateViewport(settings, camRot)

	self:CallCallbacks("OnRenderImage", preview, prepareOnly)
end
gui.register("pfm_render_preview", gui.PFMRenderPreview)
