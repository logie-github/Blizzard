-- Non-Player Chat: the screens. A dialogue box (Speak, Befriend, Flirt, gifts), a menu in the style of Stardew Valley's
-- (Relationships, Quests, Journal, Records, Options), a quest tracker, a button at the target and a topic in the gossip window.
-- ElvUI: when it is loaded every frame takes its template, fonts and colours (turn it off in Options).
local ADDON, N = ...
local floor, min, max = math.floor, math.min, math.max
local HEART = "Interface\\AddOns\\NonPlayerChat\\heart.tga"
local ui = {}
N.ui = ui

-- (the 3.3.5 client has no Frame:SetShown)
local function show(f, on) if on then f:Show() else f:Hide() end end

---------------------------------------------------------------- ElvUI and the plain look
local function elvui()
	if not (N.db and N.db.elvui) then return nil end
	local lib = _G.ElvUI
	if type(lib) ~= "table" then return nil end
	return lib[1]
end

local function skins()
	local E = elvui()
	if not E then return nil end
	local ok, S = pcall(E.GetModule, E, "Skins")
	if ok then return S end
end

local function try(S, name, ...)
	if S and S[name] then pcall(S[name], S, ...) end
end

function N.TextColor()
	if elvui() then return 1, 1, 1 end
	return 0.27, 0.15, 0.05
end

function N.FontPath()
	local E = elvui()
	return E and E.media and E.media.normFont or nil
end

local function setFont(fs, size, flags)
	local path = N.FontPath()
	if path then fs:SetFont(path, size, flags or "") end
end

local function text(parent, size, r, g, b, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	setFont(fs, size)
	if not N.FontPath() then
		local f, _, fl = fs:GetFont()
		fs:SetFont(f or "Fonts\\FRIZQT__.TTF", size, fl)
	end
	local tr, tg, tb = N.TextColor()
	fs:SetTextColor(r or tr, g or tg, b or tb)
	fs:SetJustifyH(justify or "LEFT")
	return fs
end
N.MakeText = text

-- A panel: the parchment and wooden border of the plain look, ElvUI's template under ElvUI.
function N.SkinPanel(f, kind)
	if elvui() and f.SetTemplate then
		f:SetTemplate(kind or "Transparent")
		return
	end
	f:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	if kind == "inner" then
		f:SetBackdropColor(0.88, 0.74, 0.46, 0.95)
		f:SetBackdropBorderColor(0.42, 0.24, 0.1, 1)
	else
		f:SetBackdropColor(0.96, 0.84, 0.58, 0.98)
		f:SetBackdropBorderColor(0.36, 0.2, 0.08, 1)
	end
end

function N.SkinButton(b)
	local S = skins()
	if S then try(S, "HandleButton", b); return end
	b:SetNormalFontObject("GameFontNormal")
	b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	b:SetBackdropColor(0.8, 0.62, 0.34, 1)
	b:SetBackdropBorderColor(0.36, 0.2, 0.08, 1)
	local fs = b:GetFontString()
	if fs then fs:SetTextColor(0.2, 0.1, 0.03) end
	b:SetScript("OnEnter", function(self) self:SetBackdropColor(0.95, 0.78, 0.45, 1) end)
	b:SetScript("OnLeave", function(self) self:SetBackdropColor(0.8, 0.62, 0.34, 1) end)
end

local function button(parent, label, w, h)
	local b = CreateFrame("Button", nil, parent)
	b:SetWidth(w); b:SetHeight(h)
	b:SetNormalFontObject("GameFontNormal")
	b:SetText(label)
	b:SetHighlightFontObject("GameFontHighlight")
	local S = skins()
	if S then try(S, "HandleButton", b) else N.SkinButton(b) end
	if N.FontPath() and b:GetFontString() then b:GetFontString():SetFont(N.FontPath(), 12) end
	return b
end
N.MakeButton = button

local function closeButton(f)
	local b = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)
	local S = skins()
	if S then try(S, "HandleCloseButton", b) end
	return b
end

local function scroll(parent, name, w, h)
	local sf = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
	sf:SetWidth(w); sf:SetHeight(h)
	local content = CreateFrame("Frame", nil, sf)
	content:SetWidth(w - 8); content:SetHeight(10)
	sf:SetScrollChild(content)
	local S = skins()
	local bar = _G[name .. "ScrollBar"]
	if S and bar then try(S, "HandleScrollBar", bar) end
	return sf, content
end

-- Hearts: red for each full heart, rose for a partial one, grey for empty, a smaller grey for those the relationship can't reach yet.
local function heartRow(parent, count, size)
	local row = { hearts = {}, size = size, count = count }
	for i = 1, count do
		local t = parent:CreateTexture(nil, "ARTWORK")
		t:SetTexture(HEART)
		t:SetWidth(size); t:SetHeight(size)
		t:SetPoint("LEFT", parent, "LEFT", (i - 1) * (size + 1), 0)
		row.hearts[i] = t
	end
	return row
end

local function setHearts(row, rec)
	local cap = N.Cap(rec)
	for i, t in ipairs(row.hearts) do
		local have = rec.pts - (i - 1) * N.PTS
		t:SetWidth(row.size); t:SetHeight(row.size)
		if have >= N.PTS then
			t:SetVertexColor(1, 0.18, 0.28); t:SetAlpha(1)
		elseif have > 0 then
			t:SetVertexColor(1, 0.55, 0.6); t:SetAlpha(0.75)
		elseif i <= cap then
			t:SetVertexColor(0.35, 0.3, 0.3); t:SetAlpha(0.8)
		else
			t:SetVertexColor(0.2, 0.2, 0.2); t:SetAlpha(0.35)
			t:SetWidth(row.size * 0.7); t:SetHeight(row.size * 0.7)
		end
	end
end
N.SetHearts = setHearts

-- The first [n] visible letters of [s]; colour escapes count for nothing and a cut colour is closed.
function N.Visible(s, n)
	local out, seen, i, open = {}, 0, 1, false
	local len = #s
	while i <= len and seen < n do
		local c = s:sub(i, i)
		if c == "|" and s:sub(i + 1, i + 1) == "c" then
			out[#out + 1] = s:sub(i, i + 9); i = i + 10; open = true
		elseif c == "|" and s:sub(i + 1, i + 1) == "r" then
			out[#out + 1] = "|r"; i = i + 2; open = false
		else
			out[#out + 1] = c; i = i + 1; seen = seen + 1
		end
	end
	if open then out[#out + 1] = "|r" end
	return table.concat(out)
end

function N.PlainLength(s) return #(s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

---------------------------------------------------------------- reading the unit
local ALLOWED = { Humanoid = true, Undead = true, Demon = true, Giant = true, Dragonkin = true, Elemental = false }

function N.Eligible(unit)
	if not unit or not UnitExists(unit) then return false end
	if UnitIsPlayer(unit) or UnitPlayerControlled(unit) or UnitIsDead(unit) then return false end
	if unit ~= "npc" and not UnitIsFriend("player", unit) then return false end
	local kind = UnitCreatureType(unit)
	if kind and not ALLOWED[kind] and kind ~= UNKNOWN then return false end
	return UnitName(unit) ~= nil
end

local function unitInfo(unit)
	return { zone = GetRealZoneText(), level = UnitLevel(unit), creature = UnitCreatureType(unit) }
end

---------------------------------------------------------------- the dialogue box
local function buildDialogue()
	local f = CreateFrame("Frame", "NonPlayerChatDialog", UIParent)
	f:SetWidth(720); f:SetHeight(190)
	f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 110)
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:EnableMouse(true)
	f:Hide()
	N.SkinPanel(f)
	tinsert(UISpecialFrames, "NonPlayerChatDialog")

	f.portraitFrame = CreateFrame("Frame", nil, f)
	f.portraitFrame:SetWidth(110); f.portraitFrame:SetHeight(110)
	f.portraitFrame:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -16)
	N.SkinPanel(f.portraitFrame, "inner")
	f.portrait = f.portraitFrame:CreateTexture(nil, "ARTWORK")
	f.portrait:SetPoint("TOPLEFT", 6, -6); f.portrait:SetPoint("BOTTOMRIGHT", -6, 6)

	f.name = text(f, 17)
	f.name:SetPoint("TOPLEFT", f.portraitFrame, "BOTTOMLEFT", 0, -6)
	f.name:SetWidth(110); f.name:SetJustifyH("CENTER")

	f.status = text(f, 12)
	f.status:SetPoint("TOP", f.name, "BOTTOM", 0, -2); f.status:SetWidth(110); f.status:SetJustifyH("CENTER")

	f.heartBox = CreateFrame("Frame", nil, f)
	f.heartBox:SetWidth(14 * 14); f.heartBox:SetHeight(14)
	f.heartBox:SetPoint("TOPLEFT", f, "TOPLEFT", 150, -16)
	f.hearts = heartRow(f.heartBox, 14, 14)

	f.gain = text(f, 12, 0.9, 0.2, 0.3)
	f.gain:SetPoint("LEFT", f.heartBox, "RIGHT", 10, 0)

	f.body = text(f, 15)
	f.body:SetPoint("TOPLEFT", f, "TOPLEFT", 150, -42)
	f.body:SetWidth(540); f.body:SetHeight(110)
	f.body:SetJustifyV("TOP")

	f.more = text(f, 12)
	f.more:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 12)
	f.more:SetText("Click to continue")

	closeButton(f)

	f.choices = {}
	f:SetScript("OnMouseUp", function(self) N.Advance() end)
	f:SetScript("OnUpdate", function(self, elapsed)
		if not self.typing then return end
		self.acc = (self.acc or 0) + elapsed * (N.db.speed or 60)
		local shown = floor(self.acc)
		if shown >= self.total then
			self.typing = false
			self.body:SetText(self.page)
			N.PageDone()
		else
			self.body:SetText(N.Visible(self.page, shown))
		end
	end)
	f:SetScript("OnHide", function(self) N.CloseGift(); self.pages = nil end)
	ui.dialog = f
	return f
end

local function choiceButton(i)
	local d = ui.dialog
	local b = d.choices[i]
	if not b then
		b = button(d, "", 300, 26)
		b:SetPoint("BOTTOMLEFT", d, "TOPLEFT", 150, 6 + (i - 1) * 30)
		d.choices[i] = b
	end
	return b
end

local function hideChoices() for _, b in ipairs(ui.dialog.choices) do b:Hide() end end

function N.ShowChoices()
	local d, rec = ui.dialog, N.current
	hideChoices()
	d.more:SetText("")
	if not rec then return end
	local topics = N.Topics(rec)
	topics[#topics + 1] = { key = "bye", label = "Goodbye" }
	for i, topic in ipairs(topics) do
		local b = choiceButton(i)
		b:SetText(topic.label)
		b:SetScript("OnClick", function() N.Talk(topic.key) end)
		b:Show()
	end
end

function N.RefreshDialog()
	local d, rec = ui.dialog, N.current
	if not (d and rec) then return end
	d.name:SetText(rec.name)
	d.status:SetText(N.STATUS_NAME[rec.status])
	setHearts(d.hearts, rec)
end

function N.PageDone()
	local d = ui.dialog
	if d.pages and d.index < #d.pages then
		d.more:SetText("Click to continue")
	else
		N.ShowChoices()
	end
end

function N.ShowPage(i)
	local d = ui.dialog
	d.index = i
	d.page = d.pages[i]
	d.total = N.PlainLength(d.page)
	d.acc = 0
	d.more:SetText("")
	if N.db.typewriter and d.total > 0 then
		d.typing = true
		d.body:SetText("")
	else
		d.typing = false
		d.body:SetText(d.page)
		N.PageDone()
	end
end

-- A click on the box: finish the line, or go to the next.
function N.Advance()
	local d = ui.dialog
	if not d.pages then return end
	if d.typing then
		d.typing = false
		d.body:SetText(d.page)
		N.PageDone()
	elseif d.index < #d.pages then
		N.ShowPage(d.index + 1)
	end
end

function N.Say(pages)
	local d = ui.dialog
	hideChoices()
	d.pages = pages
	N.RefreshDialog()
	d:Show()
	N.ShowPage(1)
end

-- Opens the dialogue with [unit] ("target" or "npc") and starts with [topic].
function N.Start(unit, topic)
	if not N.Eligible(unit) then return end
	if InCombatLockdown() then return end
	local name = UnitName(unit)
	local rec = N.GetRec(name, unitInfo(unit), true)
	N.current, N.unit = rec, unit
	local d = ui.dialog
	SetPortraitTexture(d.portrait, unit)
	d.gain:SetText("")
	N.Talk(topic or "speak")
end

function N.Talk(key)
	local rec = N.current
	if not rec then return end
	if key == "bye" then ui.dialog:Hide(); return end
	if key == "gift" then
		local ok, refuse = N.CanGift(rec)
		if not ok then N.Say(refuse) else N.OpenGift() end
		return
	end
	local before = rec.pts
	local pages, gained = N.Do(key, rec)
	local d = ui.dialog
	if pages and #pages > 0 then N.Say(pages) end
	if gained and gained ~= 0 then d.gain:SetText((gained > 0 and "+" or "") .. gained) else d.gain:SetText("") end
	N.RefreshAll()
end

---------------------------------------------------------------- gifts
local function itemFromBag(bag, slot)
	local link = GetContainerItemLink(bag, slot)
	if not link then return nil end
	local name, _, quality, _, _, itemType, subType, _, equipLoc = GetItemInfo(link)
	if not name then return nil end
	local texture, count, locked = GetContainerItemInfo(bag, slot)
	return { name = name, link = link, quality = quality, itemType = itemType, subType = subType, equipLoc = equipLoc,
		texture = texture, count = count or 1, locked = locked, bag = bag, slot = slot }
end

function N.BagItems()
	local items = {}
	for bag = 0, 4 do
		for slot = 1, (GetContainerNumSlots(bag) or 0) do
			local it = itemFromBag(bag, slot)
			if it and not it.locked then items[#items + 1] = it end
		end
	end
	return items
end

function N.GiveItem(it)
	local rec = N.current
	if not rec then return end
	if GetContainerItemLink(it.bag, it.slot) ~= it.link then return end
	local pages, gained, taken = N.Gift(rec, it)
	if taken then
		ClearCursor()
		if (it.count or 1) > 1 then SplitContainerItem(it.bag, it.slot, 1) else PickupContainerItem(it.bag, it.slot) end
		DeleteCursorItem()
		ClearCursor()
	end
	N.CloseGift()
	N.Say(pages)
	local d = ui.dialog
	if gained and gained ~= 0 then d.gain:SetText((gained > 0 and "+" or "") .. gained) else d.gain:SetText("") end
	N.RefreshAll()
end

StaticPopupDialogs["NPCHAT_GIFT"] = {
	text = "Give %s to %s? The item leaves your bags.",
	button1 = YES, button2 = NO,
	OnAccept = function(self, data) if data then N.GiveItem(data) end end,
	timeout = 0, whileDead = 1, hideOnEscape = 1,
}

local COLS, ROWS, CELL = 8, 5, 40

local function buildGift()
	local g = CreateFrame("Frame", "NonPlayerChatGifts", UIParent)
	g:SetWidth(COLS * CELL + 40); g:SetHeight(ROWS * CELL + 100)
	g:SetPoint("BOTTOM", ui.dialog, "TOP", 0, 80)
	g:SetFrameStrata("FULLSCREEN_DIALOG")
	g:EnableMouse(true)
	g:Hide()
	N.SkinPanel(g)
	g.title = text(g, 14)
	g.title:SetPoint("TOP", g, "TOP", 0, -14)
	g.title:SetText("Choose a gift. It leaves your bags.")
	closeButton(g)
	g.cells = {}
	for i = 1, COLS * ROWS do
		local b = CreateFrame("Button", nil, g)
		b:SetWidth(CELL - 4); b:SetHeight(CELL - 4)
		b:SetPoint("TOPLEFT", g, "TOPLEFT", 20 + ((i - 1) % COLS) * CELL, -40 - floor((i - 1) / COLS) * CELL)
		b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints()
		b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		b.count:SetPoint("BOTTOMRIGHT", -2, 2)
		b:SetScript("OnEnter", function(self)
			if self.item then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetBagItem(self.item.bag, self.item.slot) end
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		b:SetScript("OnClick", function(self)
			local it = self.item
			if not it then return end
			local dlg = StaticPopup_Show("NPCHAT_GIFT", it.link or it.name, N.current and N.current.name or "")
			if dlg then dlg.data = it end
		end)
		g.cells[i] = b
	end
	g.prev = button(g, "<", 30, 22); g.prev:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 20, 14)
	g.next = button(g, ">", 30, 22); g.next:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -20, 14)
	g.pageText = text(g, 12); g.pageText:SetPoint("BOTTOM", g, "BOTTOM", 0, 18)
	g.prev:SetScript("OnClick", function() g.page = max(1, g.page - 1); N.FillGift() end)
	g.next:SetScript("OnClick", function() g.page = g.page + 1; N.FillGift() end)
	ui.gift = g
	return g
end

function N.FillGift()
	local g = ui.gift
	local per = COLS * ROWS
	local pages = max(1, math.ceil(#g.items / per))
	g.page = min(max(1, g.page), pages)
	for i, b in ipairs(g.cells) do
		local it = g.items[(g.page - 1) * per + i]
		b.item = it
		if it then
			b.icon:SetTexture(it.texture); b.icon:Show()
			b.count:SetText((it.count or 1) > 1 and it.count or "")
			b:Show()
		else
			b:Hide()
		end
	end
	g.pageText:SetText(g.page .. " / " .. pages)
end

function N.OpenGift()
	local g = ui.gift or buildGift()
	g.items = N.BagItems()
	g.page = 1
	N.FillGift()
	g:Show()
end

function N.CloseGift() if ui.gift then ui.gift:Hide() end end

---------------------------------------------------------------- the menu
local TABS = { "Relationships", "Quests", "Journal", "Records", "Options" }

local function buildMenu()
	local m = CreateFrame("Frame", "NonPlayerChatMenu", UIParent)
	m:SetWidth(790); m:SetHeight(520)
	m:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	m:SetFrameStrata("DIALOG")
	m:EnableMouse(true); m:SetMovable(true)
	m:RegisterForDrag("LeftButton")
	m:SetScript("OnDragStart", function(self) self:StartMoving() end)
	m:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	m:Hide()
	N.SkinPanel(m)
	tinsert(UISpecialFrames, "NonPlayerChatMenu")
	closeButton(m)

	m.title = text(m, 20)
	m.title:SetPoint("TOP", m, "TOP", 0, -14)
	m.title:SetText("Non-Player Chat")

	m.tabs, m.pages = {}, {}
	for i, label in ipairs(TABS) do
		local b = button(m, label, 120, 26)
		b:SetPoint("TOPLEFT", m, "TOPLEFT", 20 + (i - 1) * 126, -46)
		b:SetScript("OnClick", function() N.SelectTab(i) end)
		m.tabs[i] = b
		local p = CreateFrame("Frame", nil, m)
		p:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -80); p:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", -16, 16)
		p:Hide()
		m.pages[i] = p
	end
	ui.menu = m
	return m
end

local function listRows(parent, content, count, rowH, onClick)
	local rows = {}
	for i = 1, count do
		local r = CreateFrame("Button", nil, content)
		r:SetWidth(content:GetWidth()); r:SetHeight(rowH)
		r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * rowH)
		r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints()
		r.bg:SetTexture("Interface\\Buttons\\WHITE8X8"); r.bg:SetVertexColor(0, 0, 0, 0)
		r.name = text(r, 14); r.name:SetPoint("TOPLEFT", 6, -5)
		r.sub = text(r, 11); r.sub:SetPoint("BOTTOMLEFT", 6, 5)
		r.hbox = CreateFrame("Frame", nil, r); r.hbox:SetWidth(100); r.hbox:SetHeight(9); r.hbox:SetPoint("BOTTOMRIGHT", -6, 6)
		r.hearts = heartRow(r.hbox, 14, 7)
		r:SetScript("OnClick", function(self) onClick(self) end)
		r:Hide()
		rows[i] = r
	end
	return rows
end

local function selectRow(rows, selected)
	for _, r in ipairs(rows) do r.bg:SetVertexColor(0.3, 0.15, 0.05, (r.key and r.key == selected) and 0.35 or 0) end
end

-- Page 1: everyone you have met, and the one you picked.
local function buildSocial(p)
	local sf, content = scroll(p, "NonPlayerChatSocialScroll", 300, 400)
	sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.rows = listRows(p, content, 60, 40, function(self) N.selected = self.key; N.RefreshMenu() end)
	p.content = content
	p.empty = text(p, 13); p.empty:SetPoint("TOPLEFT", sf, "TOPLEFT", 8, -8); p.empty:SetWidth(280); p.empty:SetJustifyV("TOP")
	p.empty:SetText("You have not met anyone yet. Click an NPC in the world and choose Speak, or target one and press the Speak button.")

	local d = CreateFrame("Frame", nil, p)
	d:SetPoint("TOPLEFT", p, "TOPLEFT", 322, 0); d:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
	N.SkinPanel(d, "inner")
	p.detail = d
	d.name = text(d, 20); d.name:SetPoint("TOPLEFT", 16, -14)
	d.status = text(d, 13); d.status:SetPoint("TOPLEFT", d.name, "BOTTOMLEFT", 0, -4)
	d.hbox = CreateFrame("Frame", nil, d); d.hbox:SetWidth(14 * 22); d.hbox:SetHeight(20); d.hbox:SetPoint("TOPLEFT", d.status, "BOTTOMLEFT", 0, -8)
	d.hearts = heartRow(d.hbox, 14, 20)
	d.info = text(d, 13); d.info:SetPoint("TOPLEFT", d.hbox, "BOTTOMLEFT", 0, -12); d.info:SetWidth(430); d.info:SetJustifyV("TOP")
	d.quest = text(d, 13, 0.1, 0.45, 0.1); d.quest:SetPoint("BOTTOMLEFT", 16, 56); d.quest:SetWidth(430); d.quest:SetJustifyV("BOTTOM")
	d.track = button(d, "Track quest", 120, 26); d.track:SetPoint("BOTTOMLEFT", 16, 16)
	d.track:SetScript("OnClick", function()
		N.cdb.tracked = (N.cdb.tracked ~= N.selected) and N.selected or nil
		N.RefreshAll()
	end)
	d.talk = button(d, "Speak to target", 130, 26); d.talk:SetPoint("LEFT", d.track, "RIGHT", 10, 0)
	d.talk:SetScript("OnClick", function() NonPlayerChat_TalkToTarget() end)
	d.breakup = button(d, "End relationship", 130, 26); d.breakup:SetPoint("BOTTOMRIGHT", -16, 16)
	d.breakup:SetScript("OnClick", function()
		local rec = N.cdb.npcs[N.selected or ""]
		if rec then local dlg = StaticPopup_Show("NPCHAT_BREAKUP", rec.name); if dlg then dlg.data = rec.name end end
	end)
end

StaticPopupDialogs["NPCHAT_BREAKUP"] = {
	text = "End your relationship with %s? You will stay friends, and the story starts again at Courting.",
	button1 = YES, button2 = NO,
	OnAccept = function(self, data)
		local rec = N.cdb.npcs[data or ""]
		if rec then N.BreakUp(rec); N.RefreshAll() end
	end,
	timeout = 0, whileDead = 1, hideOnEscape = 1,
}

local function describeRec(rec)
	local prefs = {}
	for kind, how in pairs(rec.known) do prefs[#prefs + 1] = (how == "love" and "Loves " or how == "like" and "Likes " or how == "hate" and "Dislikes " or "Neutral about ") .. kind end
	table.sort(prefs)
	local lines = {
		"Birthday: " .. N.BirthdayText(rec.name) .. "     Manner: " .. N.Personality(rec.name),
		"Met in " .. (rec.zone or "Azeroth") .. (rec.level and (", level " .. rec.level) or "") .. " on " .. date("%b %d, %Y", rec.first),
		"Talks: " .. rec.talks .. "   Flirts: " .. rec.flirts .. "   Gifts: " .. rec.gifts,
		(#prefs > 0) and ("Known tastes: " .. table.concat(prefs, "; ")) or "Known tastes: none yet. Gifts show what they like.",
	}
	if rec.status == "engaged" and rec.engagedAt then
		local left = rec.engagedAt + N.WEDDING_WAIT - N.Now()
		lines[#lines + 1] = left > 0 and ("Wedding preparations: " .. N.Duration(left) .. " left") or "The wedding is ready: choose Marry."
	end
	if rec.marriedAt then lines[#lines + 1] = "Married on " .. date("%b %d, %Y", rec.marriedAt) end
	return table.concat(lines, "\n")
end

function N.RefreshSocial()
	local p = ui.menu.pages[1]
	local list = N.Sorted()
	if not N.selected and list[1] then N.selected = list[1].name end
	for i, r in ipairs(p.rows) do
		local rec = list[i]
		if rec then
			r.key = rec.name
			r.name:SetText(rec.name)
			r.sub:SetText(N.STATUS_NAME[rec.status])
			setHearts(r.hearts, rec)
			r:Show()
		else
			r.key = nil; r:Hide()
		end
	end
	selectRow(p.rows, N.selected)
	p.content:SetHeight(max(10, #list * 40))
	show(p.empty, #list == 0)
	local rec = N.cdb.npcs[N.selected or ""]
	show(p.detail, rec ~= nil)
	if rec then
		local d = p.detail
		d.name:SetText(rec.name)
		d.status:SetText(N.STATUS_NAME[rec.status] .. "  -  " .. N.Hearts(rec) .. " of " .. N.Cap(rec) .. " hearts at most for now")
		setHearts(d.hearts, rec)
		d.info:SetText(describeRec(rec))
		local q = N.QuestInfo(rec)
		d.quest:SetText(q and ("Quest: " .. q.title) or "Their story is told.")
		d.track:SetText(N.cdb.tracked == rec.name and "Stop tracking" or "Track quest")
		show(d.track, q ~= nil)
		show(d.breakup, rec.status == "dating" or rec.status == "engaged" or rec.status == "married")
	end
end

-- Page 2: quests, one for each person, and the steps of the open one.
local function buildQuests(p)
	local sf, content = scroll(p, "NonPlayerChatQuestScroll", 300, 400)
	sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.rows = listRows(p, content, 60, 40, function(self) N.selectedQuest = self.key; N.RefreshMenu() end)
	p.content = content
	p.empty = text(p, 13); p.empty:SetPoint("TOPLEFT", sf, "TOPLEFT", 8, -8); p.empty:SetWidth(280); p.empty:SetJustifyV("TOP")
	p.empty:SetText("No quests yet. Speak with an NPC to begin their story.")
	local d = CreateFrame("Frame", nil, p)
	d:SetPoint("TOPLEFT", p, "TOPLEFT", 322, 0); d:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", 0, 0)
	N.SkinPanel(d, "inner")
	p.detail = d
	d.title = text(d, 19); d.title:SetPoint("TOPLEFT", 16, -14); d.title:SetWidth(430)
	d.npc = text(d, 12); d.npc:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
	d.body = text(d, 13); d.body:SetPoint("TOPLEFT", d.npc, "BOTTOMLEFT", 0, -12); d.body:SetWidth(430); d.body:SetJustifyV("TOP")
	d.goals = text(d, 14); d.goals:SetPoint("TOPLEFT", d.body, "BOTTOMLEFT", 0, -20); d.goals:SetWidth(430); d.goals:SetJustifyV("TOP")
	d.chain = text(d, 12); d.chain:SetPoint("BOTTOMLEFT", 16, 54); d.chain:SetWidth(430); d.chain:SetJustifyV("BOTTOM")
	d.track = button(d, "Track quest", 120, 26); d.track:SetPoint("BOTTOMLEFT", 16, 16)
	d.track:SetScript("OnClick", function()
		N.cdb.tracked = (N.cdb.tracked ~= N.selectedQuest) and N.selectedQuest or nil
		N.RefreshAll()
	end)
end

function N.RefreshQuests()
	local p = ui.menu.pages[2]
	local list = {}
	for _, rec in ipairs(N.Sorted()) do list[#list + 1] = rec end
	table.sort(list, function(a, b)
		local ad, bd = (a.step >= N.LAST_STEP) and 1 or 0, (b.step >= N.LAST_STEP) and 1 or 0
		if ad ~= bd then return ad < bd end
		return a.name < b.name
	end)
	if not N.selectedQuest and list[1] then N.selectedQuest = list[1].name end
	for i, r in ipairs(p.rows) do
		local rec = list[i]
		if rec then
			r.key = rec.name
			r.name:SetText(rec.name)
			local q = N.QuestInfo(rec)
			r.sub:SetText(q and (q.step .. "/" .. #N.Quests .. "  " .. q.title) or "Complete")
			for _, h in ipairs(r.hearts.hearts) do h:Hide() end
			r:Show()
		else
			r.key = nil; r:Hide()
		end
	end
	selectRow(p.rows, N.selectedQuest)
	p.content:SetHeight(max(10, #list * 40))
	show(p.empty, #list == 0)
	local rec = N.cdb.npcs[N.selectedQuest or ""]
	show(p.detail, rec ~= nil)
	if rec then
		local d = p.detail
		local q = N.QuestInfo(rec)
		if q then
			d.title:SetText(q.title)
			d.npc:SetText("For " .. rec.name .. "  -  step " .. q.step .. " of " .. #N.Quests)
			d.body:SetText(q.text)
			local goals = {}
			for _, o in ipairs(q.objectives) do goals[#goals + 1] = (o.done and "|cff2f9a2f[x]|r " or "|cff8a5a1e[ ]|r ") .. o.text end
			d.goals:SetText(table.concat(goals, "\n"))
			d.track:SetText(N.cdb.tracked == rec.name and "Stop tracking" or "Track quest")
			d.track:Show()
		else
			d.title:SetText("The story of " .. rec.name)
			d.npc:SetText("All " .. #N.Quests .. " steps done")
			d.body:SetText("From the first hello to the last vow, this story is told.")
			d.goals:SetText("")
			d.track:Hide()
		end
		local chain = {}
		for i, Q in ipairs(N.Quests) do
			chain[#chain + 1] = (i < rec.step and "|cff2f9a2f" or i == rec.step and "|cffd89a00" or "|cff888888") .. i .. ". " .. Q.title .. "|r"
		end
		d.chain:SetText(table.concat(chain, "   "))
	end
end

-- Pages 3 and 4: plain text.
local function buildTextPage(p, name)
	local sf, content = scroll(p, name, 730, 400)
	sf:SetPoint("TOPLEFT", p, "TOPLEFT", 0, 0)
	p.fs = text(content, 13)
	p.fs:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -6)
	p.fs:SetWidth(700); p.fs:SetJustifyV("TOP")
	p.content = content
end

function N.RefreshJournal()
	local p = ui.menu.pages[3]
	local out = {}
	for _, e in ipairs(N.cdb.log) do out[#out + 1] = "|cff8a5a1e" .. date("%b %d %H:%M", e.t) .. "|r  " .. e.text end
	p.fs:SetText(#out > 0 and table.concat(out, "\n") or "Nothing has happened yet.")
	p.content:SetHeight(max(10, p.fs:GetHeight() + 14))
end

local STATS = { { "met", "People met" }, { "talks", "Conversations" }, { "friends", "Friends made" }, { "flirts", "Flirts" },
	{ "gifts", "Gifts given" }, { "hearts", "Hearts earned" }, { "quests", "Quests completed" }, { "romance", "Courtships begun" },
	{ "weddings", "Weddings" }, { "breakups", "Partings" } }

function N.RefreshRecords()
	local p = ui.menu.pages[4]
	local out = { "|cffd89a00Records|r", "" }
	for _, s in ipairs(STATS) do out[#out + 1] = s[2] .. ": " .. (N.cdb.stats[s[1]] or 0) end
	local partner, prec = N.Partner()
	out[#out + 1] = ""
	out[#out + 1] = partner and ("Partner: " .. partner .. " (" .. N.STATUS_NAME[prec.status] .. ")") or "Partner: none"
	local friends = {}
	for _, rec in ipairs(N.Sorted()) do
		if N.StatusAtLeast(rec, "friend") then friends[#friends + 1] = rec.name .. " (" .. N.Hearts(rec) .. ")" end
	end
	out[#out + 1] = "Friends: " .. (#friends > 0 and table.concat(friends, ", ") or "none yet")
	p.fs:SetText(table.concat(out, "\n"))
	p.content:SetHeight(max(10, p.fs:GetHeight() + 14))
end

-- Page 5: options.
local function checkbox(p, key, label, y, onChange)
	local c = CreateFrame("CheckButton", "NonPlayerChatOpt_" .. key, p, "UICheckButtonTemplate")
	c:SetPoint("TOPLEFT", p, "TOPLEFT", 10, y)
	local fs = _G["NonPlayerChatOpt_" .. key .. "Text"]
	if fs then
		fs:SetText(label)
		local r, g, b = N.TextColor(); fs:SetTextColor(r, g, b)
	end
	c:SetScript("OnClick", function(self)
		N.db[key] = self:GetChecked() and true or false
		if onChange then onChange() end
	end)
	local S = skins()
	if S then try(S, "HandleCheckBox", c) end
	p.checks = p.checks or {}
	p.checks[key] = c
end

local function buildOptions(p)
	checkbox(p, "typewriter", "Type out the words letter by letter", -4)
	checkbox(p, "targetButton", "Show a Speak button when I target someone", -34, function() N.UpdateTargetButton() end)
	checkbox(p, "gossip", "Add Speak, Befriend and Flirt to NPCs' gossip windows", -64)
	checkbox(p, "tracker", "Show the quest tracker", -94, function() N.RefreshTracker() end)
	checkbox(p, "minimap", "Show the minimap button", -124, function() N.UpdateMinimap() end)
	checkbox(p, "elvui", "Use ElvUI's look when ElvUI is loaded (reload to apply)", -154)
	p.speed = CreateFrame("Slider", "NonPlayerChatOptSpeed", p, "OptionsSliderTemplate")
	p.speed:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -210)
	p.speed:SetWidth(260); p.speed:SetMinMaxValues(20, 200); p.speed:SetValueStep(10)
	_G["NonPlayerChatOptSpeedLow"]:SetText("Slow"); _G["NonPlayerChatOptSpeedHigh"]:SetText("Fast")
	p.speed:SetScript("OnValueChanged", function(self, v)
		N.db.speed = floor(v)
		_G["NonPlayerChatOptSpeedText"]:SetText("Typing speed: " .. floor(v) .. " letters a second")
	end)
	local S = skins()
	if S then try(S, "HandleSliderFrame", p.speed) end
	p.note = text(p, 12); p.note:SetPoint("TOPLEFT", p, "TOPLEFT", 16, -270); p.note:SetWidth(700); p.note:SetJustifyV("TOP")
	p.note:SetText("Commands: /npchat (menu), /npchat talk (speak to your target), /npchat track, /npchat reset (forget everyone).\n"
		.. "Key bindings are under Key Bindings > AddOns > Non-Player Chat.\n"
		.. "Gifts: an herb is a bouquet, a finger item of uncommon quality or better is a ring. Everything else is judged by its kind.")
end

function N.RefreshOptions()
	local p = ui.menu.pages[5]
	for key, c in pairs(p.checks) do c:SetChecked(N.db[key] and true or false) end
	p.speed:SetValue(N.db.speed or 60)
end

function N.SelectTab(i)
	local m = ui.menu
	N.tab = i
	for k, page in ipairs(m.pages) do
		show(page, k == i)
		local fs = m.tabs[k]:GetFontString()
		if fs then if k == i then fs:SetTextColor(1, 0.9, 0.3) else local r, g, b = N.TextColor(); if elvui() then fs:SetTextColor(1, 1, 1) else fs:SetTextColor(0.2, 0.1, 0.03) end end end
	end
	N.RefreshMenu()
end

function N.RefreshMenu()
	local m = ui.menu
	if not (m and m:IsShown()) then return end
	local i = N.tab or 1
	if i == 1 then N.RefreshSocial() elseif i == 2 then N.RefreshQuests() elseif i == 3 then N.RefreshJournal()
	elseif i == 4 then N.RefreshRecords() else N.RefreshOptions() end
end

function N.ToggleMenu()
	local m = ui.menu
	if m:IsShown() then m:Hide() else m:Show(); N.SelectTab(N.tab or 1) end
end

---------------------------------------------------------------- the tracker
local function buildTracker()
	local t = CreateFrame("Frame", "NonPlayerChatTracker", UIParent)
	t:SetWidth(240); t:SetHeight(80)
	t:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -40, -220)
	t:SetMovable(true); t:EnableMouse(true)
	t:RegisterForDrag("LeftButton")
	t:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self:StartMoving() end end)
	t:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	t:SetScript("OnMouseUp", function(self, b) if b == "RightButton" then N.cdb.tracked = nil; N.RefreshAll() end end)
	N.SkinPanel(t, "inner")
	t.title = text(t, 13, 1, 0.82, 0)
	t.title:SetPoint("TOPLEFT", 10, -8); t.title:SetWidth(220)
	t.body = text(t, 12, 1, 1, 1)
	t.body:SetPoint("TOPLEFT", t.title, "BOTTOMLEFT", 0, -4); t.body:SetWidth(220); t.body:SetJustifyV("TOP")
	t.title:SetTextColor(1, 0.82, 0); t.body:SetTextColor(1, 1, 1)
	if not elvui() then t:SetBackdropColor(0.12, 0.07, 0.03, 0.8) end
	t:Hide()
	ui.tracker = t
end

function N.RefreshTracker()
	local t = ui.tracker
	if not t then return end
	local rec = N.db.tracker and N.cdb.tracked and N.cdb.npcs[N.cdb.tracked]
	local q = rec and N.QuestInfo(rec)
	if not q then t:Hide(); return end
	t.title:SetText(q.title .. " - " .. rec.name)
	local lines = {}
	for _, o in ipairs(q.objectives) do lines[#lines + 1] = (o.done and "|cff55ff55" or "|cffffffff") .. "- " .. o.text .. "|r" end
	t.body:SetText(table.concat(lines, "\n"))
	t:SetHeight(max(40, t.title:GetHeight() + t.body:GetHeight() + 24))
	t:Show()
end

---------------------------------------------------------------- the button at the target
local function buildTargetButton()
	local b = button(UIParent, "Speak", 70, 22)
	b:SetFrameStrata("HIGH")
	b:Hide()
	b:SetScript("OnClick", function() N.Start("target", "speak") end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		local rec = N.cdb.npcs[UnitName("target") or ""]
		GameTooltip:SetText(rec and (rec.name .. ": " .. N.STATUS_NAME[rec.status]) or "Talk")
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	local anchor = _G.ElvUF_Target or _G.TargetFrame
	b:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 4)
	local acc = 0
	b:SetScript("OnUpdate", function(self, el)
		acc = acc + el
		if acc > 0.4 then acc = 0; N.UpdateTargetButton() end
	end)
	b.watch = CreateFrame("Frame")
	ui.targetButton = b
end

function N.UpdateTargetButton()
	local b = ui.targetButton
	if not b then return end
	local on = N.db.targetButton and N.Eligible("target") and not InCombatLockdown() and CheckInteractDistance("target", 3)
	if on then
		local rec = N.cdb.npcs[UnitName("target")]
		b:SetText(rec and "Speak" or "Speak")
		b:Show()
	else
		b:Hide()
	end
end

-- The target button needs to hear target changes even while hidden, so a tiny watcher owns the event.
local function buildWatcher()
	local w = CreateFrame("Frame")
	w:RegisterEvent("PLAYER_TARGET_CHANGED")
	w:RegisterEvent("PLAYER_REGEN_DISABLED")
	w:RegisterEvent("PLAYER_REGEN_ENABLED")
	w:SetScript("OnEvent", function(self, event)
		if event == "PLAYER_REGEN_DISABLED" then
			if ui.dialog:IsShown() then ui.dialog:Hide() end
			if ui.targetButton then ui.targetButton:Hide() end
		else
			N.UpdateTargetButton()
		end
	end)
	-- the button is hidden when nothing is targeted, so its own OnUpdate does not run: poll from here as well
	local acc = 0
	w:SetScript("OnUpdate", function(self, el)
		acc = acc + el
		if acc > 0.5 then acc = 0; N.UpdateTargetButton() end
	end)
	ui.watcher = w
end

---------------------------------------------------------------- the minimap button
local function buildMinimap()
	local b = CreateFrame("Button", "NonPlayerChatMinimapButton", Minimap)
	b:SetWidth(31); b:SetHeight(31)
	b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
	local icon = b:CreateTexture(nil, "BACKGROUND")
	icon:SetTexture(HEART); icon:SetWidth(20); icon:SetHeight(20); icon:SetPoint("CENTER", 0, 0)
	icon:SetVertexColor(1, 0.25, 0.35)
	local border = b:CreateTexture(nil, "OVERLAY")
	border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	border:SetWidth(53); border:SetHeight(53); border:SetPoint("TOPLEFT")
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnClick", function() N.ToggleMenu() end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:SetText("Non-Player Chat")
		GameTooltip:AddLine("Click: relationships and quests. Drag: move.", 1, 1, 1)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b:SetScript("OnDragStart", function(self)
		self:SetScript("OnUpdate", function()
			local mx, my = Minimap:GetCenter()
			local cx, cy = GetCursorPosition()
			local s = Minimap:GetEffectiveScale()
			N.db.minimapAngle = math.deg((math.atan2 or math.atan)(cy / s - my, cx / s - mx)) % 360
			N.PlaceMinimap()
		end)
	end)
	b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
	ui.minimap = b
end

function N.PlaceMinimap()
	local b = ui.minimap
	if not b then return end
	local a = math.rad(N.db.minimapAngle or 200)
	b:ClearAllPoints()
	b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end

function N.UpdateMinimap()
	if not ui.minimap then return end
	N.PlaceMinimap()
	show(ui.minimap, N.db.minimap)
end

---------------------------------------------------------------- the gossip window
local function gossipTopics(rec)
	-- Speak always; Befriend and Flirt where the story has got that far.
	local out = {}
	for _, t in ipairs(N.Topics(rec)) do
		if t.key == "speak" or t.key == "befriend" or t.key == "flirt" or t.key == "marry" then out[#out + 1] = t end
	end
	return out
end

local function hookGossip()
	if not (GossipFrame and GossipFrameUpdate) then return end
	local function clicked(self, ...)
		if self.npchatKey then
			N.Start("npc", self.npchatKey)
			return
		end
		return self.npchatOriginal(self, ...)
	end
	local wrapped = {}
	local function wrap(i)
		local b = _G["GossipTitleButton" .. i]
		if b and not wrapped[i] then
			wrapped[i] = true
			b.npchatOriginal = b:GetScript("OnClick")
			b:SetScript("OnClick", clicked)
		end
		return b
	end
	hooksecurefunc("GossipFrameUpdate", function()
		local max = NUMGOSSIPBUTTONS or 32
		for i = 1, max do local b = wrap(i); if b then b.npchatKey = nil end end
		if not N.db.gossip or not N.Eligible("npc") then return end
		local rec = N.GetRec(UnitName("npc"), unitInfo("npc"), false)
		local fake = rec or { name = UnitName("npc"), status = "stranger", step = 1, talks = 0, pts = 0 }
		local topics = gossipTopics(fake)
		local index = 1
		while index <= max and _G["GossipTitleButton" .. index] and _G["GossipTitleButton" .. index]:IsShown() do index = index + 1 end
		local prev = index > 1 and _G["GossipTitleButton" .. (index - 1)] or nil
		for _, topic in ipairs(topics) do
			local b = wrap(index)
			if not b or index > max then break end
			b:SetText("|cffff6688[" .. topic.label .. "]|r")
			b:SetID(0)
			b.type = nil
			b.npchatKey = topic.key
			local icon = _G["GossipTitleButton" .. index .. "GossipIcon"]
			if icon then icon:SetTexture("Interface\\GossipFrame\\GossipGossipIcon") end
			b:SetHeight(b:GetTextHeight() + 2)
			b:ClearAllPoints()
			if prev then b:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, 0) else b:SetPoint("TOPLEFT", GossipGreetingText, "BOTTOMLEFT", -10, -20) end
			b:Show()
			prev = b
			index = index + 1
		end
		if prev and GossipSpacerFrame then GossipSpacerFrame:ClearAllPoints(); GossipSpacerFrame:SetPoint("TOP", prev, "BOTTOM", 0, 0) end
	end)
end

---------------------------------------------------------------- slash commands, bindings, events
function NonPlayerChat_Toggle() if ui.menu then N.ToggleMenu() end end

function NonPlayerChat_TalkToTarget()
	if not ui.dialog then return end
	if N.Eligible("target") then N.Start("target", "speak")
	else print("|cffff6688Non-Player Chat:|r target a friendly person first.") end
end

BINDING_HEADER_NPCHAT = "Non-Player Chat"
BINDING_NAME_NPCHAT_TOGGLE = "Open Non-Player Chat"
BINDING_NAME_NPCHAT_TALK = "Speak to target"

local function say(msg) print("|cffff6688Non-Player Chat:|r " .. msg) end

local function slash(msg)
	local cmd, rest = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	if cmd == "" or cmd == "menu" then NonPlayerChat_Toggle()
	elseif cmd == "talk" or cmd == "speak" then NonPlayerChat_TalkToTarget()
	elseif cmd == "track" then
		local rec = N.cdb.npcs[UnitName("target") or ""]
		if rec and N.QuestInfo(rec) then N.cdb.tracked = rec.name; N.RefreshAll(); say("tracking " .. rec.name .. ".") else say("target someone you have met.") end
	elseif cmd == "reset" then
		if rest == "yes" then NonPlayerChatCharDB = nil; N.InitDB(); N.selected, N.selectedQuest = nil, nil; N.RefreshAll(); say("everyone forgot you.")
		else say("this forgets every relationship and quest. Type /npchat reset yes to do it.") end
	elseif cmd == "dev" then
		-- for testing the story: /npchat dev hearts 12, /npchat dev wait, /npchat dev zone, /npchat dev gift
		local rec = N.cdb.npcs[UnitName("target") or ""]
		if not rec then say("target someone you have met."); return end
		local sub, arg = rest:match("^(%S*)%s*(.-)$")
		if sub == "hearts" then N.DevHearts(rec, tonumber(arg) or 0)
		elseif sub == "wait" then N.DevWait(rec)
		elseif sub == "zone" then if rec.errandZone then N.OnZone(rec.errandZone) end
		elseif sub == "day" then rec.pointDay = nil; rec.giftWeek = nil end
		N.RefreshAll(); say("done.")
	else say("/npchat, /npchat talk, /npchat track, /npchat reset") end
end

function N.RefreshAll()
	N.RefreshDialog()
	N.RefreshMenu()
	N.RefreshTracker()
	N.UpdateTargetButton()
end

function N.OnNews(text)
	say(text)
	if UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.82, 0) end
	N.RefreshAll()
end

function N.BuildAll()
	buildDialogue()
	local m = buildMenu()
	buildSocial(m.pages[1])
	buildQuests(m.pages[2])
	buildTextPage(m.pages[3], "NonPlayerChatJournalScroll")
	buildTextPage(m.pages[4], "NonPlayerChatRecordsScroll")
	buildOptions(m.pages[5])
	buildTracker()
	buildTargetButton()
	buildWatcher()
	buildMinimap()
	hookGossip()
	N.UpdateMinimap()
	N.SelectTab(1)
	N.RefreshTracker()
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("GOSSIP_CLOSED")
events:SetScript("OnEvent", function(self, event, arg)
	if event == "ADDON_LOADED" then
		if arg ~= ADDON then return end
		N.InitDB()
		SLASH_NPCHAT1 = "/npchat"; SLASH_NPCHAT2 = "/npcchat"; SLASH_NPCHAT3 = "/npc"
		SlashCmdList["NPCHAT"] = slash
	elseif event == "PLAYER_LOGIN" then
		local ok, err = pcall(N.BuildAll)
		if not ok then say("could not build its windows: " .. tostring(err)) end
	elseif event == "GOSSIP_CLOSED" then
		if ui.dialog and ui.dialog:IsShown() and N.unit == "npc" then ui.dialog:Hide() end
	else
		N.OnZone(GetRealZoneText())
	end
end)
