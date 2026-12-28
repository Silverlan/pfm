-- SPDX-FileCopyrightText: (c) 2026 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

function gui.PFMActorEditor:ToggleCameraLink(actor)
	util.remove(self.m_cameraLinkOutlineElement)
	util.remove(self.m_cbCamLinkGameplayCb)

	local filmmaker = tool.get_filmmaker()
	local entActor = actor:FindEntity()
	local vp = filmmaker:GetViewport()
	if util.is_valid(vp) == false or util.is_valid(entActor) == false then
		return
	end
	local cam = vp:GetCamera()
	if util.is_valid(cam) == false then
		return
	end
	local ent = cam:GetEntity()
	if ent:HasComponent("pfm_camera_actor_link") then
		ent:RemoveComponent("pfm_camera_actor_link")
		if self.m_camLinkOrigFov ~= nil then
			cam:SetFOV(self.m_camLinkOrigFov)
			self.m_camLinkOrigFov = nil
		end
		if self.m_camLinkOrigPose ~= nil then
			vp:SetWorkCameraPose(self.m_camLinkOrigPose)
			self.m_camLinkOrigPose = nil
		end
		self:TagRenderSceneAsDirty()
		self:CallCallbacks("OnCameraLinkModeEnded", actor)
	else
		local c = cam:GetEntity():AddComponent("pfm_camera_actor_link")

		local vpInner = vp:GetViewport()
		local el = gui.create("WIOutlinedRect", vpInner, 0, 0, vpInner:GetWidth(), vpInner:GetHeight(), 0, 0, 1, 1)
		el:SetColor(pfm.get_color_scheme_color("green"))
		el:SetZPos(10)
		self.m_cameraLinkOutlineElement = el

		if c ~= nil then
			c:SetTargetActor(entActor)
			local lightSpotC = entActor:GetComponent(ents.COMPONENT_LIGHT_SPOT)
			if lightSpotC ~= nil then
				self.m_camLinkOrigFov = cam:GetFOV()
				self.m_camLinkOrigPose = cam:GetEntity():GetPose()
				cam:SetFOV(lightSpotC:GetOuterConeAngle())
			end
			local camC = entActor:GetComponent(ents.COMPONENT_CAMERA)
			if camC ~= nil then
				cam:SetFOV(camC:GetFOV())
			end
			vp:SetWorkCameraPose(entActor:GetPose())
			self:TagRenderSceneAsDirty()
		end
		local vp = tool.get_filmmaker():GetViewport()
		if util.is_valid(vp) then
			vp:SetGameplayMode(true)
			self.m_cbCamLinkGameplayCb = input.add_callback("OnMouseInput", function(button, action, mods)
				if action == input.STATE_PRESS then
					self:ToggleCameraLink(actor)
					if vp:IsValid() then
						vp:SetGameplayMode(false)
					end
				end
			end)
		end
		self:CallCallbacks("OnCameraLinkModeEntered", actor)
	end
end
