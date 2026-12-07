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

-- Classic is the game's own UI (Theme.NativeUI): the module stands down, its toggle kept.
local function get(key)
	if key == "enabled" and Theme and Theme.NativeUI and Theme.NativeUI() then return false end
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

local function safeIndex(obj, key)
	local ok, val = pcall(function() return obj[key] end)
	if ok then return val end
	return nil
end

local function isMouseOver(button)
	if type(button) ~= "table" or type(button.IsMouseOver) ~= "function" then return false end
	local over = button:IsMouseOver()
	-- Blizzard can return a secret boolean here; only a readable true keeps the highlight.
	if issecretvalue and issecretvalue(over) then return false end
	return over == true
end

local function isTexture(obj)
	if type(obj) ~= "table" then return false end
	local getType = safeIndex(obj, "GetObjectType")
	if type(getType) == "function" then
		local ok, ot = pcall(getType, obj)
		return ok and ot == "Texture"
	end
	return type(safeIndex(obj, "SetAlpha")) == "function"
end

local function isFontString(obj)
	if type(obj) ~= "table" then return false end
	local getType = safeIndex(obj, "GetObjectType")
	if type(getType) == "function" then
		local ok, ot = pcall(getType, obj)
		return ok and ot == "FontString"
	end
	return type(safeIndex(obj, "SetFont")) == "function"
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
local skinnedMenus = setmetatable({}, { __mode = "k" })
local hookedScrollBoxes = setmetatable({}, { __mode = "k" })
local pendingScrollBoxPass = setmetatable({}, { __mode = "k" })
local hookedCollapseTargets = setmetatable({}, { __mode = "k" })
local hookedEntrySize = setmetatable({}, { __mode = "k" })
local hookedFillTex = setmetatable({}, { __mode = "k" })
local hookedMenuItems = setmetatable({}, { __mode = "k" })
local hookedDropdowns = setmetatable({}, { __mode = "k" })
local dimmedTex = setmetatable({}, { __mode = "k" })
local hookedAlpha = setmetatable({}, { __mode = "k" })
local satinBars = setmetatable({}, { __mode = "k" })
local hookedBarTex = setmetatable({}, { __mode = "k" })
local hookedWindowMixins = false
local hookedEntryMixin = false
local hookedMenuManager = false
local pendingRefresh = false
local guardAlpha = false
local guardBarTex = false
local guardEntrySize = false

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

local function applyEntrySizing(entry, bar, icon)
	if inCombat() then
		pendingRefresh = true
		return
	end
	local st = skinnedEntries[entry]
	if not st then return end
	local targetH = getBarHeight()
	guardEntrySize = true
	if entry.SetHeight then
		if st.origEntryH == nil and entry.GetHeight then
			local ok, h = pcall(entry.GetHeight, entry)
			if ok then st.origEntryH = safeNum(h) end
		end
		pcall(entry.SetHeight, entry, targetH)
	end
	-- Never read bar:GetHeight() (secret number in Midnight 12.1.5); apply pure C-side height only.
	if bar and bar.SetHeight then
		pcall(bar.SetHeight, bar, targetH)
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
	guardEntrySize = false
end

local function hookEntrySizeReset(entry, bar, icon)
	if not hooksecurefunc then return end
	local function hookObj(obj)
		if type(obj) ~= "table" or hookedEntrySize[obj] then return end
		hookedEntrySize[obj] = true
		for _, fnName in ipairs({ "SetHeight", "SetSize" }) do
			if type(obj[fnName]) == "function" then
				hooksecurefunc(obj, fnName, function()
					if not guardEntrySize and get("enabled") and skinnedEntries[entry] then
						applyEntrySizing(entry, bar, icon)
					end
				end)
			end
		end
	end
	hookObj(entry)
	hookObj(bar)
end

local function skinEntry(entry, enable)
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
				guardEntrySize = true
				if st.origEntryH then
					if entry.SetHeight then pcall(entry.SetHeight, entry, st.origEntryH) end
					if bar.SetHeight then pcall(bar.SetHeight, bar, st.origEntryH) end
					st.origEntryH = nil
				end
				if st.origIconW and st.origIconH and type(icon) == "table" and icon.SetSize then
					pcall(icon.SetSize, icon, st.origIconW, st.origIconH)
					st.origIconW, st.origIconH = nil, nil
				end
				guardEntrySize = false
				if st.origAnchor and entry.ClearAllPoints and entry.SetPoint then
					local a = st.origAnchor
					pcall(entry.ClearAllPoints, entry)
					pcall(entry.SetPoint, entry, a[1], a[2], a[3], a[4], a[5])
					st.origAnchor = nil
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
		if hooksecurefunc and type(curFillTex) == "table" and not hookedFillTex[curFillTex] then
			hookedFillTex[curFillTex] = true
			for _, fnName in ipairs({ "SetAtlas", "SetTexture" }) do
				if type(curFillTex[fnName]) == "function" then
					hooksecurefunc(curFillTex, fnName, function()
						if not guardBarTex and satinBars[bar] and get("enabled") and get("satinBars") ~= false then
							applyFlatBarTexture(bar)
						end
					end)
				end
			end
		end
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

	hookEntrySizeReset(entry, bar, icon)
	applyEntrySizing(entry, bar, icon)
end

local function applyRowLayout(entries, enable)
	if not enable then return end
	if inCombat() then
		pendingRefresh = true
		return
	end
	local prevEntry
	for _, entry in ipairs(entries) do
		if type(entry) == "table" and (entry.IsShown == nil or entry:IsShown()) then
			if not prevEntry then
				prevEntry = entry
			elseif entry ~= prevEntry then
				local p1 = prevEntry.GetParent and prevEntry:GetParent()
				local p2 = entry.GetParent and entry:GetParent()
				if p1 == p2 then
					local st = skinnedEntries[entry]
					if st and st.origAnchor == nil and entry.GetPoint then
						local ok, p, rel, rp, x, y = pcall(entry.GetPoint, entry, 1)
						if ok and p and rel and safeNum(x) and safeNum(y) then
							st.origAnchor = { p, rel, rp, x, y }
						end
					end
					if entry.ClearAllPoints and entry.SetPoint then
						pcall(entry.ClearAllPoints, entry)
						pcall(entry.SetPoint, entry, "TOPLEFT", prevEntry, "BOTTOMLEFT", 0, -BAR_GAP)
						pcall(entry.SetPoint, entry, "TOPRIGHT", prevEntry, "BOTTOMRIGHT", 0, -BAR_GAP)
					end
					prevEntry = entry
				end
			end
		end
	end
end

local function reskinScrollBox(sb)
	if type(sb) ~= "table" then return end
	local subFrames = {}
	if sb.ForEachFrame then
		pcall(sb.ForEachFrame, sb, function(frame)
			subFrames[#subFrames + 1] = frame
			skinEntry(frame, true)
		end)
	elseif sb.GetChildren then
		for _, child in ipairs({ sb:GetChildren() }) do
			subFrames[#subFrames + 1] = child
			skinEntry(child, true)
		end
	end
	applyRowLayout(subFrames, true)
end

local function visitScrollBox(win, enable)
	local sb = rawget(win, "ScrollBox")
	if type(sb) ~= "table" then return end
	local frames = {}
	if sb.ForEachFrame then
		pcall(sb.ForEachFrame, sb, function(frame)
			frames[#frames + 1] = frame
			skinEntry(frame, enable)
		end)
	elseif sb.GetChildren then
		local children = { sb:GetChildren() }
		for _, child in ipairs(children) do
			frames[#frames + 1] = child
			skinEntry(child, enable)
		end
	end
	applyRowLayout(frames, enable)
	if enable and not hookedScrollBoxes[sb] and hooksecurefunc then
		hookedScrollBoxes[sb] = true
		for _, fnName in ipairs({ "Update", "Layout", "FullUpdate", "SetDataProvider" }) do
			if type(sb[fnName]) == "function" then
				hooksecurefunc(sb, fnName, function(self)
					if not get("enabled") then return end
					reskinScrollBox(self)
					local C_Timer = rawget(_G, "C_Timer")
					if type(C_Timer) == "table" and type(C_Timer.After) == "function" and not pendingScrollBoxPass[self] then
						pendingScrollBoxPass[self] = true
						C_Timer.After(0, function()
							pendingScrollBoxPass[self] = nil
							if get("enabled") then reskinScrollBox(self) end
						end)
					end
				end)
			end
		end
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

local function paintMinimizeIcon(overlay, minimized, icR, icG, icB, ar, ag, ab)
	if not overlay then return end
	if minimized then
		overlay:SetTexture(media("plus"))
		overlay:SetSize(11, 11)
		overlay:SetVertexColor(ar, ag, ab, 1)
	else
		overlay:SetTexture(media("white"))
		overlay:SetSize(10, 2)
		overlay:SetVertexColor(icR, icG, icB, 0.92)
	end
end

local function skinHeaderButton(st, btn, iconName, enable, cleanHdr, icR, icG, icB, ar, ag, ab)
	if type(btn) ~= "table" then return end
	st.btnIcons = st.btnIcons or {}
	st.btnHovers = st.btnHovers or {}
	local overlay = st.btnIcons[btn]
	local hoverBg = st.btnHovers[btn]
	local skipTex = {}
	if overlay then skipTex[overlay] = true end
	if hoverBg then skipTex[hoverBg] = true end

	local dim = enable and cleanHdr
	for _, key in ipairs({ "Background", "Bg", "Border", "NineSlice", "Arrow", "Icon" }) do
		local val = rawget(btn, key)
		if not skipTex[val] then
			dimRegionContainer(st, val, dim)
		end
	end
	if btn.GetRegions then
		local regions = { btn:GetRegions() }
		for _, r in ipairs(regions) do
			if isTexture(r) and not skipTex[r] then saveAndDim(st, r, dim) end
		end
	end
	for _, getter in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }) do
		if type(btn[getter]) == "function" then
			local tex = btn[getter](btn)
			if isTexture(tex) and not skipTex[tex] then saveAndDim(st, tex, dim) end
		end
	end

	if enable and cleanHdr and not hoverBg and not inCombat() and btn.CreateTexture then
		hoverBg = btn:CreateTexture(nil, "BACKGROUND", nil, 0)
		hoverBg:SetTexture(media("white"))
		hoverBg:SetAllPoints(btn)
		hoverBg:Hide()
		st.btnHovers[btn] = hoverBg
		if type(btn.HookScript) == "function" then
			local function clearHover()
				if st.btnHovers and st.btnHovers[btn] then
					st.btnHovers[btn]:Hide()
				end
			end
			pcall(btn.HookScript, btn, "OnEnter", function()
				if get("enabled") and st.stripHdr and st.btnHovers and st.btnHovers[btn] then
					local hr, hg, hb = accentRGB()
					st.btnHovers[btn]:SetVertexColor(hr, hg, hb, 0.18)
					st.btnHovers[btn]:Show()
				end
			end)
			pcall(btn.HookScript, btn, "OnLeave", clearHover)
			pcall(btn.HookScript, btn, "OnMouseDown", clearHover)
			pcall(btn.HookScript, btn, "OnClick", clearHover)
			pcall(btn.HookScript, btn, "OnHide", clearHover)
		end
	elseif hoverBg and not (enable and cleanHdr and isMouseOver(btn)) then
		hoverBg:Hide()
	end

	if iconName then
		if enable and cleanHdr then
			if not overlay and not inCombat() and btn.CreateTexture then
				overlay = btn:CreateTexture(nil, "OVERLAY", nil, 2)
				if iconName == "minimize" then
					paintMinimizeIcon(overlay, st.minimized, icR, icG, icB, ar, ag, ab)
				else
					overlay:SetTexture(media(iconName))
					overlay:SetSize(12, 12)
				end
				local hasText = false
				if btn.GetRegions then
					local regions = { btn:GetRegions() }
					for _, r in ipairs(regions) do
						if isFontString(r) then hasText = true break end
					end
				end
				if hasText and iconName ~= "minimize" then
					overlay:SetPoint("LEFT", btn, "LEFT", 4, 0)
				else
					overlay:SetPoint("CENTER", btn, "CENTER", 0, 0)
				end
				st.btnIcons[btn] = overlay
			end
			if overlay then
				if iconName == "minimize" then
					paintMinimizeIcon(overlay, st.minimized, icR, icG, icB, ar, ag, ab)
				elseif iconName == "chevron-down" then
					overlay:SetTexture(media(iconName))
					overlay:SetSize(12, 12)
					overlay:SetVertexColor(ar, ag, ab, 1)
				else
					overlay:SetTexture(media(iconName))
					overlay:SetSize(12, 12)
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

local function isWindowMinimized(win)
	if type(win) ~= "table" then return false end
	if type(win.IsMinimized) == "function" then
		local ok, v = pcall(win.IsMinimized, win)
		if ok and v then return true end
	end
	if type(win.IsCollapsed) == "function" then
		local ok, v = pcall(win.IsCollapsed, win)
		if ok and v then return true end
	end
	if rawget(win, "isMinimized") == true or rawget(win, "minimized") == true
		or rawget(win, "isCollapsed") == true or rawget(win, "collapsed") == true then
		return true
	end
	local sb = rawget(win, "ScrollBox")
	if type(sb) == "table" and sb.IsShown and not sb:IsShown() then
		return true
	end
	local bg = rawget(win, "Background")
	if type(bg) == "table" and bg.IsShown and not bg:IsShown() then
		return true
	end
	return false
end

local function layoutWindowBackdrop(win, st, hdr, showRule, isClassic, ar, ag, ab, resizeBtn, stripHdr)
	if not (st and st.bd) then return end
	local minimized = isWindowMinimized(win)
	local prevMinimized = st.minimized
	st.minimized = minimized

	st.bd:ClearAllPoints()
	if minimized then
		if type(hdr) == "table" then
			st.bd:SetPoint("LEFT", win, "LEFT", -2, 0)
			st.bd:SetPoint("RIGHT", win, "RIGHT", 2, 0)
			st.bd:SetPoint("TOP", win, "TOP", 0, 2)
			st.bd:SetPoint("BOTTOM", hdr, "BOTTOM", 0, -2)
		else
			st.bd:SetPoint("TOPLEFT", win, "TOPLEFT", -2, 2)
			st.bd:SetPoint("TOPRIGHT", win, "TOPRIGHT", 2, 2)
			if st.bd.SetHeight then st.bd:SetHeight(30) end
		end
		if st.rule then st.rule:Hide() end
	else
		st.bd:SetPoint("TOPLEFT", win, "TOPLEFT", -2, 2)
		st.bd:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", 2, -2)
		if showRule and st.rule then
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
		elseif st.rule then
			st.rule:Hide()
		end
	end

	if type(resizeBtn) == "table" and st.btnIcons and st.btnIcons[resizeBtn] then
		if minimized or not stripHdr then
			st.btnIcons[resizeBtn]:Hide()
		else
			st.btnIcons[resizeBtn]:Show()
		end
	end
	if st.minimizeBtn and st.btnIcons and st.btnIcons[st.minimizeBtn] and stripHdr then
		local icR, icG, icB = themeColor("icon", 0.84, 0.82, 0.76, 0.9)
		paintMinimizeIcon(st.btnIcons[st.minimizeBtn], minimized, icR, icG, icB, ar, ag, ab)
	end

	if prevMinimized ~= nil and prevMinimized ~= minimized then
		st.bd.psEdgeNow = true
		if Theme and Theme.Repaint then Theme.Repaint(st.bd) end
	end
end

local function syncWindowCollapsedState(win)
	local st = skinnedWindows[win]
	if not (st and get("enabled")) then return end
	local hdr = rawget(win, "Header") or rawget(win, "HeaderBar") or rawget(win, "TopBar") or rawget(win, "TitleBar")
	local resizeBtn = rawget(win, "ResizeButton")
	local isClassic = Theme and Theme.SkinId and Theme.SkinId() == "classicwow" or false
	local cleanHdr = get("cleanHeader") ~= false
	local stripHdr = cleanHdr and not isClassic
	local showRule = get("headerRule") ~= false
	local ar, ag, ab = accentRGB()
	layoutWindowBackdrop(win, st, hdr, showRule, isClassic, ar, ag, ab, resizeBtn, stripHdr)
end

local function hookCollapseSignals(win, hdr)
	local function hookTarget(target)
		if type(target) ~= "table" or hookedCollapseTargets[target] then return end
		hookedCollapseTargets[target] = true
		if type(target.HookScript) == "function" then
			pcall(target.HookScript, target, "OnHide", function() syncWindowCollapsedState(win) end)
			pcall(target.HookScript, target, "OnShow", function() syncWindowCollapsedState(win) end)
		end
		if hooksecurefunc then
			for _, fnName in ipairs({ "Hide", "Show", "SetShown" }) do
				if type(target[fnName]) == "function" then
					hooksecurefunc(target, fnName, function()
						syncWindowCollapsedState(win)
					end)
				end
			end
		end
	end
	hookTarget(rawget(win, "ScrollBox"))
	hookTarget(rawget(win, "Background"))
	for _, key in ipairs({ "MinimizeButton", "CollapseButton", "ExpandButton", "ToggleButton", "CloseButton" }) do
		local btn = rawget(win, key) or (type(hdr) == "table" and rawget(hdr, key))
		if type(btn) == "table" and not hookedCollapseTargets[btn] then
			hookedCollapseTargets[btn] = true
			if type(btn.HookScript) == "function" then
				pcall(btn.HookScript, btn, "OnClick", function()
					syncWindowCollapsedState(win)
				end)
			end
		end
	end
end

local isDamageMeterOwner
local skinMenuFrame
local syncOpenMenus

isDamageMeterOwner = function(owner)
	local cur = owner
	for _ = 1, 8 do
		if type(cur) ~= "table" then return false end
		if skinnedWindows[cur] then return true end
		local mst = skinnedMenus[cur]
		if mst and mst.active then return true end
		if type(cur.GetName) == "function" then
			local ok, name = pcall(cur.GetName, cur)
			if ok and type(name) == "string" and name:match("^DamageMeter") then
				return true
			end
		end
		cur = cur.GetParent and cur:GetParent() or nil
	end
	return false
end

local function isMenuChildFrame(child, skipBd)
	if type(child) ~= "table" or child == skipBd then return false end
	return rawget(child, "NineSlice") ~= nil or rawget(child, "Background") ~= nil or rawget(child, "Bg") ~= nil
end

local function styleMenuFontStrings(node, depth, st, light, tr, tg, tb, dr, dg, db, ar, ag, ab)
	if type(node) ~= "table" or node == st.bd or depth > 4 then return end
	if depth > 0 and isMenuChildFrame(node, st.bd) then return end
	local getRegions = safeIndex(node, "GetRegions")
	if type(getRegions) == "function" then
		local okR, regions = pcall(function() return { getRegions(node) } end)
		if okR and type(regions) == "table" then
			for _, r in ipairs(regions) do
				if isFontString(r) then
					local alreadyStyled = st.origTextColor[r] ~= nil
					if not alreadyStyled then
						local getTC = safeIndex(r, "GetTextColor")
						if type(getTC) == "function" then
							local okTC, cr, cg, cb, ca = pcall(getTC, r)
							if okTC and type(cr) == "number" then
								st.origTextColor[r] = { cr, cg, cb, ca or 1 }
							end
						end
						local c0 = st.origTextColor[r]
						local isDisabled = c0 and c0[1] <= 0.62 and c0[2] <= 0.62 and c0[3] <= 0.62
						local isGold = c0 and c0[1] >= 0.90 and c0[2] >= 0.70 and c0[3] <= 0.30
						local setTC = safeIndex(r, "SetTextColor")
						if type(setTC) == "function" then
							if isDisabled then
								pcall(setTC, r, dr, dg, db, 1)
							elseif isGold and ar then
								pcall(setTC, r, ar, ag, ab, 1)
							else
								pcall(setTC, r, tr, tg, tb, 1)
							end
						end
					end
					local setSO = safeIndex(r, "SetShadowOffset")
					local setSC = safeIndex(r, "SetShadowColor")
					if light then
						if type(setSO) == "function" then pcall(setSO, r, 0, 0) end
						if type(setSC) == "function" then pcall(setSC, r, 0, 0, 0, 0) end
					else
						if type(setSO) == "function" then pcall(setSO, r, 1, -1) end
						if type(setSC) == "function" then pcall(setSC, r, 0, 0, 0, 0.9) end
					end
				end
			end
		end
	end
	if depth < 4 then
		local getChildren = safeIndex(node, "GetChildren")
		if type(getChildren) == "function" then
			local okC, children = pcall(function() return { getChildren(node) } end)
			if okC and type(children) == "table" then
				for _, child in ipairs(children) do
					styleMenuFontStrings(child, depth + 1, st, light, tr, tg, tb, dr, dg, db, ar, ag, ab)
				end
			end
		end
	end
end

local function restoreMenu(menu, st)
	if not st then return end
	st.active = false
	if st.bd then st.bd:Hide() end
	restoreAllAlphas(st)
	if st.origTextColor then
		for fs, col in pairs(st.origTextColor) do
			if isFontString(fs) then
				local setTC = safeIndex(fs, "SetTextColor")
				if type(setTC) == "function" then
					pcall(setTC, fs, col[1], col[2], col[3], col[4])
				end
			end
			st.origTextColor[fs] = nil
		end
	end
	for _, wst in pairs(skinnedWindows) do
		if wst.btnHovers then
			for b, tex in pairs(wst.btnHovers) do
				if tex and tex.Hide and not isMouseOver(b) then
					tex:Hide()
				end
			end
		end
	end
	if type(menu) == "table" then
		local getChildren = safeIndex(menu, "GetChildren")
		if type(getChildren) == "function" then
			local okC, children = pcall(function() return { getChildren(menu) } end)
			if okC and type(children) == "table" then
				for _, child in ipairs(children) do
					local cst = skinnedMenus[child]
					if cst and cst.active then
						skinMenuFrame(child, false)
					end
				end
			end
		end
	end
end

skinMenuFrame = function(menu, enable, depth)
	if type(menu) ~= "table" or (depth or 0) > 4 then return end
	local st = skinnedMenus[menu]
	if not enable then
		restoreMenu(menu, st)
		return
	end

	if not st then
		if inCombat() then
			pendingRefresh = true
			return
		end
		local bd = CreateFrame("Frame", nil, menu)
		bd:SetPoint("TOPLEFT", menu, "TOPLEFT", 0, 0)
		bd:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", 0, 0)
		if bd.SetFrameLevel and menu.GetFrameLevel then
			bd:SetFrameLevel(max(0, menu:GetFrameLevel() - 1))
		end
		bd.psMenu = true
		bd.psEdgeNow = true
		if Theme and Theme.Skin then
			Theme.Skin(bd, "panel")
		else
			local bg = bd:CreateTexture(nil, "BACKGROUND", nil, 0)
			bg:SetTexture(media("white"))
			bg:SetAllPoints(bd)
			bd.Bg = bg
		end
		st = { bd = bd, origAlpha = {}, origTextColor = {}, active = true }
		skinnedMenus[menu] = st
		if type(menu.HookScript) == "function" then
			pcall(menu.HookScript, menu, "OnHide", function()
				restoreMenu(menu, st)
			end)
		end
	else
		st.active = true
		st.bd.psMenu = true
		st.bd.psEdgeNow = true
		if st.bd.SetFrameLevel and menu.GetFrameLevel then
			st.bd:SetFrameLevel(max(0, menu:GetFrameLevel() - 1))
		end
		if Theme and Theme.Repaint then Theme.Repaint(st.bd) end
	end

	local bdBg = rawget(st.bd, "Bg")
	if type(bdBg) == "table" and bdBg.SetVertexColor and not (Theme and Theme.Skin and st.bd.psSkin) then
		local mr, mg, mb, ma = themeColor("menuBg", 0.06, 0.08, 0.14, 0.97)
		bdBg:SetVertexColor(mr, mg, mb, ma)
	end
	st.bd:Show()

	for _, key in ipairs({ "Background", "Bg", "Backdrop", "NineSlice", "Border" }) do
		dimRegionContainer(st, rawget(menu, key), true)
	end
	if menu.GetRegions then
		for _, r in ipairs({ menu:GetRegions() }) do
			if isTexture(r) then saveAndDim(st, r, true) end
		end
	end

	local light = isLightGround()
	local ar, ag, ab = accentRGB()
	local tr, tg, tb = themeColor("text", 0.94, 0.91, 0.84, 1)
	local dr, dg, db = themeColor("textMuted", 0.55, 0.54, 0.52, 1)
	styleMenuFontStrings(menu, 0, st, light, tr, tg, tb, dr, dg, db, ar, ag, ab)

	if menu.GetChildren then
		for _, child in ipairs({ menu:GetChildren() }) do
			if type(child) == "table" and child ~= st.bd then
				if isMenuChildFrame(child, st.bd) and (child.IsShown == nil or child:IsShown()) then
					skinMenuFrame(child, true, (depth or 0) + 1)
				elseif not hookedMenuItems[child] and type(child.HookScript) == "function" then
					hookedMenuItems[child] = true
					pcall(child.HookScript, child, "OnEnter", function()
						if get("enabled") then
							syncOpenMenus(child)
							local C_Timer = rawget(_G, "C_Timer")
							if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
								C_Timer.After(0, function()
									if get("enabled") then syncOpenMenus(child) end
								end)
							end
						end
					end)
				end
			end
		end
	end
	local openSub = (type(menu.GetOpenSubmenu) == "function" and menu:GetOpenSubmenu()) or rawget(menu, "submenu")
	if type(openSub) == "table" and openSub ~= st.bd and (openSub.IsShown == nil or openSub:IsShown()) then
		skinMenuFrame(openSub, true, (depth or 0) + 1)
	end
end

syncOpenMenus = function(hintOwner)
	local Menu = rawget(_G, "Menu")
	local mgr = type(Menu) == "table" and type(Menu.GetManager) == "function" and Menu.GetManager()
	if type(mgr) ~= "table" then return end

	local frames, seen = {}, {}
	local function addFrame(m)
		if type(m) == "table" and not seen[m] then
			seen[m] = true
			frames[#frames + 1] = m
		end
	end
	if type(mgr.GetOpenMenu) == "function" then addFrame(mgr:GetOpenMenu()) end
	if type(mgr.GetOpenMenuFrames) == "function" then
		local list = mgr:GetOpenMenuFrames()
		if type(list) == "table" then
			for _, m in ipairs(list) do addFrame(m) end
		end
	end

	local enabled = get("enabled") and true or false
	for _, m in ipairs(frames) do
		local isDM = enabled and (
			(hintOwner and isDamageMeterOwner(hintOwner))
			or (skinnedMenus[m] and skinnedMenus[m].active)
			or isDamageMeterOwner(m.GetParent and m:GetParent() or nil)
		)
		skinMenuFrame(m, isDM)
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
			if st.btnHovers then
				for _, tex in pairs(st.btnHovers) do
					if tex and tex.Hide then tex:Hide() end
				end
			end
			restoreAllAlphas(st)
		end
		visitScrollBox(win, false)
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
	local hasSeparateMinimize = rawget(win, "MinimizeButton") or rawget(win, "CollapseButton")
		or (type(hdr) == "table" and (rawget(hdr, "MinimizeButton") or rawget(hdr, "CollapseButton")))
	local HEADER_BTN_ICONS = {
		{ "DamageMeterTypeDropdown", "chevron-down" },
		{ "SessionDropdown", nil },
		{ "SettingsDropdown", "gear" },
		{ "CloseButton", hasSeparateMinimize and "close" or "minimize" },
		{ "MinimizeButton", "minimize" },
		{ "CollapseButton", "minimize" },
		{ "ToggleButton", "minimize" },
		{ "RemoveButton", "close" },
	}
	st.stripHdr = stripHdr
	st.minimizeBtn = nil
	st.minimized = isWindowMinimized(win)
	for _, spec in ipairs(HEADER_BTN_ICONS) do
		local btn = rawget(win, spec[1]) or (type(hdr) == "table" and rawget(hdr, spec[1]))
		if type(btn) == "table" then
			handledBtns[btn] = true
			if spec[2] == "minimize" and not st.minimizeBtn then
				st.minimizeBtn = btn
			end
			skinHeaderButton(st, btn, spec[2], true, stripHdr, icR, icG, icB, ar, ag, ab)
		end
	end
	for _, ddKey in ipairs({ "DamageMeterTypeDropdown", "SessionDropdown", "SettingsDropdown" }) do
		local ddBtn = rawget(win, ddKey) or (type(hdr) == "table" and rawget(hdr, ddKey))
		if type(ddBtn) == "table" and not hookedDropdowns[ddBtn] then
			hookedDropdowns[ddBtn] = true
			if type(ddBtn.HookScript) == "function" then
				pcall(ddBtn.HookScript, ddBtn, "OnMouseDown", function()
					if get("enabled") then
						local C_Timer = rawget(_G, "C_Timer")
						if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
							C_Timer.After(0, function()
								if get("enabled") then syncOpenMenus(ddBtn) end
							end)
						else
							syncOpenMenus(ddBtn)
						end
					end
				end)
			end
			if hooksecurefunc and type(ddBtn.OpenMenu) == "function" then
				hooksecurefunc(ddBtn, "OpenMenu", function()
					if get("enabled") then syncOpenMenus(ddBtn) end
				end)
			end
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

	hookCollapseSignals(win, hdr)
	layoutWindowBackdrop(win, st, hdr, showRule, isClassic, ar, ag, ab, resizeBtn, stripHdr)

	if not st.minimized then
		visitScrollBox(win, true)
	end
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
			"SetMinimized", "ToggleMinimized", "SetCollapsed", "ToggleCollapsed",
			"UpdateMinimizedState", "UpdateCollapsedState", "Minimize", "Maximize",
			"ToggleCollapse", "OnMinimizeButtonClick", "SetWindowCollapsed",
		}) do
			if type(winMixin[method]) == "function" then
				hooksecurefunc(winMixin, method, function(self)
					if get("enabled") then skinWindow(self, true) end
				end)
			end
		end
		if type(winMixin.InitEntry) == "function" then
			hooksecurefunc(winMixin, "InitEntry", function(_, entry)
				if get("enabled") and type(entry) == "table" then
					skinEntry(entry, true)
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
					if get("enabled") then skinEntry(self, true) end
				end)
			end
		end
	end
	if not hookedMenuManager then
		local Menu = rawget(_G, "Menu")
		local mgr = type(Menu) == "table" and type(Menu.GetManager) == "function" and Menu.GetManager()
		if type(mgr) == "table" then
			hookedMenuManager = true
			for _, fnName in ipairs({ "OpenMenu", "OpenContextMenu" }) do
				if type(mgr[fnName]) == "function" then
					hooksecurefunc(mgr, fnName, function(_, ownerRegion)
						local openMenu = mgr.GetOpenMenu and mgr:GetOpenMenu()
						local isDM = get("enabled") and isDamageMeterOwner(ownerRegion)
						if openMenu then
							skinMenuFrame(openMenu, isDM)
						end
						if isDM then
							local C_Timer = rawget(_G, "C_Timer")
							if type(C_Timer) == "table" and type(C_Timer.After) == "function" then
								C_Timer.After(0, function()
									if get("enabled") then syncOpenMenus(ownerRegion) end
								end)
							end
						end
					end)
				end
			end
		end
	end
end

local function refreshAll()
	pendingRefresh = false
	installHooks()
	local enable = get("enabled") and true or false
	for _, win in ipairs(collectWindows()) do
		skinWindow(win, enable)
	end
	for menu, mst in pairs(skinnedMenus) do
		if not enable then
			skinMenuFrame(menu, false)
		elseif mst.active and (menu.IsShown == nil or menu:IsShown()) then
			skinMenuFrame(menu, true)
		end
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
	ns.On("NATIVE_UI_CHANGED", refreshAll)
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
MT._skinnedMenus = skinnedMenus
