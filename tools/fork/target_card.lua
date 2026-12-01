-- An optional portrait card for the guide's existing target list.
return {
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[	full = { W = TL.W, H = TL.H, FACE = TL.FACE },
	slim = { W = 150, H = 20, FACE = 18, slim = true },]=],
        replace = [=[	full = { W = TL.W, H = TL.H, FACE = TL.FACE },
	card = { W = 242, H = 48, FACE = 34, card = true },
	slim = { W = 150, H = 20, FACE = 18, slim = true },]=],
        why = "target card: add one optional layout without changing the default",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		local st = r.psStyle
		r.Mark:SetShown(not ((st and st.noFace) or r.face == "icon"))]=],
        replace = [=[		local st = r.psStyle
		local card = st and st.card or false
		r.PortraitRing:SetShown(card)
		r.CardProgress:SetShown(card and cur ~= nil and cur > 0 and max ~= nil and max > 0)
		if card then
			color(r.PortraitRing, near and "success" or "accent")
			if r.CardProgress:IsShown() then
				r.CardProgress:SetWidth((st.W - st.FACE - 30) * math.min(1, cur / max))
				color(r.CardProgress, done and "success" or "accent")
			end
		end
		r.Mark:SetShown(not ((st and st.noFace) or r.face == "icon"))]=],
        why = "target card: repaint its portrait ring and bounded guide goal progress through the active palette",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		local flat = ns.Get("qol.targetPortraits") == "flat"
		-- 2D: the game's flat portrait]=],
        replace = [=[		local flat = st.card or ns.Get("qol.targetPortraits") == "flat"
		-- 2D: the game's flat portrait]=],
        why = "target card: use the existing cached 2D portraits and icon fallback",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		-- Into or out of names only: the faces again (the model, or none).
		if r.psNoFace ~= noFace then
			r.psNoFace = noFace
			if TL.paintFacesSoon and r.psLive then TL.paintFacesSoon() end
		end
		face:SetSize(st.FACE, st.FACE)]=],
        replace = [=[		local card = st.card or false
		-- Repaint the portrait when its display mode changes. The mask belongs
		-- only to the card, so the other layouts keep their original portraits.
		if r.psNoFace ~= noFace or r.psCard ~= card then
			local mask = rawget(r, "PortraitMask")
			if mask and r.psCard ~= card then
				if card then
					face:AddMaskTexture(mask)
					r.Flat:AddMaskTexture(mask)
				elseif r.psCard then
					face:RemoveMaskTexture(mask)
					r.Flat:RemoveMaskTexture(mask)
				end
			end
			r.psNoFace, r.psCard = noFace, card
			if TL.paintFacesSoon and r.psLive then TL.paintFacesSoon() end
		end
		face:SetSize(st.FACE, st.FACE)]=],
        why = "target card: apply the portrait mask only in card mode and restore normal faces on exit",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[			local gap, pad = st.slim and 4 or 6, st.slim and 1 or 2
			face:SetPoint("LEFT", r, "LEFT", pad, 0)]=],
        replace = [=[			local gap, pad = st.slim and 4 or card and 9 or 6, st.slim and 1 or card and 7 or 2
			face:SetPoint("LEFT", r, "LEFT", pad, 0)]=],
        why = "target card: give the ring and larger portrait room without altering existing row dimensions",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		r.Flat = flat

		-- Over the crosshair]=],
        replace = [=[		r.Flat = flat

		local ring = r:CreateTexture(nil, "ARTWORK", nil, 2)
		ring:SetTexture(media("circle"))
		ring:SetPoint("TOPLEFT", face, "TOPLEFT", -2, 2)
		ring:SetPoint("BOTTOMRIGHT", face, "BOTTOMRIGHT", 2, -2)
		ring:SetDrawLayer("BACKGROUND", 3)
		ring:Hide()
		r.PortraitRing = ring
		if r.CreateMaskTexture and face.AddMaskTexture and face.RemoveMaskTexture
			and flat.AddMaskTexture and flat.RemoveMaskTexture then
			local mask = r:CreateMaskTexture()
			mask:SetTexture(media("circle"), "CLAMPTOBLACKADDITIONAL", "CLAMPTOBLACKADDITIONAL")
			mask:SetAllPoints(face)
			r.PortraitMask = mask
		end

		-- Over the crosshair]=],
        why = "target card: build the portrait ring and a reusable round mask without secure actions",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[		r.Over = over

		local hl = r:CreateTexture(nil, "HIGHLIGHT")]=],
        replace = [=[		r.Over = over

		local progress = over:CreateTexture(nil, "ARTWORK")
		progress:SetTexture(media("white"))
		progress:SetHeight(2)
		progress:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 50, 5)
		progress:Hide()
		r.CardProgress = progress

		local hl = r:CreateTexture(nil, "HIGHLIGHT")]=],
        why = "target card: create a display-only indicator for the guide goal",
    },
    {
        file = "AzerothRoute/QoL/Buttons.lua",
        find = [=[				r.psNear = e.near and true or nil
				paintText(r)]=],
        replace = [=[				r.psNear = e.near and true or nil
				-- Previews can switch immediately; live rows take the new style
				-- when the existing secure placement path updates their size.
				r.psStyle = TL.style()
				paintText(r)]=],
        why = "target card: render the chosen style on the first preview pass",
    },
    {
        file = "AzerothRoute_Options/QoL/Options.lua",
        find = [=[		help = L["Full rows show each name, what it drops and the goal's count. Slim rows are shorter, with a small face, the name and the count; names only leaves the face out. Portraits show the faces alone, in a column or a row, each with how many are left; hover one for its name."],
		search = "compact, smaller, slim, portraits, faces, strip, column, target list look",
		choices = { { value = "full", label = L["Full"] }, { value = "slim", label = L["Slim"] }, { value = "names", label = L["Names only"] },]=],
        replace = [=[		help = L["Full rows show each name, what it drops and the goal's count. Cards show a larger round 2D portrait and guide progress. Slim rows are shorter; names only leaves the face out. Portraits show the faces alone, in a column or a row, each with how many are left."],
		search = "compact, smaller, slim, portraits, faces, strip, column, target list look, target card, guide progress",
		choices = { { value = "full", label = L["Full"] }, { value = "card", label = L["Target cards"] },
			{ value = "slim", label = L["Slim"] }, { value = "names", label = L["Names only"] },]=],
        why = "target card: expose the opt-in style and its guidance in targeting settings",
    },
    {
        file = "AzerothRoute_Options/QoL/Options.lua",
        find = [=[		disabled = function() return targetOff() or QoL.On("targetSimple") or ns.Get("qol.targetListStyle") == "names" end,]=],
        replace = [=[		disabled = function()
			local style = ns.Get("qol.targetListStyle")
			return targetOff() or QoL.On("targetSimple") or style == "names" or style == "card"
		end,]=],
        why = "target card: do not offer a 3D override for the round card",
    },
}
