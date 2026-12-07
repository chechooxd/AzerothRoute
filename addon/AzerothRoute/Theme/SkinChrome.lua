-- AzerothRoute: shared widget chrome registry and builders for full-UI skins.
-- Skins register per-widget painters (`toggle`, `slider`, `headerScale`, `dropdown`, `iconButton`,
-- `tab`, `navRow`, `shell`, `sectionCard`, `card`, `chip`, `progress`, `swatch`, `rowLabelToken`).
-- When the active skin changes (including back to `polestar`), stale chrome from any previous skin
-- on `(frame, key)` is hidden automatically. Original AzerothRoute code (GPL-3.0-only).

local ADDON, ns = ...
local Theme = ns.Theme
if not Theme then return end

local type, pairs, ipairs, pcall, floor, max, min = type, pairs, ipairs, pcall, math.floor, math.max, math.min

local CHROME = {}
local C = {}
Theme.Chrome = C

local function hideTree(v, depth)
	if type(v) ~= "table" or (depth or 0) > 5 then return end
	if v.Hide then
		v:Hide()
		return
	end
	for _, child in pairs(v) do
		hideTree(child, (depth or 0) + 1)
	end
end

function Theme.RegisterChrome(skinId, handlers)
	if type(skinId) == "string" and type(handlers) == "table" then
		CHROME[skinId] = handlers
	end
end

function Theme.ChromeStore(frame, key)
	local all = rawget(frame, "psChrome")
	if not all then
		all = {}
		frame.psChrome = all
	end
	local id = Theme.SkinId()
	local active = rawget(frame, "psChromeActive")
	if not active then
		active = {}
		frame.psChromeActive = active
	end
	local prevId = active[key]
	if prevId and prevId ~= id and all[prevId] and all[prevId][key] then
		hideTree(all[prevId][key])
	end
	active[key] = id
	local bySkin = all[id]
	if not bySkin then
		bySkin = {}
		all[id] = bySkin
	end
	local st = bySkin[key]
	if not st then
		st = {}
		bySkin[key] = st
	end
	return st
end

function Theme.HideChrome(frame, key)
	if type(frame) ~= "table" then return end
	local active = rawget(frame, "psChromeActive")
	local all = rawget(frame, "psChrome")
	if not (active and all) then return end
	if key then
		local prevId = active[key]
		if prevId and all[prevId] and all[prevId][key] then
			hideTree(all[prevId][key])
		end
		active[key] = nil
	else
		for k, prevId in pairs(active) do
			if all[prevId] and all[prevId][k] then
				hideTree(all[prevId][k])
			end
			active[k] = nil
		end
	end
end

function Theme.PaintChrome(kind, frame, ...)
	if type(frame) ~= "table" then return false end
	local id = Theme.SkinId()
	local active = rawget(frame, "psChromeActive")
	local all = rawget(frame, "psChrome")
	if active and all then
		local prevId = active[kind]
		if prevId and prevId ~= id and all[prevId] and all[prevId][kind] then
			hideTree(all[prevId][kind])
		end
	end
	local h = CHROME[id]
	local fn = h and h[kind]
	if not fn then
		if active then active[kind] = nil end
		return false
	end
	if not active then
		active = {}
		frame.psChromeActive = active
	end
	active[kind] = id
	local ok, a, b, c = pcall(fn, frame, ...)
	if not ok then
		if ns.NoteError then ns.NoteError("chrome " .. id .. "." .. tostring(kind) .. ": " .. tostring(a)) end
		return false
	end
	return a, b, c
end

-- The active skin's look values for one surface a module draws itself ("chat", "meters",
-- "unitFrame", "castBar", "shell", "guide", "targetList"): the `look` table a skin registers
-- with Theme.RegisterChrome. Modules read these instead of asking which skin is on; a skin
-- without a value for a key draws the module's default.
local NO_LOOK = setmetatable({}, { __newindex = function() end })
function Theme.ChromeLook(section)
	local h = CHROME[Theme.SkinId()]
	local looks = h and h.look
	local look = type(looks) == "table" and looks[section]
	return type(look) == "table" and look or NO_LOOK
end

function Theme.ChromeRowLabel()
	local h = CHROME[Theme.SkinId()]
	return h and h.rowLabelToken or nil
end

---------------------------------------------------------------------------
-- Shared art & geometry helpers
---------------------------------------------------------------------------

function C.HasAtlas(name)
	if type(name) ~= "string" or name == "" then return false end
	local ct = rawget(_G, "C_Texture")
	return (ct and ct.GetAtlasInfo and ct.GetAtlasInfo(name) ~= nil) and true or false
end

function C.TryAtlas(tex, candidates, useSize)
	if not (tex and tex.SetAtlas) then return nil end
	if type(candidates) == "string" then candidates = { candidates } end
	if type(candidates) ~= "table" then return nil end
	for i = 1, #candidates do
		local name = candidates[i]
		if C.HasAtlas(name) then
			tex:SetAtlas(name, useSize and true or false)
			return name
		end
	end
	return nil
end

function C.Slice(tex, mediaName, margin)
	if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
	tex:SetTexture(Theme.Media(mediaName))
	if tex.SetTextureSliceMargins then
		tex:SetTextureSliceMargins(margin, margin, margin, margin)
		local mode = Enum and Enum.UITextureSliceMode and Enum.UITextureSliceMode.Stretched or 0
		if tex.SetTextureSliceMode then tex:SetTextureSliceMode(mode) end
	end
end

-- Blizzard's own art, read from the game's templates ("donors"): one hidden instance of a template is made on
-- first use and its textures are copied onto the skin's own pieces, so the art is whatever this client's
-- template draws (an atlas or a file), on any game version. Every step is guarded; with no donor the caller
-- falls back to a plain Blizzard interface file.
local donors = {}

function C.Donor(template, kind)
	local d = donors[template]
	if d == nil then
		d = false
		local create, parent = rawget(_G, "CreateFrame"), rawget(_G, "UIParent")
		if type(create) == "function" and parent then
			local ok, f = pcall(create, kind or "Frame", nil, parent, template)
			if ok and type(f) == "table" then
				if f.Hide then pcall(f.Hide, f) end
				d = f
			end
		end
		donors[template] = d
	end
	return d or nil
end

function C.ResetDonors() donors = {} end

-- Copy what texture `src` draws (its atlas, else its file and texture coordinates) onto `dst`.
-- -> "atlas" | "file" | nil
function C.CopyArt(dst, src)
	if type(src) ~= "table" or not dst then return nil end
	local atlas = src.GetAtlas and src:GetAtlas()
	if type(atlas) == "string" and atlas ~= "" then
		if not dst.SetAtlas then return nil end
		dst:SetAtlas(atlas, false)
		return "atlas"
	end
	local file = src.GetTexture and src:GetTexture()
	if file == nil or file == "" then return nil end
	dst:SetTexture(file)
	if dst.SetTexCoord and src.GetTexCoord then
		local tc = { src:GetTexCoord() }
		if #tc == 4 or #tc == 8 then dst:SetTexCoord(unpack(tc)) end
	end
	return "file"
end

-- Copy the art of `getter` (e.g. "GetNormalTexture") of a template's donor onto `dst`. -> "atlas" | "file" | nil
function C.DonorArt(template, getter, dst, kind)
	local d = C.Donor(template, kind)
	local get = d and d[getter]
	if type(get) ~= "function" then return nil end
	local ok, src = pcall(get, d)
	if not (ok and type(src) == "table") then return nil end
	return C.CopyArt(dst, src)
end

local NINESLICE_CORNERS = { "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }
local NINESLICE_EDGES = { "TopEdge", "BottomEdge", "LeftEdge", "RightEdge" }

-- Copy a Blizzard NineSlice (`src`, a frame's NineSlice table) onto `holder`'s own textures.
local function copyNineSlice(holder, src, maxCorner, r, g, b, a)
	if type(src) ~= "table" then return false end
	local parts = {}
	for _, k in ipairs(NINESLICE_CORNERS) do
		local p = rawget(src, k)
		if not p then return false end
		local atlas = p.GetAtlas and p:GetAtlas()
		local file = p.GetTexture and p:GetTexture()
		if not (atlas or file) then return false end
		local w, h = p:GetSize()
		if not (w and h and w > 0 and h > 0 and h <= 48 and w <= 48) then return false end
		parts[k] = { p = p, atlas = atlas, file = file, w = w, h = h }
	end
	for _, k in ipairs(NINESLICE_EDGES) do
		local p = rawget(src, k)
		if not p then return false end
		local atlas = p.GetAtlas and p:GetAtlas()
		local file = p.GetTexture and p:GetTexture()
		if not (atlas or file) then return false end
		parts[k] = { p = p, atlas = atlas, file = file }
	end

	local ns9 = holder._ns9
	if not ns9 then
		ns9 = {}
		for _, k in ipairs(NINESLICE_CORNERS) do
			ns9[k] = holder:CreateTexture(nil, "OVERLAY", nil, 5)
		end
		for _, k in ipairs(NINESLICE_EDGES) do
			ns9[k] = holder:CreateTexture(nil, "OVERLAY", nil, 4)
		end
		holder._ns9 = ns9
	end

	local function applyPiece(dst, info)
		if info.atlas and dst.SetAtlas then
			dst:SetAtlas(info.atlas, false)
		elseif info.file then
			dst:SetTexture(info.file)
			if info.p.GetTexCoord and dst.SetTexCoord then
				local l, rr, t, bb = info.p:GetTexCoord()
				if type(l) == "number" and type(bb) == "number" then
					dst:SetTexCoord(l, rr, t, bb)
				end
			end
		end
		dst:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
		dst:Show()
	end

	for _, k in ipairs(NINESLICE_CORNERS) do
		local info = parts[k]
		local cw = min(info.w, maxCorner)
		local ch = min(info.h, maxCorner)
		local dst = ns9[k]
		applyPiece(dst, info)
		dst:ClearAllPoints()
		dst:SetSize(cw, ch)
		if k == "TopLeftCorner" then dst:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
		elseif k == "TopRightCorner" then dst:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
		elseif k == "BottomLeftCorner" then dst:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", 0, 0)
		elseif k == "BottomRightCorner" then dst:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, 0)
		end
	end

	applyPiece(ns9.TopEdge, parts.TopEdge)
	ns9.TopEdge:ClearAllPoints()
	ns9.TopEdge:SetPoint("TOPLEFT", ns9.TopLeftCorner, "TOPRIGHT", 0, 0)
	ns9.TopEdge:SetPoint("BOTTOMRIGHT", ns9.TopRightCorner, "BOTTOMLEFT", 0, 0)

	applyPiece(ns9.BottomEdge, parts.BottomEdge)
	ns9.BottomEdge:ClearAllPoints()
	ns9.BottomEdge:SetPoint("TOPLEFT", ns9.BottomLeftCorner, "TOPRIGHT", 0, 0)
	ns9.BottomEdge:SetPoint("BOTTOMRIGHT", ns9.BottomRightCorner, "BOTTOMLEFT", 0, 0)

	applyPiece(ns9.LeftEdge, parts.LeftEdge)
	ns9.LeftEdge:ClearAllPoints()
	ns9.LeftEdge:SetPoint("TOPLEFT", ns9.TopLeftCorner, "BOTTOMLEFT", 0, 0)
	ns9.LeftEdge:SetPoint("BOTTOMRIGHT", ns9.BottomLeftCorner, "TOPRIGHT", 0, 0)

	applyPiece(ns9.RightEdge, parts.RightEdge)
	ns9.RightEdge:ClearAllPoints()
	ns9.RightEdge:SetPoint("TOPLEFT", ns9.TopRightCorner, "BOTTOMLEFT", 0, 0)
	ns9.RightEdge:SetPoint("BOTTOMRIGHT", ns9.BottomRightCorner, "TOPRIGHT", 0, 0)
	return true
end

local function hideNineSlice(holder)
	if holder._ns9 then
		for _, tex in pairs(holder._ns9) do tex:Hide() end
	end
end

-- Templates whose NineSlice is the game's own window / inset border, in the order they are tried.
local WINDOW_DONORS = { "ButtonFrameTemplateNoPortrait", "ButtonFrameTemplate" }
local INSET_DONORS = { "InsetFrameTemplate" }
local DIALOG_BORDER = "Interface\\DialogFrame\\UI-DialogBox-Border"
local TOOLTIP_BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"

-- The game's own window background, for a ground to sit over (the template's Bg), or nil.
function C.NativeWindowBg(dst)
	for _, template in ipairs(WINDOW_DONORS) do
		local d = C.Donor(template)
		local bg = d and rawget(d, "Bg")
		if type(bg) == "table" and C.CopyArt(dst, bg) then return true end
	end
	return nil
end

-- Paint `holder` with the game's own border: `mode` "window" copies SettingsPanel's (the Options window) or a
-- ButtonFrameTemplate's NineSlice, any other mode an InsetFrameTemplate's; with neither, the game's
-- dialog / tooltip border files on a backdrop. Never AzerothRoute's own art.
-- A NineSlice-shaped table read from atlas names (`set`: TopLeftCorner ... RightEdge -> atlas name), or nil
-- when the client lacks any of them. Corner sizes are the atlases' own, capped where copyNineSlice reads them.
local function atlasNineSlice(set)
	if type(set) ~= "table" then return nil end
	local src = {}
	for _, k in ipairs(NINESLICE_CORNERS) do
		local name = set[k]
		if not C.HasAtlas(name) then return nil end
		local info = C_Texture.GetAtlasInfo(name)
		local w, h = min(48, info.width or 16), min(48, info.height or 16)
		src[k] = { GetAtlas = function() return name end, GetSize = function() return w, h end }
	end
	for _, k in ipairs(NINESLICE_EDGES) do
		local name = set[k]
		if not C.HasAtlas(name) then return nil end
		src[k] = { GetAtlas = function() return name end, GetSize = function() return 16, 16 end }
	end
	return src
end

function C.ApplyNativeBorder(holder, mode, r, g, b, a, atlasSet)
	local isWindow = (mode == "window")
	local copied = false
	if isWindow then
		local sp = rawget(_G, "SettingsPanel")
		copied = copyNineSlice(holder, sp and rawget(sp, "NineSlice"), 20, r, g, b, a)
	end
	if not copied then
		for _, template in ipairs(isWindow and WINDOW_DONORS or INSET_DONORS) do
			local d = C.Donor(template)
			if copyNineSlice(holder, d and rawget(d, "NineSlice"), isWindow and 20 or 12, r, g, b, a) then
				copied = true
				break
			end
		end
	end
	if not copied and atlasSet then
		copied = copyNineSlice(holder, atlasNineSlice(atlasSet), isWindow and 20 or 12, r, g, b, a)
	end
	if copied then
		if holder._bdFrame then holder._bdFrame:Hide() end
		holder._kind = "nineslice"
		return "nineslice"
	end
	hideNineSlice(holder)
	if rawget(_G, "BackdropTemplateMixin") then
		local bf = holder._bdFrame
		if not bf then
			bf = CreateFrame("Frame", nil, holder, "BackdropTemplate")
			bf:EnableMouse(false)
			bf:SetAllPoints(holder)
			holder._bdFrame = bf
		end
		if bf.SetBackdrop then
			bf:SetBackdrop({
				edgeFile = isWindow and DIALOG_BORDER or TOOLTIP_BORDER,
				edgeSize = isWindow and 24 or 12,
				insets = isWindow and { left = 5, right = 5, top = 5, bottom = 5 } or { left = 3, right = 3, top = 3, bottom = 3 },
			})
			bf:SetBackdropBorderColor(r or 1, g or 1, b or 1, a or 1)
			bf:Show()
			holder._kind = "backdrop"
			return "backdrop"
		end
	end
	if holder._bdFrame then holder._bdFrame:Hide() end
	holder._kind = "none"
	return "none"
end

-- The game's own arrows: the spellbook's page arrows (left, right) and the scroll bar's buttons (up, down).
local NATIVE_ARROW = {
	left = { "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-Up" },
	right = { "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up" },
	up = { "Interface\\Buttons\\UI-ScrollBar-ScrollUpButton-Up", 0.20, 0.80, 0.25, 0.75 },
	down = { "Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up", 0.20, 0.80, 0.25, 0.75 },
}

-- Set `tex` to the arrow pointing `dir`: the game's own when `native`, else AzerothRoute's classic-arrow.
-- -> true when it is the game's (its colours are its own: tint it white)
function C.SetArrow(tex, dir, native)
	local a = native and NATIVE_ARROW[dir]
	if a then
		tex:SetTexture(a[1])
		if tex.SetTexCoord then tex:SetTexCoord(a[2] or 0, a[3] or 1, a[4] or 0, a[5] or 1) end
		return true
	end
	tex:SetTexture(Theme.Media("classic-arrow"))
	C.ArrowCoords(tex, dir)
	return false
end

-- The game's panel button face (UIPanelButtonTemplate's, else UI-Panel-Button-Up) on `tex`.
function C.NativeButtonFace(tex)
	if C.DonorArt("UIPanelButtonTemplate", "GetNormalTexture", tex, "Button") then return "donor" end
	if tex.SetTexCoord then tex:SetTexCoord(0, 0.625, 0, 0.6875) end
	tex:SetTexture("Interface\\Buttons\\UI-Panel-Button-Up")
	return "file"
end

-- The game's own check box (`part` "box") or check mark ("mark"): UICheckButtonTemplate's art, else the
-- `atlases` the client has, else UI-CheckBox-Up / UI-CheckBox-Check. -> "atlas" | "file"
function C.NativeCheck(tex, part, atlases, atlasFirst)
	if atlasFirst and atlases and C.TryAtlas(tex, atlases, false) then return "atlas" end
	local kind = C.DonorArt("UICheckButtonTemplate", part == "box" and "GetNormalTexture" or "GetCheckedTexture", tex, "CheckButton")
	if kind then return kind end
	if atlases and C.TryAtlas(tex, atlases, false) then return "atlas" end
	if tex.SetTexCoord then tex:SetTexCoord(0, 1, 0, 1) end
	tex:SetTexture(part == "box" and "Interface\\Buttons\\UI-CheckBox-Up" or "Interface\\Buttons\\UI-CheckBox-Check")
	return "file"
end

function C.Gradient(tex, top, bottom, orient)
	tex:SetTexture(Theme.Media("white"))
	tex:SetVertexColor(1, 1, 1, 1)
	if tex.SetGradient and CreateColor then
		if orient == "HORIZONTAL" then
			tex:SetGradient("HORIZONTAL", CreateColor(top[1], top[2], top[3], top[4] or 1), CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1))
		else
			tex:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] or 1), CreateColor(top[1], top[2], top[3], top[4] or 1))
		end
	else
		tex:SetVertexColor(top[1], top[2], top[3], top[4] or 1)
	end
end

function C.BorderLines(st, key, parent, r, g, b, a, size, inset, level)
	local lines = st[key]
	local px = (Theme.Pixel and Theme.Pixel(parent) or 1) * (size or 1)
	local ins = inset or 0
	if not lines then
		lines = {}
		for i = 1, 4 do
			local t = parent:CreateTexture(nil, level or "BORDER", nil, 5)
			t:SetTexture(Theme.Media("white"))
			lines[i] = t
		end
		st[key] = lines
	end
	lines[1]:ClearAllPoints(); lines[1]:SetPoint("TOPLEFT", parent, "TOPLEFT", ins, -ins); lines[1]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -ins, -ins); lines[1]:SetHeight(px)
	lines[2]:ClearAllPoints(); lines[2]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", ins, ins); lines[2]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -ins, ins); lines[2]:SetHeight(px)
	lines[3]:ClearAllPoints(); lines[3]:SetPoint("TOPLEFT", parent, "TOPLEFT", ins, -ins); lines[3]:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", ins, ins); lines[3]:SetWidth(px)
	lines[4]:ClearAllPoints(); lines[4]:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -ins, -ins); lines[4]:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -ins, ins); lines[4]:SetWidth(px)
	for i = 1, 4 do
		lines[i]:SetVertexColor(r, g, b, a or 1)
		lines[i]:Show()
	end
	return lines
end

-- classic-arrow.tga points right by default; rotate/flip texcoords for all 4 directions.
function C.ArrowCoords(tex, dir)
	if dir == "right" then
		tex:SetTexCoord(0, 1, 0, 1)
	elseif dir == "left" then
		tex:SetTexCoord(1, 0, 0, 1)
	elseif dir == "down" then
		tex:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	elseif dir == "up" then
		tex:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	end
end

function C.StepButton(st, key, parent, dir, size, onClick, native)
	local b = st[key]
	if not b then
		b = CreateFrame("Button", nil, parent)
		b.Bg = b:CreateTexture(nil, "BACKGROUND", nil, -4)
		b.Bg:SetAllPoints(b)
		b.Rim = b:CreateTexture(nil, "BORDER", nil, 3)
		b.Rim:SetAllPoints(b)
		b.Arrow = b:CreateTexture(nil, "ARTWORK", nil, 2)
		b.Arrow:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.Hover = b:CreateTexture(nil, "HIGHLIGHT")
		b.Hover:SetTexture(Theme.Media("white"))
		b.Hover:SetAllPoints(b)
		b.Hover:SetVertexColor(1, 0.85, 0.3, 0.14)
		b:SetScript("OnMouseDown", function(self)
			if self:IsEnabled() and self.Arrow then self.Arrow:SetPoint("CENTER", self, "CENTER", 0, -1) end
		end)
		b:SetScript("OnMouseUp", function(self)
			if self.Arrow then self.Arrow:SetPoint("CENTER", self, "CENTER", 0, 0) end
		end)
		st[key] = b
	end
	b:SetSize(size, size)
	local arrowSize = native and size or max(8, floor(size * 0.56 + 0.5))
	b.Arrow:SetSize(arrowSize, arrowSize)
	C.SetArrow(b.Arrow, dir, native)
	b:SetScript("OnClick", onClick)
	b:Show()
	return b
end

---------------------------------------------------------------------------
-- Shared widget builders (used by Classic, Marble, Terminal)
---------------------------------------------------------------------------

-- Boxed square checkbox toggle (Classic & Marble).
function C.BoxToggle(owner, on, enabled, hover, opts)
	local track = owner.Track
	local st = Theme.ChromeStore(owner, "toggle")
	local size = opts.size or 20
	local native = opts.native and true or false
	local box = st.box
	if not box then
		box = CreateFrame("Frame", nil, track)
		box:EnableMouse(false)
		box.Bg = box:CreateTexture(nil, "BACKGROUND", nil, -3)
		box.Bg:SetAllPoints(box)
		box.Mark = box:CreateTexture(nil, "ARTWORK", nil, 3)
		box.Mark:SetPoint("CENTER", box, "CENTER", 0, 0)
		box.Hover = box:CreateTexture(nil, "BORDER", nil, 4)
		box.Hover:SetTexture(Theme.Media("white"))
		box.Hover:SetAllPoints(box)
		st.box = box
	end
	box:SetSize(size, size)
	box:ClearAllPoints()
	box:SetPoint("CENTER", track, "CENTER", 0, 0)
	box:SetAlpha(enabled == false and 0.45 or 1)
	-- opts.native: the game's own check box and mark (its template's art, else its interface files).
	local nativeBox = native and C.NativeCheck(box.Bg, "box", opts.boxAtlases, opts.atlasFirst)
	if nativeBox then
		if st.boxEdge then for i = 1, 4 do st.boxEdge[i]:Hide() end end
		if st.boxInner then for i = 1, 4 do st.boxInner[i]:Hide() end end
		box.Bg:SetVertexColor(1, 1, 1, 1)
		if nativeBox == "file" and opts.fileSize then box:SetSize(opts.fileSize, opts.fileSize) end
	end
	local boxAtlas = not nativeBox and opts.boxAtlases and C.TryAtlas(box.Bg, opts.boxAtlases, false)
	if nativeBox then
		-- painted above
	elseif boxAtlas then
		if st.boxEdge then for i = 1, 4 do st.boxEdge[i]:Hide() end end
		if st.boxInner then for i = 1, 4 do st.boxInner[i]:Hide() end end
		box.Bg:SetVertexColor(1, 1, 1, 1)
	elseif opts.boxTexture then
		if st.boxEdge then for i = 1, 4 do st.boxEdge[i]:Hide() end end
		if st.boxInner then for i = 1, 4 do st.boxInner[i]:Hide() end end
		if box.Bg.SetTexCoord then box.Bg:SetTexCoord(0, 1, 0, 1) end
		box.Bg:SetTexture(Theme.Media(opts.boxTexture))
		local t = opts.boxTint
		if t then box.Bg:SetVertexColor(t[1], t[2], t[3], t[4] or 1) else box.Bg:SetVertexColor(1, 1, 1, 1) end
	else
		if box.Bg.SetTexCoord then box.Bg:SetTexCoord(0, 1, 0, 1) end
		C.Gradient(box.Bg, opts.bgTop, opts.bgBottom)
		C.BorderLines(st, "boxEdge", box, opts.edge[1], opts.edge[2], opts.edge[3], opts.edge[4] or 1, 1, 0, "BORDER")
		if opts.innerEdge then
			C.BorderLines(st, "boxInner", box, opts.innerEdge[1], opts.innerEdge[2], opts.innerEdge[3], opts.innerEdge[4] or 0.6, 1, 1, "ARTWORK")
		end
	end
	box.Hover:SetVertexColor(opts.hover[1], opts.hover[2], opts.hover[3], hover and (opts.hover[4] or 0.22) or 0)
	local ms = floor(size * 0.72 + 0.5)
	local markAtlases = opts.markAtlases
	if enabled == false and opts.markDisabledAtlases then markAtlases = opts.markDisabledAtlases end
	local nativeMark = native and C.NativeCheck(box.Mark, "mark", markAtlases, opts.atlasFirst)
	if nativeMark == "file" then ms = opts.fileSize or size end
	if nativeMark == "atlas" and opts.atlasMarkSize then ms = opts.atlasMarkSize end
	box.Mark:SetSize(ms, ms)
	local markAtlas = not nativeMark and opts.markAtlases and C.TryAtlas(box.Mark, opts.markAtlases, false)
	if nativeMark then
		local t = nativeMark == "atlas" and (opts.atlasMarkTint or opts.markTint) or nil
		if t then box.Mark:SetVertexColor(t[1], t[2], t[3], t[4] or 1) else box.Mark:SetVertexColor(1, 1, 1, 1) end
	elseif markAtlas then
		local t = opts.atlasMarkTint or opts.markTint
		if t then box.Mark:SetVertexColor(t[1], t[2], t[3], t[4] or 1) else box.Mark:SetVertexColor(1, 1, 1, 1) end
	else
		if box.Mark.SetTexCoord then box.Mark:SetTexCoord(0, 1, 0, 1) end
		box.Mark:SetTexture(Theme.Media(opts.markTexture or "classic-check-mark"))
		if opts.markTint then
			box.Mark:SetVertexColor(opts.markTint[1], opts.markTint[2], opts.markTint[3], opts.markTint[4] or 1)
		else
			box.Mark:SetVertexColor(1, 1, 1, 1)
		end
	end
	box.Mark:SetShown(on and true or false)
	box:Show()
	return true
end

-- Slider with recessed track, optional fill, custom thumb, clickable < > steppers, and value styling.
function C.SliderSteppers(owner, slider, thumb, valueHit, opts)
	local st = Theme.ChromeStore(owner, "slider")
	local W = ns.Widgets
	local track = st.track
	if not track then
		track = CreateFrame("Frame", nil, slider)
		track:EnableMouse(false)
		track.Bg = track:CreateTexture(nil, "BACKGROUND", nil, -2)
		track.Bg:SetAllPoints(track)
		track.Fill = track:CreateTexture(nil, "ARTWORK", nil, 0)
		track.Fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
		track.Fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
		st.track = track
	end
	track:SetHeight(opts.trackH or 8)
	track:ClearAllPoints()
	track:SetPoint("LEFT", slider, "LEFT", 0, 0)
	track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
	track:SetFrameLevel(slider:GetFrameLevel())
	-- opts.trackAtlases: the game's three-piece bar (left, middle, right) when the client has all three.
	local modernTrack = false
	local tp = opts.trackAtlases
	if tp and C.HasAtlas(tp[1]) and C.HasAtlas(tp[2]) and C.HasAtlas(tp[3]) then
		modernTrack = true
		local pieces = st.trackPieces
		if not pieces then
			pieces = {}
			for i = 1, 3 do pieces[i] = track:CreateTexture(nil, "BACKGROUND", nil, -1) end
			st.trackPieces = pieces
		end
		local pw = opts.trackPieceW or 8
		for i = 1, 3 do
			pieces[i]:SetAtlas(tp[i], false)
			pieces[i]:SetVertexColor(1, 1, 1, 1)
			pieces[i]:ClearAllPoints()
		end
		pieces[1]:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 0); pieces[1]:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 0, 0); pieces[1]:SetWidth(pw)
		pieces[3]:SetPoint("TOPRIGHT", track, "TOPRIGHT", 0, 0); pieces[3]:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 0, 0); pieces[3]:SetWidth(pw)
		pieces[2]:SetPoint("TOPLEFT", pieces[1], "TOPRIGHT", 0, 0); pieces[2]:SetPoint("BOTTOMRIGHT", pieces[3], "BOTTOMLEFT", 0, 0)
		for i = 1, 3 do pieces[i]:Show() end
		track:SetHeight(opts.trackAtlasH or opts.trackH or 8)
		track.Bg:Hide()
		if st.trackEdge then for i = 1, 4 do st.trackEdge[i]:Hide() end end
	else
		if st.trackPieces then for i = 1, 3 do st.trackPieces[i]:Hide() end end
		track.Bg:Show()
		track.Bg:SetTexture(Theme.Media("white"))
		track.Bg:SetVertexColor(opts.trackBg[1], opts.trackBg[2], opts.trackBg[3], opts.trackBg[4] or 0.95)
		C.BorderLines(st, "trackEdge", track, opts.trackEdge[1], opts.trackEdge[2], opts.trackEdge[3], opts.trackEdge[4] or 0.9, 1, 0, "BORDER")
	end
	track:Show()

	local lo, hi = owner.psMin, owner.psMax
	if lo == nil or hi == nil then lo, hi = slider:GetMinMaxValues() end
	local v = (owner.psGet and owner.psGet()) or (owner.psPath and ns.Get(owner.psPath)) or slider:GetValue() or lo
	if type(v) ~= "number" then v = lo end
	local frac = (hi > lo) and max(0, min(1, (v - lo) / (hi - lo))) or 0
	track.Fill:SetTexture(Theme.Media("white"))
	track.Fill:SetVertexColor(opts.fill[1], opts.fill[2], opts.fill[3], opts.fill[4] or 1)
	local function updateFill(o, f)
		local w = max(1, (o.psTrackW or slider:GetWidth() or 100) - 2)
		track.Fill:SetWidth(max(0.01, w * f))
		track.Fill:SetShown(f > 0 and opts.fill[4] ~= 0 and not modernTrack)
	end
	updateFill(owner, frac)
	owner.psChromeFill = updateFill

	local tSize = opts.thumbSize or 14
	local thumbAtlas = opts.thumbAtlases and C.TryAtlas(thumb, opts.thumbAtlases, false)
	if thumbAtlas then
		thumb:SetSize(tSize, tSize)
		thumb:SetVertexColor(1, 1, 1, 1)
	elseif opts.thumbFile then
		-- The game's own slider button (an interface file).
		if thumb.SetTexCoord then thumb:SetTexCoord(0, 1, 0, 1) end
		thumb:SetTexture(opts.thumbFile)
		thumb:SetSize(tSize, tSize)
		thumb:SetVertexColor(1, 1, 1, 1)
	elseif opts.thumbTex then
		if thumb.SetTexCoord then thumb:SetTexCoord(0, 1, 0, 1) end
		thumb:SetTexture(Theme.Media(opts.thumbTex))
		thumb:SetSize(tSize, tSize)
		thumb:SetVertexColor(opts.thumbTint[1], opts.thumbTint[2], opts.thumbTint[3], opts.thumbTint[4] or 1)
	else
		if thumb.SetTexCoord then thumb:SetTexCoord(0, 1, 0, 1) end
		thumb:SetTexture(Theme.Media("white"))
		thumb:SetSize(opts.thumbW or 6, opts.thumbH or 14)
		thumb:SetVertexColor(opts.thumbTint[1], opts.thumbTint[2], opts.thumbTint[3], opts.thumbTint[4] or 1)
	end

	local function stepBy(dir)
		if W and not W.Enabled(owner) then return end
		local step = owner.psStep or 1
		local sLo, sHi = owner.psMin, owner.psMax
		if sLo == nil or sHi == nil then sLo, sHi = slider:GetMinMaxValues() end
		local cur = (owner.psGet and owner.psGet()) or (owner.psPath and ns.Get(owner.psPath)) or slider:GetValue() or sLo
		if type(cur) ~= "number" then cur = sLo end
		local nextV = floor((cur + dir * step) / step + 0.5) * step
		nextV = min(sHi, max(sLo, nextV))
		if owner.psSet then
			owner.psSet(nextV)
			if owner.Refresh then owner:Refresh() end
		elseif owner.psPath then
			ns.Set(owner.psPath, nextV)
		end
	end

	local prevBtn = C.StepButton(st, "prev", owner, "left", 14, function() stepBy(-1) end, opts.nativeArrow)
	local nextBtn = C.StepButton(st, "next", owner, "right", 14, function() stepBy(1) end, opts.nativeArrow)
	prevBtn:ClearAllPoints()
	prevBtn:SetPoint("RIGHT", slider, "LEFT", -2, 0)
	nextBtn:ClearAllPoints()
	nextBtn:SetPoint("LEFT", slider, "RIGHT", 2, 0)

	for _, rec in ipairs({ { prevBtn, v > lo + 1e-6, opts.prevAtlases, "left" }, { nextBtn, v < hi - 1e-6, opts.nextAtlases, "right" } }) do
		local b, active, atlases, dir = rec[1], rec[2], rec[3], rec[4]
		if atlases and C.TryAtlas(b.Arrow, atlases, false) then
			b.Arrow:SetVertexColor(1, 1, 1, active and 0.95 or 0.3)
		elseif C.SetArrow(b.Arrow, dir, opts.nativeArrow) then
			b.Arrow:SetVertexColor(1, 1, 1, active and 0.95 or 0.3)
		else
			b.Arrow:SetVertexColor(opts.arrow[1], opts.arrow[2], opts.arrow[3], active and (opts.arrow[4] or 1) or 0.3)
		end
		if opts.stepBox then
			C.Gradient(b.Bg, opts.stepTop, opts.stepBottom)
			C.Slice(b.Rim, opts.stepRim or "classic-panel", 6)
			b.Rim:SetVertexColor(opts.stepRimTint[1], opts.stepRimTint[2], opts.stepRimTint[3], opts.stepRimTint[4] or 1)
			b.Rim:Show()
		else
			b.Bg:SetTexture(Theme.Media("white"))
			b.Bg:SetVertexColor(0, 0, 0, 0)
			b.Rim:Hide()
		end
		if active then b:Enable() else b:Disable() end
	end

	if valueHit and opts.hideValueBox then
		local d = valueHit.psSkin
		if d then
			if d.bg then d.bg:Hide() end
			if d.ring then d.ring:Hide() end
		end
		if valueHit.psBorder then
			for i = 1, 4 do valueHit.psBorder[i]:Hide() end
		end
	end
	if owner.Value and W and W.Color then
		W.Color(owner.Value, opts.valueToken or "accent")
	end
	return true, 16, 16
end

-- Stepped dropdown selector: ◀ [   Value   ] ▶ fitted strictly inside row.psBoxW.
function C.SteppedDropdown(row, button, arrow, opts)
	local W = ns.Widgets
	local st = Theme.ChromeStore(row, "dropdown")
	local boxW = row.psBoxW or Theme.Metric("dropdownW", 150)
	local boxH = Theme.Metric("dropdownH", 26)
	local inset = row.psCompact and 16 or 12
	local stepSize = min(boxH, opts.stepSize or 22)
	local gap = 2
	local stepped = boxW >= 112

	local function getChoices()
		local c = row.psChoices
		if type(c) == "function" then return c() or {} end
		return c or {}
	end
	local function getVal()
		if row.psGet then return row.psGet() end
		return ns.Get(row.psPath)
	end
	local function cycle(delta)
		if W and not W.Enabled(row) then return end
		local list = getChoices()
		if #list == 0 then return end
		local cur, idx = getVal(), 1
		for i, item in ipairs(list) do
			if item.value == cur then idx = i break end
		end
		local nextIdx = ((idx - 1 + delta) % #list) + 1
		local nextVal = list[nextIdx].value
		if row.psSet then
			row.psSet(nextVal)
			if row.Refresh then row:Refresh() end
		elseif row.psPath then
			ns.Set(row.psPath, nextVal)
		end
	end

	local prevBtn = C.StepButton(st, "prev", row, "left", stepSize, function() cycle(-1) end, opts.nativeArrow)
	local nextBtn = C.StepButton(st, "next", row, "right", stepSize, function() cycle(1) end, opts.nativeArrow)
	if stepped then
		local pad = 2 * (stepSize + gap)
		button.psSteppedPad = pad
		nextBtn:ClearAllPoints()
		nextBtn:SetPoint("RIGHT", row, "RIGHT", -inset, 0)
		button:ClearAllPoints()
		button:SetPoint("RIGHT", nextBtn, "LEFT", -gap, 0)
		button:SetSize(max(44, boxW - pad), boxH)
		prevBtn:ClearAllPoints()
		prevBtn:SetPoint("RIGHT", button, "LEFT", -gap, 0)
		for _, rec in ipairs({ { prevBtn, opts.prevAtlases, "left" }, { nextBtn, opts.nextAtlases, "right" } }) do
			local b, atlases, dir = rec[1], rec[2], rec[3]
			if atlases and C.TryAtlas(b.Arrow, atlases, false) then
				b.Arrow:SetVertexColor(1, 1, 1, 1)
			elseif C.SetArrow(b.Arrow, dir, opts.nativeArrow) then
				b.Arrow:SetVertexColor(1, 1, 1, 1)
			else
				b.Arrow:SetVertexColor(opts.arrow[1], opts.arrow[2], opts.arrow[3], opts.arrow[4] or 1)
			end
			if opts.stepArrowSize then b.Arrow:SetSize(opts.stepArrowSize, opts.stepArrowSize) end
			if opts.stepNative then
				-- The game's own button face under the arrow.
				if not (opts.stepAtlases and C.TryAtlas(b.Bg, opts.stepAtlases, false)) then C.NativeButtonFace(b.Bg) end
				b.Bg:SetVertexColor(1, 1, 1, 1)
				b.Rim:Hide()
				for _, edgeKey in ipairs({ "prevEdge", "nextEdge" }) do
					if st[edgeKey] then for i = 1, 4 do st[edgeKey][i]:Hide() end end
				end
			elseif opts.stepBox then
				if b.Bg.SetTexCoord then b.Bg:SetTexCoord(0, 1, 0, 1) end
				C.Gradient(b.Bg, opts.stepTop, opts.stepBottom)
				if opts.stepRim then
					C.Slice(b.Rim, opts.stepRim, 6)
					b.Rim:SetVertexColor(opts.stepRimTint[1], opts.stepRimTint[2], opts.stepRimTint[3], opts.stepRimTint[4] or 1)
					b.Rim:Show()
				else
					b.Rim:Hide()
					C.BorderLines(st, b == prevBtn and "prevEdge" or "nextEdge", b, opts.stepRimTint[1], opts.stepRimTint[2], opts.stepRimTint[3], opts.stepRimTint[4] or 0.9, 1, 0, "BORDER")
				end
			else
				b.Bg:SetTexture(Theme.Media("white"))
				b.Bg:SetVertexColor(0, 0, 0, 0)
				b.Rim:Hide()
			end
			b:Show()
		end
		button.Label:ClearAllPoints()
		button.Label:SetPoint("LEFT", button, "LEFT", 8, 0)
		button.Label:SetPoint("RIGHT", button, "RIGHT", -8, 0)
		button.Label:SetJustifyH("CENTER")
		if arrow then arrow:Hide() end
	else
		button.psSteppedPad = nil
		prevBtn:Hide()
		nextBtn:Hide()
		button:ClearAllPoints()
		button:SetPoint("RIGHT", row, "RIGHT", -inset, 0)
		button:SetSize(boxW, boxH)
		button.Label:ClearAllPoints()
		button.Label:SetPoint("LEFT", button, "LEFT", 10, 0)
		button.Label:SetPoint("RIGHT", button, "RIGHT", -24, 0)
		button.Label:SetJustifyH("LEFT")
		if arrow then
			local own = (opts.arrowAtlases and C.TryAtlas(arrow, opts.arrowAtlases, false)) and true or C.SetArrow(arrow, "down", opts.nativeArrow)
			arrow:SetSize(11, 11)
			arrow:ClearAllPoints()
			arrow:SetPoint("RIGHT", button, "RIGHT", -8, 0)
			if own then arrow:SetVertexColor(1, 1, 1, 1)
			else arrow:SetVertexColor(opts.arrow[1], opts.arrow[2], opts.arrow[3], opts.arrow[4] or 1) end
			arrow:Show()
		end
	end
	if W and W.Color then W.Color(button.Label, opts.labelToken or "text") end
	return true
end

-- Scrollbar with minimal WoW Settings mode (`opts.minimal = true`) or themed recessed channel.
function C.Scrollbar(bar, opts)
	local st = Theme.ChromeStore(bar, "scrollbar")
	local w = opts.width or 14
	local arrowSize = opts.arrowSize or 12
	local inset = arrowSize + 4
	local isMinimal = opts.minimal and true or false
	st.minimal = isMinimal
	bar:SetWidth(w)
	bar.psInset = inset
	bar.psReach = opts.reach or 2
	bar.psCustomThumb = true

	local track = st.track
	if not track then
		track = CreateFrame("Frame", nil, bar)
		track:EnableMouse(false)
		track.Bg = track:CreateTexture(nil, "BACKGROUND", nil, -6)
		track.Bg:SetAllPoints(track)
		st.track = track
	end
	if isMinimal then
		if st.trackEdge then for i = 1, 4 do st.trackEdge[i]:Hide() end end
		if opts.trackAtlas and C.HasAtlas(opts.trackAtlas) then
			track:ClearAllPoints()
			track:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -inset)
			track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, inset)
			track.Bg:SetAtlas(opts.trackAtlas, false)
			track.Bg:SetVertexColor(1, 1, 1, 1)
			track.Bg:Show()
			track:Show()
		else
			track:Hide()
		end
	else
		track:ClearAllPoints()
		track:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -inset)
		track:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -2, inset)
		track.Bg:SetTexture(Theme.Media("white"))
		track.Bg:SetVertexColor(opts.trackBg[1], opts.trackBg[2], opts.trackBg[3], opts.trackEdge and (opts.trackBg[4] or 0.75) or 0.75)
		C.BorderLines(st, "trackEdge", track, opts.trackEdge[1], opts.trackEdge[2], opts.trackEdge[3], opts.trackEdge[4] or 0.7, 1, 0, "BORDER")
		track:Show()
	end

	local function nudge(delta)
		local sf = bar.psScroll
		if not sf then return end
		local view = sf.psView or sf:GetHeight() or 0
		local range = max(0, (sf.psContent or 0) - view)
		local cur = min(range, max(0, (sf:GetVerticalScroll() or 0) + delta * 60))
		sf:SetVerticalScroll(cur)
		local onSize = sf:GetScript("OnSizeChanged")
		if onSize then onSize(sf) end
	end

	local upBtn = C.StepButton(st, "up", bar, "up", arrowSize, function() nudge(-1) end, opts.nativeArrow)
	local downBtn = C.StepButton(st, "down", bar, "down", arrowSize, function() nudge(1) end, opts.nativeArrow)
	upBtn:ClearAllPoints(); upBtn:SetPoint("TOP", bar, "TOP", 0, -1)
	downBtn:ClearAllPoints(); downBtn:SetPoint("BOTTOM", bar, "BOTTOM", 0, 1)
	for _, rec in ipairs({ { upBtn, opts.upAtlases, "up", "upEdge" }, { downBtn, opts.downAtlases, "down", "downEdge" } }) do
		local b, atlases, dir, edgeKey = rec[1], rec[2], rec[3], rec[4]
		if atlases and C.TryAtlas(b.Arrow, atlases, false) then
			b.Arrow:SetVertexColor(1, 1, 1, 0.92)
		elseif C.SetArrow(b.Arrow, dir, opts.nativeArrow) then
			b.Arrow:SetVertexColor(1, 1, 1, 0.92)
		else
			b.Arrow:SetVertexColor(opts.arrow[1], opts.arrow[2], opts.arrow[3], opts.arrow[4] or 1)
		end
		b.Rim:Hide()
		if isMinimal then
			b.Bg:SetTexture(Theme.Media("white"))
			b.Bg:SetVertexColor(0, 0, 0, 0)
			if st[edgeKey] then for i = 1, 4 do st[edgeKey][i]:Hide() end end
		else
			C.Gradient(b.Bg, opts.arrowBgTop, opts.arrowBgBottom)
			C.BorderLines(st, edgeKey, b, opts.trackEdge[1], opts.trackEdge[2], opts.trackEdge[3], opts.trackEdge[4] or 0.85, 1, 0, "BORDER")
		end
	end

	local thumb = bar.Thumb or bar.psThumb
	if thumb then
		thumb:SetWidth(opts.thumbW or (w - 6))
		if opts.thumbAtlases and C.TryAtlas(thumb, opts.thumbAtlases, false) then
			thumb:SetVertexColor(1, 1, 1, 1)
		elseif opts.thumbHi then
			C.Gradient(thumb, opts.thumbHi, opts.thumb, "HORIZONTAL")
		else
			if thumb.SetTexCoord then thumb:SetTexCoord(0, 1, 0, 1) end
			thumb:SetTexture(Theme.Media("white"))
			thumb:SetVertexColor(opts.thumb[1], opts.thumb[2], opts.thumb[3], opts.thumb[4] or 1)
		end
		local rim = st.thumbRim
		if not rim then
			rim = CreateFrame("Frame", nil, bar)
			rim:EnableMouse(false)
			st.thumbRim = rim
		end
		rim:ClearAllPoints()
		rim:SetAllPoints(thumb)
		if opts.thumbEdge then
			C.BorderLines(st, "thumbEdge", rim, opts.thumbEdge[1], opts.thumbEdge[2], opts.thumbEdge[3], opts.thumbEdge[4] or 0.9, 1, 0, "OVERLAY")
		elseif st.thumbEdge then
			for i = 1, 4 do st.thumbEdge[i]:Hide() end
		end
		rim:Show()
	end
end
