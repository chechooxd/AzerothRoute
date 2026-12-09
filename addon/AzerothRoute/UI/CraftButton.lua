-- The craft button below the guide window (odd/tasks/zygor-rest.md S3a): on a profession guide's craft step
-- (QoL.Craft.Plan), "Craft N: <recipe>" crafts what the step still asks for, as many as the materials in the bags
-- allow; with the profession window closed, "Open <profession> to craft" opens it first (only where the client can;
-- else no button). Disabled with no materials and in combat. With qol.craftButton (on by default); hidden with the
-- guide window. A plain button: nothing secure, nothing done but on the player's click (QoL.Craft.Do).
-- Original AzerothRoute code (GPL-3.0-only).
--
--   CraftButton.Refresh()   now (the events below ask for it on the next frame)
--   CraftButton.Frame()     the button, nil until first shown
--   CraftButton.State()     { shown, enabled, text } as last drawn

local ADDON, ns = ...
local UI, W, QoL, L = ns.UI, ns.Widgets, ns.QoL, ns.L
if not (UI and W and QoL and QoL.Craft) then return end

local Craft = QoL.Craft
local CB = {}
UI.CraftButton = CB

local GAP, HEIGHT = 4, 24
local button
local state = { shown = false, enabled = false, text = nil }
local plan
local fight = false

local function inCombat()
	if fight then return true end
	return InCombatLockdown and InCombatLockdown() and true or false
end

local function onClick()
	if not state.enabled then return end
	Craft.Do()
	CB.Refresh()
end

local function onEnter(self)
	local p = plan
	if not p then return end
	local lines = { string.format(L["The step still asks for %d."], p.needed) }
	if p.makeable then lines[#lines + 1] = string.format(L["Your bags hold materials for %d."], p.makeable) end
	lines[#lines + 1] = L["Crafts them in the profession window, only when you click. Never in combat."]
	W.Tooltip(self, "ANCHOR_BOTTOM", p.name, lines)
end

local function build()
	if button then return button end
	button = W.Button(UIParent, "", onClick, { height = HEIGHT })
	button:SetScript("OnEnter", onEnter)
	button:SetScript("OnLeave", function(self) W.HideTooltip(self) end)
	button:Hide()
	return button
end

local function hide()
	state.shown, state.enabled, state.text = false, false, nil
	plan = nil
	if button then button:Hide() end
end

-- The guide window when the button belongs on it now.
local function host()
	if not ns.Get("qol.craftButton") then return nil end
	if ns.Hidden and ns.Hidden() then return nil end
	local GF = UI.GuideFrame
	local F = GF and GF.frame
	if not (F and F:IsVisible()) then return nil end
	return F
end

function CB.Refresh()
	local F = host()
	local p = F and Craft.Plan()
	if not (p and (p.open or p.canOpen)) then return hide() end
	plan = p
	local text, enabled
	if not p.open then
		text, enabled = string.format(L["Open %s to craft"], p.profession), true
	elseif p.count <= 0 then
		text, enabled = string.format(L["No materials for %s"], p.name), false
	else
		text, enabled = string.format(L["Craft %d: %s"], p.count, p.name), true
	end
	if inCombat() then enabled = false end
	build()
	if button:GetParent() ~= F then button:SetParent(F) end
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", F, "BOTTOMLEFT", 0, -GAP)
	button:SetPoint("TOPRIGHT", F, "BOTTOMRIGHT", 0, -GAP)
	button.Label:SetText(text)
	if enabled then button:Enable() else button:Disable() end
	button:SetAlpha(enabled and 1 or 0.6)
	button:Show()
	state.shown, state.enabled, state.text = true, enabled, text
end

function CB.Frame() return button end
function CB.State() return state end

local refreshSoon = QoL.Coalesce(CB.Refresh)
QoL.OnStep(refreshSoon)
ns.On("GUIDE_SHOWN", refreshSoon)
ns.On("AZEROTHROUTE_HIDDEN", refreshSoon)
ns.On("CRAFT_WINDOW", refreshSoon)
ns.On("SETTING_CHANGED", function(path)
	if type(path) ~= "string" then return end
	if path == "" or path == "qol" or path == "qol.craftButton" then refreshSoon() end
end)
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_UPDATE", "SKILL_LINES_CHANGED" }) do
	ns.RegisterEvent(event, refreshSoon)
end
ns.RegisterEvent("PLAYER_REGEN_DISABLED", function()
	fight = true
	CB.Refresh()
end)
ns.RegisterEvent("PLAYER_REGEN_ENABLED", function()
	fight = false
	CB.Refresh()
end)
-- With the guide window: hooked once it is built.
ns.OnLogin(function()
	local GF = UI.GuideFrame
	local F = GF and GF.frame
	if F and F.HookScript then
		F:HookScript("OnShow", refreshSoon)
		F:HookScript("OnHide", hide)
	end
	refreshSoon()
end)
