-- AzerothRoute unit frames slash debug helpers (/ar ufdebug, /ar ufdump) (GPL-3.0-only).
local _, ns = ...
local UF = ns.UnitFrames
if not (UF and UF._debug and ns.RegisterCommand) then return end

local dbg = UF._debug
local readable = dbg.readable

local function out(msg)
	if ns.Print then ns.Print(msg) else print(msg) end
end

local function countSlots(aurasAPI, unit, filter)
	if not (aurasAPI and aurasAPI.GetAuraSlots) then return -1 end
	local function cnt(ok, _, ...)
		if not ok then return -2 end
		return select("#", ...)
	end
	return cnt(pcall(aurasAPI.GetAuraSlots, unit, filter))
end

ns.RegisterCommand("ufdebug", function()
	local frames = dbg.frames
	local tf = frames.target
	local shownBtns = 0
	if tf and tf.view and tf.view.AuraButtons then
		for _, b in ipairs(tf.view.AuraButtons) do
			if b:IsShown() then shownBtns = shownBtns + 1 end
		end
	end
	local ex = UnitExists and tostring(readable(UnitExists("target"))) or "nil"
	local atk = UnitCanAttack and tostring(readable(UnitCanAttack("player", "target"))) or "nil"
	local fr = UnitIsFriend and tostring(readable(UnitIsFriend("player", "target"))) or "nil"
	local reac = UnitReaction and tostring(readable(UnitReaction("target", "player"))) or "nil"
	out(string.format("UF target: ex=%s atk=%s fr=%s reac=%s auras=%s cast=%s nativeHost=%s en=%s box=%s btns=%d err=%s",
		ex, atk, fr, reac, tostring(dbg.isEnabled("targetAuras")), tostring(dbg.isEnabled("targetCastBarEnabled")),
		tostring(dbg.nativeHosted.target), tostring(tf and tf.enabled), tostring(tf and tf.view and tf.view.AuraBox and tf.view.AuraBox:IsShown()),
		shownBtns, tostring(dbg.getLastAuraError())))

	local au = rawget(_G, "AuraUtil")
	local ca = rawget(_G, "C_UnitAuras")
	local nAU = 0
	if au and au.ForEachAura then
		pcall(au.ForEachAura, "target", "HARMFUL", 16, function() nAU = nAU + 1 end, true)
	end
	local nGU = -1
	if ca and ca.GetUnitAuras then
		local ok, l = pcall(ca.GetUnitAuras, "target", "HARMFUL", 16)
		nGU = ok and (type(l) == "table" and #l or -3) or -2
	end
	local nIdx = 0
	if ca and ca.GetAuraDataByIndex then
		for i = 1, 16 do
			local ok, a = pcall(ca.GetAuraDataByIndex, "target", i, "HARMFUL")
			if not ok or not a then break end
			nIdx = nIdx + 1
		end
	end
	local nNP = #dbg.collectWithFilter("target", "HARMFUL|INCLUDE_NAME_PLATE_ONLY", 16)
	local nHelp = #dbg.collectWithFilter("target", "HELPFUL", 16)
	out(string.format("UF auras(target): AU=%d GU=%d Slots=%d Idx=%d NP=%d HELPFUL=%d",
		nAU, nGU, countSlots(ca, "target", "HARMFUL"), nIdx, nNP, nHelp))

	local targetCastEntry = dbg.getTargetCastEntry()
	local cName = UnitCastingInfo and UnitCastingInfo("target")
	local chName = UnitChannelInfo and UnitChannelInfo("target")
	out(string.format("UF cast(target): cast=%s chan=%s cbShown=%s cbActive=%s",
		tostring(cName ~= nil), tostring(chName ~= nil),
		tostring(targetCastEntry and targetCastEntry.frame and targetCastEntry.frame:IsShown()),
		tostring(targetCastEntry and targetCastEntry.active)))

	local blizzTarget = rawget(_G, "TargetFrame")
	if type(blizzTarget) == "table" then
		local auraCnt, firstBtn = 0, nil
		dbg.forEachNativeAuraButton(blizzTarget, "TargetFrame", function(b)
			auraCnt = auraCnt + 1
			if not firstBtn or (b.IsShown and b:IsShown() and not (firstBtn.IsShown and firstBtn:IsShown())) then
				firstBtn = b
			end
		end)
		local firstPar = firstBtn and firstBtn.GetParent and firstBtn:GetParent()
		local firstParName = firstPar and firstPar.GetName and firstPar:GetName() or tostring(firstPar)
		out(string.format("UF native(target): host=%s tfAlpha=%s tfEff=%s shown=%s auraCnt=%d firstParent=%s firstAlpha=%s firstEff=%s",
			tostring(dbg.nativeHosted.target),
			tostring(blizzTarget.GetAlpha and blizzTarget:GetAlpha()),
			tostring(blizzTarget.GetEffectiveAlpha and blizzTarget:GetEffectiveAlpha()),
			tostring(blizzTarget.IsShown and blizzTarget:IsShown()),
			auraCnt,
			tostring(firstParName),
			tostring(firstBtn and firstBtn.GetAlpha and firstBtn:GetAlpha()),
			tostring(firstBtn and firstBtn.GetEffectiveAlpha and firstBtn:GetEffectiveAlpha())))
	end
end, "Print unit frame aura and cast debug info for target")

-- /ar ufdump: lists what Blizzard's TargetFrame holds, to find its aura buttons.
ns.RegisterCommand("ufdump", function()
	local tf = rawget(_G, "TargetFrame")
	if type(tf) ~= "table" then out("UF dump: no TargetFrame") return end
	local lines = 0
	local function emit(msg)
		if lines < 60 then
			lines = lines + 1
			out(msg)
		end
	end
	local function safeName(o)
		if type(o) ~= "table" or type(o.GetName) ~= "function" then return "nil" end
		local okN, n = pcall(o.GetName, o)
		return okN and tostring(n) or "?"
	end
	local function describe(o)
		local function try(fn, ...)
			if type(fn) ~= "function" then return "?" end
			local ok, v = pcall(fn, ...)
			if not ok then return "err" end
			return tostring(readable(v))
		end
		local hid = dbg.nativeChromeHidden[o] ~= nil and " hidden=true" or ""
		return string.format("%s shown=%s a=%s eff=%s w=%s%s",
			try(o.GetObjectType, o), try(o.IsShown, o), try(o.GetAlpha, o),
			try(o.GetEffectiveAlpha, o), try(o.GetWidth, o), hid)
	end
	local function dumpChain(label, obj)
		local cur, depth = obj, 0
		while type(cur) == "table" and depth < 6 do
			emit(string.format("%s[%d] %s %s", label, depth, safeName(cur), describe(cur)))
			local okP, p = pcall(cur.GetParent, cur)
			cur = okP and p or nil
			depth = depth + 1
		end
	end
	local tt = rawget(_G, "GameTooltip")
	if type(tt) == "table" and tt.IsShown and tt:IsShown() and tt.GetOwner then
		local okO, owner = pcall(tt.GetOwner, tt)
		if okO and type(owner) == "table" then dumpChain("ttOwner", owner) end
	end
	local fociFn = rawget(_G, "GetMouseFoci")
	if type(fociFn) == "function" then
		local okF, foci = pcall(fociFn)
		if okF and type(foci) == "table" then
			local wf = rawget(_G, "WorldFrame")
			for _, f in ipairs(foci) do
				if type(f) == "table" and f ~= wf then
					dumpChain("mouse", f)
					break
				end
			end
		end
	end
	local function dumpSubtree(label, frame)
		if type(frame) ~= "table" then emit("UF dump: " .. label .. "=nil") return end
		local fk = {}
		for k, v in pairs(frame) do
			if type(k) == "string" and type(v) == "table" then fk[#fk + 1] = k end
		end
		table.sort(fk)
		emit(string.format("UF dump: %s %s keys=%s", label, describe(frame), table.concat(fk, ",")))
		if type(frame.GetChildren) ~= "function" then return end
		local okC, kids = pcall(function() return { frame:GetChildren() } end)
		if not okC or type(kids) ~= "table" then return end
		emit(string.format("  %s children=%d", label, #kids))
		for i, c in ipairs(kids) do
			local extra = ""
			if type(c.GetChildren) == "function" then
				local okG, gc = pcall(function() return { c:GetChildren() } end)
				if okG and type(gc) == "table" and #gc > 0 then
					local gs = {}
					for j = 1, math.min(3, #gc) do gs[#gs + 1] = describe(gc[j]) end
					extra = string.format(" kids=%d [%s]", #gc, table.concat(gs, "; "))
				end
			end
			emit(string.format("  %s[%d] %s %s%s", label, i, safeName(c), describe(c), extra))
		end
	end
	local content = tf.TargetFrameContent
	dumpSubtree("Container", tf.TargetFrameContainer)
	local main = type(content) == "table" and content.TargetFrameContentMain or nil
	local ctx = type(content) == "table" and content.TargetFrameContentContextual or nil
	if main or ctx then
		dumpSubtree("Main", main)
		dumpSubtree("Contextual", ctx)
	elseif type(content) == "table" and content.GetChildren then
		local ok2, kids2 = pcall(function() return { content:GetChildren() } end)
		if ok2 and type(kids2) == "table" then
			for i, c in ipairs(kids2) do dumpSubtree("Content[" .. i .. "]", c) end
		end
	end
	local gHits = {}
	for k, v in pairs(_G) do
		if type(k) == "string" and k:match("^Target") and (k:find("Buff", 1, true) or k:find("Debuff", 1, true) or k:find("Aura", 1, true)) then
			if type(v) == "table" and type(v.GetObjectType) == "function" then
				gHits[#gHits + 1] = k
			end
		end
	end
	table.sort(gHits)
	for i = 1, math.min(10, #gHits) do
		local k = gHits[i]
		local v = _G[k]
		local pName = type(v.GetParent) == "function" and safeName(select(2, pcall(v.GetParent, v))) or "?"
		emit(string.format("UF dump: _G.%s %s parent=%s", k, describe(v), pName))
	end
end, "Dump Blizzard TargetFrame structure to locate its aura buttons")
