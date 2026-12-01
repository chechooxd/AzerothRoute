-- AzerothRoute's colour tab can dock its existing live preview beside the settings.
return {
    {
        file = "AzerothRoute_Options/UI/Looks/Theme.lua",
        find = [=[tab = L["Colour"], section = L["Skin & accent"],
		preview = buildPreview,]=],
        replace = [=[tab = L["Colour"], section = L["Skin & accent"],
		preview = buildPreview, previewBeside = true,]=],
        why = "colour workspace: opt in only the Theme Colour tab",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	if spec.preview then tab.preview = spec.preview end]=],
        replace = [=[	if spec.preview then tab.preview = spec.preview end
	-- Opt in to a fixed preview beside the settings when the column is wide.
	if spec.previewBeside then tab.previewBeside = true end]=],
        why = "colour workspace: register the tab's preview placement",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	local width = win.BodyWidth
	local n = 0
	for _, g in ipairs(groups) do]=],
        replace = [=[	local width = opts and opts.width or win.BodyWidth
	local n = 0
	for _, g in ipairs(groups) do]=],
        why = "colour workspace: accept the width left over for settings cards",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[local function introRoom(view)]=],
        replace = [=[local function introRoom(view, width)]=],
        why = "colour workspace: let the intro use the settings column width",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[	bar:SetWidth(win.BodyWidth)
	bar:Show()
	return INTRO_H + 4]=],
        replace = [=[	bar:SetWidth(width)
	bar:Show()
	return INTRO_H + 4]=],
        why = "colour workspace: keep the intro inside the settings column",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[			local y = 16 + introRoom(view)]=],
        replace = [=[			local previewSide = UI.Preview.SideWidth(t, win.psMainW or (win.BodyWidth + SH.pad * 2))
			local width = win.BodyWidth - previewSide
			local y = 16 + introRoom(view, width)]=],
        why = "colour workspace: reserve the preview width before placing settings",
    },
    {
        file = "AzerothRoute_Options/UI/Options.lua",
        find = [=[			y = layoutSections(view, groups, y)
			return y + 24]=],
        replace = [=[			y = layoutSections(view, groups, y, previewSide > 0 and { width = width } or nil)
			return y + 24]=],
        why = "colour workspace: fit cards and rows beside the preview",
    },
    {
        file = "AzerothRoute_Options/UI/Preview.lua",
        find = [=[function P.Place(win, view, t, width, room, fresh)]=],
        replace = [=[function P.SideWidth(t, width)
	if not (t and t.preview and t.previewBeside) or width < 720 then return 0 end
	return min(460, max(300, floor(width * 0.4)))
end

function P.Place(win, view, t, width, room, fresh)]=],
        why = "colour workspace: centralize the responsive split width",
    },
    {
        file = "AzerothRoute_Options/UI/Preview.lua",
        find = [=[	local maxH = max(1, floor(room * MAX))
	f:SetScale(1)]=],
        replace = [=[	local side = P.SideWidth(t, width)
	if side > 0 then
		width = side
		room = room - (rawget(win, "psTopBar") or 0)
	end
	local maxH = max(1, floor(room * (side > 0 and 1 or MAX)))
	f:SetScale(1)]=],
        why = "colour workspace: fit the same preview into the side column",
    },
    {
        file = "AzerothRoute_Options/UI/Preview.lua",
        find = [=[W.ShellPreview(win, host, P.Snap(host, tonumber(h) or 0))]=],
        replace = [=[W.ShellPreview(win, host, P.Snap(host, tonumber(h) or 0), side)]=],
        why = "colour workspace: dock the live preview band",
    },
    {
        file = "AzerothRoute_Options/UI/Preview.lua",
        find = [=[W.ShellPreview(win, host, P.Snap(host, shown + (text and LINE_ROOM or 0)))]=],
        replace = [=[W.ShellPreview(win, host, P.Snap(host, shown + (text and LINE_ROOM or 0)), side)]=],
        why = "colour workspace: dock registered preview frames consistently",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[		slot:SetPoint("TOPLEFT", f.Content, "TOPLEFT", 0, 0)
		slot:SetPoint("TOPRIGHT", f.Content, "TOPRIGHT", 0, 0)
		slot:SetHeight(max(1, ph))
		slot:SetShown(ph > 0)
		f.Scroll:ClearAllPoints()
		f.Scroll:SetPoint("TOPLEFT", f.Content, "TOPLEFT", 0, -(4 + ph))
		f.Scroll:SetPoint("BOTTOMRIGHT", f.Content, "BOTTOMRIGHT", -4, 4)]=],
        replace = [=[		local side = rawget(f, "psPreviewSide") or 0
		if side > 0 then
			slot:SetPoint("TOPRIGHT", f.Content, "TOPRIGHT", 0, 0)
			slot:SetPoint("BOTTOMRIGHT", f.Content, "BOTTOMRIGHT", 0, 0)
			slot:SetWidth(side)
		else
			slot:SetPoint("TOPLEFT", f.Content, "TOPLEFT", 0, 0)
			slot:SetPoint("TOPRIGHT", f.Content, "TOPRIGHT", 0, 0)
			slot:SetHeight(max(1, ph))
		end
		slot.Rule:SetShown(side == 0)
		slot:SetShown(ph > 0 or side > 0)
		f.Scroll:ClearAllPoints()
		f.Scroll:SetPoint("TOPLEFT", f.Content, "TOPLEFT", 0, -(4 + ph))
		f.Scroll:SetPoint("BOTTOMRIGHT", f.Content, "BOTTOMRIGHT", -4 - side, 4)]=],
        why = "colour workspace: reserve space for the right-hand preview",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[-- with another height (the preview grew), the body re-anchors and keeps the
-- rows the player scrolled to on screen.
function W.ShellPreview(f, host, height)]=],
        replace = [=[-- with another height (the preview grew), the body re-anchors and keeps the
-- rows the player scrolled to on screen. A positive side width instead keeps
-- the preview beside the rows and leaves their full vertical scroll space.
function W.ShellPreview(f, host, height, side)]=],
        why = "colour workspace: add optional side docking to the shell",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	local was = f.psPreviewH or 0
	f.psPreviewH = h]=],
        replace = [=[	local was = f.psPreviewH or 0
	side = host and side or 0
	f.psPreviewSide = side > 0 and side or nil
	f.psPreviewH = side > 0 and 0 or h]=],
        why = "colour workspace: distinguish horizontal and vertical preview insets",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	if h ~= was and old == host then
		local cur = f.Scroll:GetVerticalScroll()
		if cur > 0 then f.Scroll:SetVerticalScroll(max(0, cur + h - was)) end]=],
        replace = [=[	local delta = f.psPreviewH - was
	if delta ~= 0 and old == host then
		local cur = f.Scroll:GetVerticalScroll()
		if cur > 0 then f.Scroll:SetVerticalScroll(max(0, cur + delta)) end]=],
        why = "colour workspace: nearby preview height changes no longer move the settings scroll",
    },
    {
        file = "AzerothRoute/Theme/Widgets.lua",
        find = [=[	f.Body:SetWidth(f.BodyWidth + SHELL.pad * 2)
	W.SetScrollContent(f.Scroll, height, f.psViewH)]=],
        replace = [=[	f.Body:SetWidth(f.BodyWidth + SHELL.pad * 2 - (rawget(f, "psPreviewSide") or 0))
	W.SetScrollContent(f.Scroll, height, f.psViewH)]=],
        why = "colour workspace: keep the scroll child inside its column",
    },
}
