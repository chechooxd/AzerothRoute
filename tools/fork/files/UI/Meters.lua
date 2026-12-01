-- AzerothRoute skinning for Blizzard's built-in Damage Meter (GPL-3.0-only).
-- Opt-in, non-destructive, taint-safe styling for Blizzard_DamageMeter
-- (DamageMeterSessionWindow1..6 and DamageMeterEntry rows) adapting to all
-- 4 active AzerothRoute skins while preserving Blizzard's native controls,
-- Edit Mode positioning, and secret-value combat telemetry.
local _, ns = ...
local Theme, Compat, L = ns.Theme, ns.Compat, ns.L
local UFS = ns.UnitFrameSkin

local floor, max, min = math.floor, math.max, math.min

local MT = {}
ns.Meters = MT

local PREFIX = "meters."

ns.RegisterDefaults("meters", {
	enabled = false,
	bgAlpha = 0.88,
	cleanHeader = true,
	headerRule = true,
	satinBars = true,
	showBorders = true,
	barHeight = 26,
	fontScale = 1.0,
})

MT.SAMPLE_ROWS = {
	{ name = "Arthas", class = "WARRIOR", total = 100, perSec = 0, icon = "Interface\\Icons\\INV_Sword_04" },
	{ name = "Jaina", class = "MAGE", total = 100, perSec = 0, icon = "Interface\\Icons\\Spell_Frost_FrostBolt02" },
	{ name = "Gul'dan", class = "WARLOCK", total = 80, perSec = 0, icon = "Interface\\Icons\\Spell_Shadow_ShadowBolt" },
	{ name = "Sylvanas", class = "HUNTER", total = 80, perSec = 0, icon = "Interface\\Icons\\INV_Weapon_Bow_07" },
	{ name = "Illidan", class = "WARRIOR", total = 70, perSec = 0, icon = "Interface\\Icons\\Ability_Warrior_Rampage" },
}

local function get(key)
	return ns.Get and ns.Get(PREFIX .. key)
end

local function inCombat()
	return InCombatLockdown and InCombatLockdown() and true or false
end

local BAR_GAP = 4

local function safeNum(v)
	if type(v) ~= "number" then return nil end
	if issecretvalue and issecretvalue(v) then return nil end
	return v
end

local function getBarHeight()
	return max(18, min(36, floor((tonumber(get("barHeight")) or 26) + 0.5)))
end

local function media(name)
	if Theme and Theme.Media then
		local m = Theme.Media(name)
		if m then return m end
	end
	return "Interface\\Buttons\\WHITE8x8"
end

local function accentRGB()
	if Theme and Theme.Accent then
		local r, g, b = Theme.Accent()
		if type(r) == "number" then return r, g, b end
	end
	return 0.95, 0.76, 0.30
end

local function themeColor(token, fr, fg, fb, fa)
	if Theme and Theme.Color then
		local r, g, b, a = Theme.Color(token)
		if type(r) == "number" then return r, g, b, a or 1 end
	end
	return fr or 0.1, fg or 0.1, fb or 0.12, fa or 1
end

local function isLightGround()
	local r, g, b = themeColor("bg", 0.04, 0.10, 0.20, 1)
	return (0.299 * r + 0.587 * g + 0.114 * b) > 0.5
end

local function classRGB(classFile)
	if UFS and UFS.Color and type(classFile) == "string" and classFile ~= "" then
		return UFS.Color(classFile)
	end
	if Theme and Theme.ClassColor and type(classFile) == "string" then
		local r, g, b = Theme.ClassColor(classFile)
		if type(r) == "number" then return r, g, b end
	end
	return 0.45, 0.65, 0.85
end

local function setGradient(tex, r1, g1, b1, a1, r2, g2, b2, a2)
	if not tex then return end
	if tex.SetGradient and CreateColor then
		tex:SetGradient("VERTICAL", CreateColor(r2, g2, b2, a2), CreateColor(r1, g1, b1, a1))
	else
		tex:SetVertexColor(r1, g1, b1, a1)
	end
end

local function isTexture(obj)
	if type(obj) ~= "table" or not obj.SetAlpha then return false end
	if obj.GetObjectType then return obj:GetObjectType() == "Texture" end
	return true
end

local function isFontString(obj)
	if type(obj) ~= "table" or not obj.SetFont then return false end
	if obj.GetObjectType then return obj:GetObjectType() == "FontString" end
	return true
end

local function styleFontString(fs, role, scale, tintR, tintG, tintB, outlined)
	if not isFontString(fs) then return end
	local useOutline = outlined ~= false
	if Theme and Theme.Font then Theme.Font(fs, role or "label") end
	if fs.GetFont and fs.SetFont then
		local path, sz = fs:GetFont()
		if path and sz then
			local mult = (scale and scale > 0) and scale or 1
			fs:SetFont(path, max(8, floor(sz * mult + 0.5)), useOutline and "OUTLINE" or "")
		end
	end
	if useOutline then
		if fs.SetShadowOffset then fs:SetShadowOffset(1, -1) end
		if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0.9) end
	else
		if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
		if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 0) end
	end
	if tintR then fs:SetTextColor(tintR, tintG, tintB, 1) end
end

local function walkFontStrings(root, depth, skipSet, fn)
	if type(root) ~= "table" or (skipSet and skipSet[root]) or depth > 2 then return end
	if root.GetRegions then
		local regions = { root:GetRegions() }
		for _, r in ipairs(regions) do
			if isFontString(r) then fn(r) end
		end
	end
	if depth < 2 and root.GetChildren then
		local children = { root:GetChildren() }
		for _, child in ipairs(children) do
			walkFontStrings(child, depth + 1, skipSet, fn)
		end
	end
end

-- Weak-keyed state tables: never write custom fields onto Blizzard frames.
local skinnedWindows = setmetatable({}, { __mode = "k" })
local skinnedEntries = setmetatable({}, { __mode = "k" })
local hookedScrollBoxes = setmetatable({}, { __mode = "k" })
local dimmedTex = setmetatable({}, { __mode = "k" })
local hookedAlpha = setmetatable({}, { __mode = "k" })
local satinBars = setmetatable({}, { __mode = "k" })
local hookedBarTex = setmetatable({}, { __mode = "k" })
local hookedWindowMixins = false
local hookedEntryMixin = false
local pendingRefresh = false
local guardAlpha = false
local guardBarTex = false
local guardBarHeight = false
local anyNativeBarHeight = false

local function saveAndDim(st, tex, hide)
	if not isTexture(tex) then return end
	if hide then
		if st.origAlpha[tex] == nil then
			st.origAlpha[tex] = (tex.GetAlpha and tex:GetAlpha()) or 1
		end
		dimmedTex[tex] = true
		guardAlpha = true
		tex:SetAlpha(0)
		guardAlpha = false
		if hooksecurefunc and not hookedAlpha[tex] and tex.SetAlpha then
			hookedAlpha[tex] = true
			hooksecurefunc(tex, "SetAlpha", function(self, a)
				if not guardAlpha and dimmedTex[self] and a ~= 0 then
					guardAlpha = true
					self:SetAlpha(0)
					guardAlpha = false
				end
			end)
		end
	else
		dimmedTex[tex] = nil
		if st.origAlpha[tex] ~= nil then
			guardAlpha = true
			tex:SetAlpha(st.origAlpha[tex])
			guardAlpha = false
			st.origAlpha[tex] = nil
		end
	end
end

local function restoreAllAlphas(st)
	for tex, alpha in pairs(st.origAlpha) do
		dimmedTex[tex] = nil
		if isTexture(tex) then
			guardAlpha = true
			tex:SetAlpha(alpha)
			guardAlpha = false
		end
		st.origAlpha[tex] = nil
	end
end

local function applyFlatBarTexture(bar)
	if not (bar and bar.SetStatusBarTexture) then return end
	guardBarTex = true
	pcall(bar.SetStatusBarTexture, bar, media("white"))
	local cur = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if cur then
		if cur.SetTexCoord then pcall(cur.SetTexCoord, cur, 0, 1, 0, 1) end
		if cur.SetHorizTile then pcall(cur.SetHorizTile, cur, false) end
		if cur.SetVertTile then pcall(cur.SetVertTile, cur, false) end
	end
	guardBarTex = false
end

local function findStatusBar(entry)
	local direct = rawget(entry, "StatusBar") or rawget(entry, "Bar")
	if type(direct) == "table" and direct.SetStatusBarTexture then return direct end
	if entry.GetChildren then
		local children = { entry:GetChildren() }
		for _, child in ipairs(children) do
			if type(child) == "table" and child.GetObjectType and child:GetObjectType() == "StatusBar" then
				return child
			end
		end
	end
	return nil
end

local function applyWindowBarHeight(win, st, enable)
	if inCombat() then
		pendingRefresh = true
		return st and st.usedNativeBarHeight or false
	end
	local hasNative = type(win.SetBarHeight) == "function"
	local sb = rawget(win, "ScrollBox")
	local view
	if type(sb) == "table" and type(sb.GetView) == "function" then
		local ok, v = pcall(sb.GetView, sb)
		if ok then view = v end
	end

	if enable then
		local targetH = getBarHeight()
		if hasNative then
			if st.origBarHeight == nil then
				local cur
				if type(win.GetBarHeight) == "function" then
					local ok, v = pcall(win.GetBarHeight, win)
					if ok then cur = safeNum(v) end
				end
				if cur == nil then cur = safeNum(rawget(win, "barHeight")) end
				st.origBarHeight = cur or 20
			end
			guardBarHeight = true
			pcall(win.SetBarHeight, win, targetH)
			guardBarHeight = false
			anyNativeBarHeight = true
		elseif type(view) == "table" and type(view.SetElementExtent) == "function" then
			if st.origExtent == nil then
				local cur
				if type(view.GetElementExtent) == "function" then
					local ok, v = pcall(view.GetElementExtent, view)
					if ok then cur = safeNum(v) end
				end
				st.origExtent = cur or 20
			end
			pcall(view.SetElementExtent, view, targetH)
			if type(sb.FullUpdate) == "function" then pcall(sb.FullUpdate, sb, true) end
		end
		if type(win.SetBarSpacing) == "function" then
			if st.origBarSpacing == nil then
				local curSp
				if type(win.GetBarSpacing) == "function" then
					local ok, v = pcall(win.GetBarSpacing, win)
					if ok then curSp = safeNum(v) end
				end
				if curSp == nil then curSp = safeNum(rawget(win, "barSpacing")) end
				st.origBarSpacing = curSp or 2
			end
			guardBarHeight = true
			pcall(win.SetBarSpacing, win, max(BAR_GAP, st.origBarSpacing))
			guardBarHeight = false
		end
		st.usedNativeBarHeight = hasNative
		return hasNative
	end

	if st.origBarHeight ~= nil and hasNative then
		guardBarHeight = true
		pcall(win.SetBarHeight, win, st.origBarHeight)
		guardBarHeight = false
		st.origBarHeight = nil
	end
	if st.origExtent ~= nil and type(view) == "table" and type(view.SetElementExtent) == "function" then
		pcall(view.SetElementExtent, view, st.origExtent)
		st.origExtent = nil
		if type(sb.FullUpdate) == "function" then pcall(sb.FullUpdate, sb, true) end
	end
	if st.origBarSpacing ~= nil and type(win.SetBarSpacing) == "function" then
		guardBarHeight = true
		pcall(win.SetBarSpacing, win, st.origBarSpacing)
		guardBarHeight = false
		st.origBarSpacing = nil
	end
	st.usedNativeBarHeight = nil
	return false
end

local function skinEntry(entry, enable, winHasNativeHeight)
	if type(entry) ~= "table" then return end
	local bar = findStatusBar(entry)
	if not bar then return end

	local icon = rawget(entry, "Icon") or rawget(entry, "SpecIcon")
	local st = skinnedEntries[entry]
	if not enable then
		if st then
			if st.track then st.track:Hide() end
			if st.shade then st.shade:Hide() end
			if st.borderFrame then st.borderFrame:Hide() end
			if st.iconBorder then st.iconBorder:Hide() end
			if st.origAlpha then restoreAllAlphas(st) end
			satinBars[bar] = nil
			if st.origTex ~= nil and bar.SetStatusBarTexture then
				guardBarTex = true
				pcall(bar.SetStatusBarTexture, bar, st.origTex)
				guardBarTex = false
				st.origTex = nil
			end
			if not inCombat() then
				if st.origEntryH and entry.SetHeight then
					pcall(entry.SetHeight, entry, st.origEntryH)
					st.origEntryH = nil
				end
				if st.origIconW and st.origIconH and type(icon) == "table" and icon.SetSize then
					pcall(icon.SetSize, icon, st.origIconW, st.origIconH)
					st.origIconW, st.origIconH = nil, nil
				end
			end
		end
		return
	end

	if not st then
		if inCombat() then
			pendingRefresh = true
			return
		end
		local track = bar:CreateTexture(nil, "BACKGROUND", nil, -1)
		track:SetTexture(media("white"))
		track:SetAllPoints(bar)

		local shade = bar:CreateTexture(nil, "ARTWORK", nil, 1)
		shade:SetTexture(media("white"))
		shade:SetAllPoints(bar)

		local borderFrame = CreateFrame("Frame", nil, bar)
		borderFrame:SetPoint("TOPLEFT", bar, "TOPLEFT", -1, 1)
		borderFrame:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 1, -1)
		if borderFrame.SetFrameLevel and bar.GetFrameLevel then
			borderFrame:SetFrameLevel(bar:GetFrameLevel() + 2)
		end

		local iconBorder
		if type(icon) == "table" and icon.GetPoint then
			iconBorder = CreateFrame("Frame", nil, entry)
			iconBorder:SetPoint("TOPLEFT", icon, "TOPLEFT", -1, 1)
			iconBorder:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 1, -1)
			if iconBorder.SetFrameLevel and entry.GetFrameLevel then
				iconBorder:SetFrameLevel(entry:GetFrameLevel() + 2)
			end
		end

		st = {
			track = track, shade = shade, borderFrame = borderFrame,
			iconBorder = iconBorder, origAlpha = {},
			skip = { [borderFrame] = true },
		}
		if iconBorder then st.skip[iconBorder] = true end
		skinnedEntries[entry] = st
	end

	local ar, ag, ab = accentRGB()
	local br, bgc, bb, ba = themeColor("border", ar, ag, ab, 0.7)
	if (ba or 0) <= 0 then br, bgc, bb = ar, ag, ab end
	local borderAlpha = max(ba or 0.7, 0.65)
	local light = isLightGround()
	local satin = get("satinBars") ~= false
	local showBorders = get("showBorders") ~= false
	local fScale = max(0.75, min(1.5, tonumber(get("fontScale")) or 1.0))

	if entry.GetRegions then
		local regions = { entry:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) and r ~= icon then saveAndDim(st, r, true) end
		end
	end

	-- Hide decorative icon frame layers while leaving the class/spec icon texture and UVs untouched.
	if type(icon) == "table" and not isTexture(icon) and icon.GetRegions then
		local iconMain = rawget(icon, "Icon")
		local regions = { icon:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) and r ~= iconMain then saveAndDim(st, r, true) end
		end
	end

	local bgTex = rawget(bar, "Background")
	if isTexture(bgTex) then saveAndDim(st, bgTex, true) end
	local bgEdge = rawget(bar, "BackgroundEdge")
	if isTexture(bgEdge) then saveAndDim(st, bgEdge, true) end
	local bgRegions = rawget(bar, "BackgroundRegions")
	if type(bgRegions) == "table" then
		for _, r in ipairs(bgRegions) do
			if isTexture(r) then saveAndDim(st, r, true) end
		end
	end

	local curFillTex = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
	if satin then
		if st.origTex == nil and curFillTex then
			local texVal = (curFillTex.GetAtlas and curFillTex:GetAtlas()) or (curFillTex.GetTexture and curFillTex:GetTexture())
			if texVal then st.origTex = texVal end
		end
		satinBars[bar] = true
		applyFlatBarTexture(bar)
		if hooksecurefunc and not hookedBarTex[bar] and bar.SetStatusBarTexture then
			hookedBarTex[bar] = true
			hooksecurefunc(bar, "SetStatusBarTexture", function(self)
				if not guardBarTex and satinBars[self] and get("enabled") and get("satinBars") ~= false then
					applyFlatBarTexture(self)
				end
			end)
		end
		curFillTex = bar.GetStatusBarTexture and bar:GetStatusBarTexture() or curFillTex
		st.shade:Show()
		setGradient(st.shade, 1, 1, 1, 0.16, 0, 0, 0, 0.24)
	else
		satinBars[bar] = nil
		st.shade:Hide()
		if st.origTex ~= nil and bar.SetStatusBarTexture then
			guardBarTex = true
			pcall(bar.SetStatusBarTexture, bar, st.origTex)
			guardBarTex = false
			st.origTex = nil
		end
		curFillTex = bar.GetStatusBarTexture and bar:GetStatusBarTexture() or curFillTex
	end

	if bar.GetRegions then
		local regions = { bar:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) and r ~= curFillTex and r ~= st.track and r ~= st.shade then
				saveAndDim(st, r, true)
			end
		end
	end

	if light then
		st.track:SetVertexColor(0.14, 0.12, 0.10, 0.78)
	else
		local sr, sg, sb = themeColor("shade", 0.03, 0.04, 0.06, 1)
		st.track:SetVertexColor(max(0.02, sr), max(0.02, sg), max(0.03, sb), 0.82)
	end
	st.track:Show()

	if showBorders then
		if Theme and Theme.Border then Theme.Border(st.borderFrame, br, bgc, bb, borderAlpha, nil, 1) end
		st.borderFrame:Show()
		if st.iconBorder then
			if Theme and Theme.Border then Theme.Border(st.iconBorder, br, bgc, bb, borderAlpha, nil, 1) end
			st.iconBorder:Show()
		end
	else
		st.borderFrame:Hide()
		if st.iconBorder then st.iconBorder:Hide() end
	end

	local nameFS = rawget(bar, "Name")
	if nameFS then styleFontString(nameFS, "label", fScale, 1, 1, 1, true) end
	local valFS = rawget(bar, "Value")
	if valFS then styleFontString(valFS, "number", fScale, 1, 1, 1, true) end
	walkFontStrings(entry, 0, st.skip, function(fs)
		if fs ~= nameFS and fs ~= valFS then
			styleFontString(fs, "label", fScale, 1, 1, 1, true)
		end
	end)

	if not winHasNativeHeight and not inCombat() then
		local targetH = getBarHeight()
		if entry.SetHeight then
			if st.origEntryH == nil and entry.GetHeight then
				local ok, h = pcall(entry.GetHeight, entry)
				if ok then st.origEntryH = safeNum(h) end
			end
			pcall(entry.SetHeight, entry, targetH)
		end
		if type(icon) == "table" and icon.SetSize then
			if st.origIconW == nil and icon.GetWidth and icon.GetHeight then
				local okW, w = pcall(icon.GetWidth, icon)
				local okH, h = pcall(icon.GetHeight, icon)
				if okW and okH then
					st.origIconW = safeNum(w)
					st.origIconH = safeNum(h)
				end
			end
			pcall(icon.SetSize, icon, targetH, targetH)
		end
	end
end

local function visitScrollBox(win, enable, winHasNativeHeight)
	local sb = rawget(win, "ScrollBox")
	if type(sb) ~= "table" then return end
	if sb.ForEachFrame then
		pcall(sb.ForEachFrame, sb, function(frame) skinEntry(frame, enable, winHasNativeHeight) end)
	elseif sb.GetChildren then
		local children = { sb:GetChildren() }
		for _, child in ipairs(children) do skinEntry(child, enable, winHasNativeHeight) end
	end
	if enable and not hookedScrollBoxes[sb] and hooksecurefunc and sb.Update then
		hookedScrollBoxes[sb] = true
		hooksecurefunc(sb, "Update", function(self)
			if not get("enabled") then return end
			local wst = skinnedWindows[win]
			local nativeH = wst and wst.usedNativeBarHeight
			if self.ForEachFrame then
				pcall(self.ForEachFrame, self, function(frame) skinEntry(frame, true, nativeH) end)
			end
		end)
	end
end

local function dimRegionContainer(st, container, hide)
	if type(container) ~= "table" then return end
	if isTexture(container) then
		saveAndDim(st, container, hide)
		return
	end
	if container.GetRegions then
		local regions = { container:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) then saveAndDim(st, r, hide) end
		end
	end
end

local function skinHeaderButton(st, btn, iconName, enable, cleanHdr, icR, icG, icB, ar, ag, ab)
	if type(btn) ~= "table" then return end
	local dim = enable and cleanHdr
	for _, key in ipairs({ "Background", "Bg", "Border", "NineSlice", "Arrow", "Icon" }) do
		dimRegionContainer(st, rawget(btn, key), dim)
	end
	if btn.GetRegions then
		local regions = { btn:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) then saveAndDim(st, r, dim) end
		end
	end
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		if type(btn[getter]) == "function" then
			local tex = btn[getter](btn)
			if isTexture(tex) then saveAndDim(st, tex, dim) end
		end
	end

	local overlay = st.btnIcons[btn]
	if iconName then
		if enable and cleanHdr then
			if not overlay and not inCombat() and btn.CreateTexture then
				overlay = btn:CreateTexture(nil, "OVERLAY", nil, 2)
				overlay:SetTexture(media(iconName))
				overlay:SetSize(12, 12)
				local hasText = false
				if btn.GetRegions then
					local regions = { btn:GetRegions() }
					for _, r in ipairs(regions) do
						if isFontString(r) then hasText = true break end
					end
				end
				if hasText then
					overlay:SetPoint("LEFT", btn, "LEFT", 4, 0)
				else
					overlay:SetPoint("CENTER", btn, "CENTER", 0, 0)
				end
				st.btnIcons[btn] = overlay
			end
			if overlay then
				if iconName == "chevron-down" then
					overlay:SetVertexColor(ar, ag, ab, 1)
				else
					overlay:SetVertexColor(icR, icG, icB, 0.92)
				end
				overlay:Show()
			end
		elseif overlay then
			overlay:Hide()
		end
	elseif overlay then
		overlay:Hide()
	end
end

local function skinWindow(win, enable)
	if type(win) ~= "table" then return end
	local st = skinnedWindows[win]

	if not enable then
		if st then
			if st.bd then st.bd:Hide() end
			if st.rule then st.rule:Hide() end
			if st.btnIcons then
				for _, tex in pairs(st.btnIcons) do
					if tex and tex.Hide then tex:Hide() end
				end
			end
			restoreAllAlphas(st)
			applyWindowBarHeight(win, st, false)
		end
		visitScrollBox(win, false, false)
		return
	end

	local alpha = max(0.1, min(1.0, tonumber(get("bgAlpha")) or 0.88))
	local isClassic = Theme and Theme.SkinId and Theme.SkinId() == "classicwow" or false
	local useAlpha = isClassic and min(alpha, 0.72) or alpha
	if not st then
		if inCombat() then
			pendingRefresh = true
			return
		end
		local bd = CreateFrame("Frame", nil, win)
		bd:SetPoint("TOPLEFT", win, "TOPLEFT", -2, 2)
		bd:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 2, -2)
		if bd.SetFrameLevel and win.GetFrameLevel then
			bd:SetFrameLevel(max(1, win:GetFrameLevel() - 1))
		end
		bd.psLight = true
		bd.psBgAlpha = useAlpha
		bd.psEdgeNow = true
		if Theme and Theme.Skin then
			Theme.Skin(bd, "window")
		else
			local bg = bd:CreateTexture(nil, "BACKGROUND", nil, 0)
			bg:SetTexture(media("white"))
			bg:SetAllPoints(bd)
			bd.Bg = bg
		end

		local rule = bd:CreateTexture(nil, "OVERLAY", nil, 1)
		rule:SetTexture(media("white"))
		rule:SetHeight(1)

		st = { bd = bd, rule = rule, origAlpha = {}, btnIcons = {} }
		skinnedWindows[win] = st
	else
		st.bd.psLight = true
		st.bd.psBgAlpha = useAlpha
		st.bd.psEdgeNow = true
		if Theme and Theme.Repaint then Theme.Repaint(st.bd) end
	end

	local ar, ag, ab = accentRGB()
	local tr, tg, tb = themeColor(isClassic and "text" or "title", ar, ag, ab, 1)
	local icR, icG, icB = themeColor("icon", 0.84, 0.82, 0.76, 0.9)
	local light = isLightGround()
	local bdBg = rawget(st.bd, "Bg")
	if type(bdBg) == "table" and bdBg.SetVertexColor and not (Theme and Theme.Skin and st.bd.psSkin) then
		local br, bgc, bb = themeColor("bg", 0.04, 0.10, 0.20, 1)
		bdBg:SetVertexColor(br, bgc, bb, useAlpha)
	end
	st.bd:Show()

	-- Dim Blizzard's default window background & header chrome non-destructively.
	for _, key in ipairs({ "Background", "Bg", "Backdrop", "NineSlice" }) do
		dimRegionContainer(st, rawget(win, key), true)
	end
	if win.GetRegions then
		local regions = { win:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) then saveAndDim(st, r, true) end
		end
	end

	local hdr = rawget(win, "Header") or rawget(win, "HeaderBar") or rawget(win, "TopBar") or rawget(win, "TitleBar")
	local cleanHdr = get("cleanHeader") ~= false
	local stripHdr = cleanHdr and not isClassic
	local showRule = get("headerRule") ~= false
	local fScale = max(0.75, min(1.5, tonumber(get("fontScale")) or 1.0))

	for _, key in ipairs({ "HeaderBar", "HeaderBackground", "TopBar", "TitleBar" }) do
		dimRegionContainer(st, rawget(win, key), stripHdr)
	end

	local sb = rawget(win, "ScrollBox")
	local sbScrollBar = rawget(win, "ScrollBar")
	local resizeBtn = rawget(win, "ResizeButton")
	local skipSet = { [st.bd] = true }
	if sb then skipSet[sb] = true end
	if sbScrollBar then skipSet[sbScrollBar] = true end

	local handledBtns = {}
	local HEADER_BTN_ICONS = {
		{ "DamageMeterTypeDropdown", "chevron-down" },
		{ "SessionDropdown", nil },
		{ "SettingsDropdown", "gear" },
		{ "CloseButton", "close" },
		{ "MinimizeButton", "close" },
		{ "RemoveButton", "close" },
	}
	for _, spec in ipairs(HEADER_BTN_ICONS) do
		local btn = rawget(win, spec[1]) or (type(hdr) == "table" and rawget(hdr, spec[1]))
		if type(btn) == "table" then
			handledBtns[btn] = true
			skinHeaderButton(st, btn, spec[2], true, stripHdr, icR, icG, icB, ar, ag, ab)
		end
	end

	if type(hdr) == "table" then
		for _, key in ipairs({ "Background", "Bg", "Left", "Middle", "Right", "NineSlice", "Border" }) do
			dimRegionContainer(st, rawget(hdr, key), stripHdr)
		end
		if hdr.GetRegions then
			local regions = { hdr:GetRegions() }
			for _, r in ipairs(regions) do
				if isTexture(r) then saveAndDim(st, r, stripHdr) end
			end
		end
		if hdr.GetChildren then
			local children = { hdr:GetChildren() }
			for _, btn in ipairs(children) do
				if type(btn) == "table" and btn ~= st.bd and not handledBtns[btn] then
					for _, key in ipairs({ "Background", "Bg", "Border", "NineSlice", "Left", "Middle", "Right" }) do
						dimRegionContainer(st, rawget(btn, key), stripHdr)
					end
				end
			end
		end
	end

	if win.GetChildren then
		local children = { win:GetChildren() }
		for _, child in ipairs(children) do
			if type(child) == "table" and child ~= st.bd and child ~= sb and child ~= sbScrollBar and child ~= resizeBtn and child ~= hdr and not handledBtns[child] then
				for _, key in ipairs({ "Background", "Bg", "Border", "NineSlice", "Left", "Middle", "Right" }) do
					dimRegionContainer(st, rawget(child, key), stripHdr)
				end
			end
		end
	end

	if type(resizeBtn) == "table" then
		skinHeaderButton(st, resizeBtn, "resize", true, stripHdr, icR, icG, icB, ar, ag, ab)
	end

	walkFontStrings(win, 0, skipSet, function(fs)
		styleFontString(fs, "label", fScale, tr, tg, tb, not light)
	end)
	local sessBtn = rawget(win, "SessionDropdown") or (type(hdr) == "table" and rawget(hdr, "SessionDropdown"))
	if type(sessBtn) == "table" then
		walkFontStrings(sessBtn, 0, nil, function(fs)
			styleFontString(fs, "label", fScale, icR, icG, icB, not light)
		end)
	end

	if showRule then
		st.rule:ClearAllPoints()
		if type(hdr) == "table" then
			st.rule:SetPoint("BOTTOMLEFT", hdr, "BOTTOMLEFT", 2, 0)
			st.rule:SetPoint("BOTTOMRIGHT", hdr, "BOTTOMRIGHT", -2, 0)
		else
			st.rule:SetPoint("TOPLEFT", st.bd, "TOPLEFT", 2, -26)
			st.rule:SetPoint("TOPRIGHT", st.bd, "TOPRIGHT", -2, -26)
		end
		if isClassic then
			st.rule:SetVertexColor(0.79, 0.60, 0.18, 0.85)
		else
			st.rule:SetVertexColor(ar, ag, ab, 0.42)
		end
		st.rule:Show()
	else
		st.rule:Hide()
	end

	local hasNativeH = applyWindowBarHeight(win, st, true)
	visitScrollBox(win, true, hasNativeH)
end

local function collectWindows()
	local out, seen = {}, {}
	local function add(w)
		if type(w) == "table" and not seen[w] then
			seen[w] = true
			out[#out + 1] = w
		end
	end
	for i = 1, 6 do
		add(rawget(_G, "DamageMeterSessionWindow" .. i))
	end
	local dm = rawget(_G, "DamageMeter")
	if type(dm) == "table" then
		local list = rawget(dm, "sessionWindows") or rawget(dm, "SessionWindows")
		if type(list) == "table" then
			for _, w in ipairs(list) do add(w) end
		end
	end
	return out
end

local function installHooks()
	if not hooksecurefunc then return end
	local winMixin = rawget(_G, "DamageMeterSessionWindowMixin")
	if type(winMixin) == "table" and not hookedWindowMixins then
		hookedWindowMixins = true
		for _, method in ipairs({
			"OnLoad", "OnShow", "Refresh", "RefreshLayout", "SetSession",
			"UpdateStyle", "SetStyle", "SetBackgroundAlpha", "UpdateBackgroundAlpha",
			"SetBarHeight", "SetBarSpacing", "UpdateExistingDataProvider",
		}) do
			if type(winMixin[method]) == "function" then
				hooksecurefunc(winMixin, method, function(self)
					if not guardBarHeight and get("enabled") then skinWindow(self, true) end
				end)
			end
		end
		if type(winMixin.InitEntry) == "function" then
			hooksecurefunc(winMixin, "InitEntry", function(win, entry)
				if get("enabled") and type(entry) == "table" then
					local wst = skinnedWindows[win]
					local nativeH = (wst and wst.usedNativeBarHeight) or anyNativeBarHeight
					skinEntry(entry, true, nativeH)
				end
			end)
		end
	end
	local entryMixin = rawget(_G, "DamageMeterEntryMixin")
	if type(entryMixin) == "table" and not hookedEntryMixin then
		hookedEntryMixin = true
		for _, method in ipairs({
			"Init", "Setup", "UpdateStyle", "SetStyle", "Update",
			"Refresh", "SetBarTexture", "UpdateBar", "SetTextSize",
		}) do
			if type(entryMixin[method]) == "function" then
				hooksecurefunc(entryMixin, method, function(self)
					if get("enabled") then skinEntry(self, true, anyNativeBarHeight) end
				end)
			end
		end
	end
end

local function refreshAll()
	pendingRefresh = false
	anyNativeBarHeight = false
	installHooks()
	local enable = get("enabled") and true or false
	for _, win in ipairs(collectWindows()) do
		skinWindow(win, enable)
	end
end

-- Live preview panel for Options (replicates Blizzard's native Damage Meter layout cleanly).
function MT.BuildPreviewPanel(frame)
	local panel = { root = frame, rows = {} }

	local fallbackBg
	local alpha0 = max(0.1, min(1.0, tonumber(get("bgAlpha")) or 0.88))
	frame.psBgAlpha = alpha0
	frame.psEdgeNow = true
	if Theme and Theme.Skin then
		Theme.Skin(frame, "window")
	else
		fallbackBg = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
		fallbackBg:SetTexture(media("white"))
		fallbackBg:SetAllPoints(frame)
		panel.Bg = fallbackBg
	end

	local header = CreateFrame("Frame", nil, frame)
	header:SetHeight(26)
	header:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)

	local hBg = header:CreateTexture(nil, "BACKGROUND", nil, 1)
	hBg:SetTexture(media("white"))
	hBg:SetAllPoints(header)
	panel.HeaderBg = hBg

	local rule = header:CreateTexture(nil, "OVERLAY", nil, 1)
	rule:SetTexture(media("white"))
	rule:SetHeight(1)
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 2, 0)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -2, 0)
	panel.HeaderRule = rule

	local arrow = header:CreateTexture(nil, "ARTWORK")
	arrow:SetTexture(media("chevron-down"))
	arrow:SetSize(12, 12)
	arrow:SetPoint("LEFT", header, "LEFT", 8, 0)
	panel.Arrow = arrow

	local title = header:CreateFontString(nil, "OVERLAY")
	if Theme and Theme.Font then Theme.Font(title, "label") end
	title:SetWordWrap(false)
	title:SetJustifyH("LEFT")
	title:SetPoint("LEFT", arrow, "RIGHT", 6, 0)
	title:SetText(L["Damage Done"])
	panel.Title = title

	local icons = {}
	local prevIcon
	for i, name in ipairs({ "close", "gear", "sliders" }) do
		local ic = header:CreateTexture(nil, "ARTWORK")
		ic:SetTexture(media(name))
		ic:SetSize(12, 12)
		if prevIcon then
			ic:SetPoint("RIGHT", prevIcon, "LEFT", -8, 0)
		else
			ic:SetPoint("RIGHT", header, "RIGHT", -8, 0)
		end
		icons[i] = ic
		prevIcon = ic
	end
	title:SetPoint("RIGHT", prevIcon, "LEFT", -8, 0)
	panel.HeaderIcons = icons

	local body = CreateFrame("Frame", nil, frame)
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 6, -4)
	body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 6)

	for i, sample in ipairs(MT.SAMPLE_ROWS) do
		local row = CreateFrame("Frame", nil, body)
		row:SetHeight(22)
		row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -((i - 1) * 25))
		row:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -((i - 1) * 25))

		local iconBox = CreateFrame("Frame", nil, row)
		iconBox:SetSize(22, 22)
		iconBox:SetPoint("LEFT", row, "LEFT", 0, 0)
		local ic = iconBox:CreateTexture(nil, "ARTWORK")
		ic:SetAllPoints(iconBox)
		ic:SetTexture(sample.icon)
		ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)

		local barBox = CreateFrame("Frame", nil, row)
		barBox:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", 3, 0)
		barBox:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)

		local track = barBox:CreateTexture(nil, "BACKGROUND", nil, 0)
		track:SetTexture(media("white"))
		track:SetAllPoints(barBox)

		local bar = CreateFrame("StatusBar", nil, barBox)
		bar:SetAllPoints(barBox)
		if bar.SetStatusBarTexture then bar:SetStatusBarTexture(media("white")) end
		bar:SetMinMaxValues(0, 100)
		bar:SetValue(sample.total)

		local shade = bar:CreateTexture(nil, "ARTWORK", nil, 1)
		shade:SetTexture(media("white"))
		shade:SetAllPoints(bar)

		local over = CreateFrame("Frame", nil, barBox)
		if over.SetFrameLevel then over:SetFrameLevel(barBox:GetFrameLevel() + 4) end
		over:SetAllPoints(bar)

		local nameFS = over:CreateFontString(nil, "OVERLAY")
		if Theme and Theme.Font then Theme.Font(nameFS, "label") end
		nameFS:SetWordWrap(false)
		nameFS:SetJustifyH("LEFT")
		nameFS:SetPoint("LEFT", over, "LEFT", 6, 0)
		nameFS:SetText(i .. ". " .. sample.name)

		local valFS = over:CreateFontString(nil, "OVERLAY")
		if Theme and Theme.Font then Theme.Font(valFS, "number") end
		valFS:SetWordWrap(false)
		valFS:SetJustifyH("RIGHT")
		valFS:SetPoint("RIGHT", over, "RIGHT", -6, 0)
		valFS:SetText(string.format("%d (%d)", sample.total, sample.perSec))
		nameFS:SetPoint("RIGHT", valFS, "LEFT", -6, 0)

		row.IconBox = iconBox
		row.BarBox = barBox
		row.Track = track
		row.Bar = bar
		row.Shade = shade
		row.NameText = nameFS
		row.ValueText = valFS
		row.class = sample.class
		panel.rows[i] = row
	end

	panel.Paint = function()
		local alpha = max(0.1, min(1.0, tonumber(get("bgAlpha")) or 0.88))
		local ar, ag, ab = accentRGB()
		local tr, tg, tb = themeColor("title", ar, ag, ab, 1)
		local icR, icG, icB = themeColor("icon", 0.84, 0.82, 0.76, 0.9)
		local dr, dg, db, da = themeColor("divider", ar, ag, ab, 0.55)
		local br, bgc, bb, ba = themeColor("border", ar, ag, ab, 0.7)
		if (ba or 0) <= 0 then br, bgc, bb = ar, ag, ab end
		local borderAlpha = max(ba or 0.7, 0.65)
		local light = isLightGround()
		local cleanHdr = get("cleanHeader") ~= false
		local showRule = get("headerRule") ~= false
		local satin = get("satinBars") ~= false
		local showBorders = get("showBorders") ~= false
		local fScale = max(0.75, min(1.5, tonumber(get("fontScale")) or 1.0))

		frame.psBgAlpha = alpha
		frame.psEdgeNow = true
		if Theme and Theme.Repaint then Theme.Repaint(frame) end
		if fallbackBg then
			local bgr, bgg, bgb = themeColor("bg", 0.04, 0.10, 0.20, 1)
			fallbackBg:SetVertexColor(bgr, bgg, bgb, alpha)
			if Theme and Theme.Border then Theme.Border(frame, br, bgc, bb, 0.82, nil, 1) end
		end

		if cleanHdr then
			hBg:SetVertexColor(0.03, 0.04, 0.06, 0)
		else
			local pr, pg, pb = themeColor("panelAlt", 0.24, 0.18, 0.05, 0.55)
			hBg:SetVertexColor(pr, pg, pb, 0.55)
		end

		rule:SetVertexColor(dr, dg, db, max(da or 0.55, 0.45))
		rule:SetShown(showRule)
		arrow:SetVertexColor(ar, ag, ab, 1)
		styleFontString(title, "label", fScale, tr, tg, tb, not light)
		for _, ic in ipairs(icons) do ic:SetVertexColor(icR, icG, icB, 0.92) end

		local sr, sg, sb = themeColor("shade", 0.03, 0.04, 0.06, 1)
		local barH = getBarHeight()
		local step = barH + BAR_GAP
		panel.barHeight = barH
		panel.rowStep = step
		for i, row in ipairs(panel.rows) do
			row:SetHeight(barH)
			row:ClearAllPoints()
			row:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -((i - 1) * step))
			row:SetPoint("TOPRIGHT", body, "TOPRIGHT", 0, -((i - 1) * step))
			row.IconBox:SetSize(barH, barH)
			if light then
				row.Track:SetVertexColor(0.14, 0.12, 0.10, 0.78)
			else
				row.Track:SetVertexColor(max(0.02, sr), max(0.02, sg), max(0.03, sb), 0.82)
			end
			local r, g, b = classRGB(row.class)
			row.Bar:SetStatusBarColor(r, g, b, 1)
			row.Shade:SetShown(satin)
			if satin then setGradient(row.Shade, 1, 1, 1, 0.16, 0, 0, 0, 0.24) end
			if showBorders then
				if Theme and Theme.Border then
					Theme.Border(row.BarBox, br, bgc, bb, borderAlpha, nil, 1)
					Theme.Border(row.IconBox, br, bgc, bb, borderAlpha, nil, 1)
				end
			elseif Theme and Theme.Border then
				Theme.Border(row.BarBox, 0, 0, 0, 0, nil, 1)
				Theme.Border(row.IconBox, 0, 0, 0, 0, nil, 1)
			end
			styleFontString(row.NameText, "label", fScale, 1, 1, 1, true)
			styleFontString(row.ValueText, "number", fScale, 1, 1, 1, true)
		end
	end

	panel.Paint()
	return panel
end

local events = CreateFrame("Frame")
for _, ev in ipairs({
	"ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED",
	"DAMAGE_METER_CURRENT_SESSION_UPDATED", "DAMAGE_METER_COMBAT_SESSION_UPDATED", "DAMAGE_METER_RESET",
}) do
	pcall(events.RegisterEvent, events, ev)
end

events:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 ~= "Blizzard_DamageMeter" then return end
	if event == "PLAYER_REGEN_ENABLED" and not pendingRefresh then return end
	if get("enabled") or pendingRefresh then
		refreshAll()
	end
end)

local registry = rawget(_G, "EventRegistry")
if registry and registry.RegisterCallback then
	registry:RegisterCallback("EditMode.Exit", function()
		if get("enabled") then refreshAll() end
	end, MT)
end

if Theme and Theme.OnChanged then
	Theme.OnChanged(function()
		if get("enabled") then refreshAll() end
	end)
end

if ns.On then
	ns.On("SETTING_CHANGED", function(path)
		if type(path) ~= "string" then return end
		if path == "" or path == "meters" or path:match("^meters%.") then
			refreshAll()
		end
	end)
end

MT._refresh = refreshAll
MT._skinnedWindows = skinnedWindows
MT._skinnedEntries = skinnedEntries
