-- SPDX-FileCopyrightText: (c) 2026 Silverlan <opensource@pragma-engine.com>
-- SPDX-License-Identifier: MIT

function gui.PFMActorEditor:UpdatePropertyIcons(uuid, componentId, propPath)
	local itemC, ctrlData, componentData, actorData = self:GetPropertyEntry(uuid, componentId, propPath)
	if itemC == nil then
		return
	end
	return self:DoUpdatePropertyIcons(actorData, ctrlData)
end
function gui.PFMActorEditor:DoUpdatePropertyIcons(actorData, controlData)
	local cData = actorData.componentData[controlData.componentId]
	if
		cData == nil
		or cData.items[controlData.path] == nil
		or util.is_valid(cData.items[controlData.path].treeElement) == false
	then
		return
	end
	local el = cData.items[controlData.path].treeElement
	el:ClearIcons()
	local channel = self:GetAnimationChannel(actorData.actor, controlData.path, false)
	if channel ~= nil then
		local icon = el:AddUniqueIcon("gui/pfm/icon_animated", {"editor-icon", "editor-property-icon", "editor-property-icon--animated"})
		if util.is_valid(icon) then
			icon:SetName("animated")
			icon:SetCursor(gui.CURSOR_SHAPE_HAND)
			icon:SetMouseInputEnabled(true)
			icon:SetTooltip(gui.Loc("pfm_animated"))
			util.remove(icon.__cbShowAnim)
			icon.__cbShowAnim = icon:AddCallback("OnMouseEvent", function(wrapper, button, state, mods)
				if button == input.MOUSE_BUTTON_LEFT then
					if state == input.STATE_PRESS then
						el:Select()
						time.create_simple_timer(0.0, function()
							if self:IsValid() then
								self:ShowPropertyInGraphEditor(controlData.name)
							end
						end)
					end
					return util.EVENT_REPLY_HANDLED
				end
			end)
		end
	end
	local hasExpression = (channel ~= nil and channel:GetExpression() ~= nil)
	if hasExpression then
		local icon = el:AddUniqueIcon("gui/pfm/icon_math_expression", {"editor-icon", "editor-property-icon", "editor-property-icon--math-expression"})
		if util.is_valid(icon) then
			icon:SetName("math_expr")
			icon:SetCursor(gui.CURSOR_SHAPE_HAND)
			icon:SetMouseInputEnabled(true)
			icon:SetTooltip(gui.Loc("pfm_math_expression", { channel:GetExpression() }))
			util.remove(icon.__cbEditMathExpression)
			icon.__cbEditMathExpression = icon:AddCallback("OnMouseEvent", function(wrapper, button, state, mods)
				if button == input.MOUSE_BUTTON_LEFT then
					if state == input.STATE_PRESS then
						self:OpenPropertyExpressionWindow(actorData, controlData)
					end
					return util.EVENT_REPLY_HANDLED
				end
			end)
		end
	end

	self:SetConstraintPropertyIconsDirty()
end
function gui.PFMActorEditor:ShowPropertyInGraphEditor(propertyName)
	local timeline = tool.get_filmmaker():GetTimeline()
	if util.is_valid(timeline) == false then
		return
	end
	timeline:SetEditor(gui.PFMTimeline.EDITOR_GRAPH)
	local graphEditor = timeline:GetGraphEditor()
	if util.is_valid(graphEditor) == false then
		return
	end
	local tree = graphEditor:GetPropertyList()
	if util.is_valid(tree) == false then
		return
	end
	tree:DeselectAll()
	local item = tree:GetRoot():GetItemByIdentifier(propertyName)
	if util.is_valid(item) then
		item:Select()
	end
	graphEditor:FitViewToDataRange()
end
