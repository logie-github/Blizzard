-- Builds every screen of Non-Player Chat against a stand-in for the game's frames and clicks through them, plain and with ElvUI.
local ROOT = ROOT
unpack = unpack or table.unpack
function loadstring(s) return load(s) end
local errors = 0
local function check(c, m) if not c then errors = errors + 1; print("FAIL: " .. m) end end

local function run(withElv)
	-- ------------------------------------------------ the game
	local frames, events = {}, {}
	local calls = { skin = {} }
	local function obj(kind, name)
		local o = { __kind = kind, __name = name, scripts = {}, shown = false, text = "", checked = false, value = 0, events = {}, children = {} }
		return setmetatable(o, { __index = function(t, k)
			if type(k) ~= "string" or not k:match("^%u") then return nil end
			return function(self, ...) return nil end
		end })
	end
	local methods = {}
	local function newframe(kind, name, parent, template)
		local o = obj(kind, name)
		o.parent = parent
		for k, v in pairs(methods) do rawset(o, k, v) end
		if name then
			_G[name] = o
			for _, suf in ipairs({ "ScrollBar", "Text", "Low", "High", "GossipIcon" }) do _G[name .. suf] = newframe("Aux", nil, o) end
		end
		frames[#frames + 1] = o
		return o
	end
	function methods.Show(s) s.shown = true; if s.scripts.OnShow then s.scripts.OnShow(s) end end
	function methods.Hide(s) if s.shown and s.scripts.OnHide then s.scripts.OnHide(s) end; s.shown = false end
	function methods.IsShown(s) return s.shown end
	function methods.IsVisible(s) return s.shown end
	function methods.SetScript(s, n, f) s.scripts[n] = f end
	function methods.GetScript(s, n) return s.scripts[n] end
	function methods.HookScript(s, n, f) s.scripts[n] = f end
	function methods.SetText(s, t) s.text = t end
	function methods.GetText(s) return s.text end
	function methods.GetStringHeight(s) return 40 end
	function methods.GetTextHeight(s) return 14 end
	function methods.GetHeight(s) return 20 end
	function methods.GetWidth(s) return 100 end
	function methods.GetFont(s) return "Fonts\\FRIZQT__.TTF", 12, "" end
	function methods.GetChecked(s) return s.checked end
	function methods.SetChecked(s, v) s.checked = v end
	function methods.SetValue(s, v) s.value = v; if s.scripts.OnValueChanged then s.scripts.OnValueChanged(s, v) end end
	function methods.GetFontString(s) s.fs = s.fs or newframe("FontString", nil, s); return s.fs end
	function methods.CreateFontString(s) return newframe("FontString", nil, s) end
	function methods.CreateTexture(s) return newframe("Texture", nil, s) end
	function methods.RegisterEvent(s, e) events[e] = events[e] or {}; table.insert(events[e], s) end
	function methods.SetBackdrop(s) s.backdrop = true end
	function methods.GetCenter(s) return 100, 100 end
	function methods.GetEffectiveScale(s) return 1 end
	function methods.GetName(s) return s.__name end

	CreateFrame = function(kind, name, parent, template) return newframe(kind, name, parent, template) end
	UIParent, Minimap = newframe("Frame", "UIParent"), newframe("Frame", "Minimap")
	TargetFrame = newframe("Frame", "TargetFrame")
	GameTooltip = newframe("Frame", "GameTooltip")
	UIErrorsFrame = newframe("Frame", "UIErrorsFrame"); UIErrorsFrame.msgs = {}
	function UIErrorsFrame:AddMessage(m) table.insert(self.msgs, m) end
	UISpecialFrames = {}; tinsert = table.insert; SlashCmdList = {}
	YES, NO, UNKNOWN = "Yes", "No", "Unknown"
	StaticPopupDialogs = {}
	local lastPopup
	function StaticPopup_Show(which, a, b) lastPopup = { which = which, a = a, b = b }; return lastPopup end
	function hooksecurefunc(name, fn) local orig = _G[name]; _G[name] = function(...) local r = orig(...); fn(...); return r end end
	function InCombatLockdown() return false end
	function CheckInteractDistance() return true end
	function SetPortraitTexture() end
	function GetCursorPosition() return 100, 100 end
	function IsShiftKeyDown() return false end
	local printed = {}; print = function(...) printed[#printed + 1] = table.concat({ ... }, " ") end
	function GetRealZoneText() return _G.__zone or "Elwynn Forest" end
	function GetGameTime() return 12, 0 end
	function UnitName(u) if u == "player" then return "Tester" end; return _G.__npc end
	function UnitRace() return "Human" end; function UnitClass() return "Paladin" end; function UnitFactionGroup() return "Alliance" end
	function UnitExists(u) return u ~= "mouseover" end
	function UnitIsPlayer() return false end; function UnitPlayerControlled() return false end
	function UnitIsDead() return false end; function UnitIsFriend() return true end
	function UnitCreatureType() return "Humanoid" end; function UnitLevel() return 12 end
	local clock, day = 5000000, 1
	function time() return clock end
	function date(f, t)
		if f == "%Y-%m-%d" then return string.format("2026-12-%02d", day) elseif f == "%Y-%W" then return "2026-48" end
		if f == "%m" then return "03" elseif f == "%d" then return "09" end
		return "Dec 01, 2026"
	end
	_G.__npc = "Innkeeper Ella"
	-- bags
	local bags = { [0] = { { link = "|cffffffff|Hitem:1|h[Peacebloom]|h|r", name = "Peacebloom", q = 1, t = "Trade Goods", st = "Herb", c = 5 },
		{ link = "|cffffffff|Hitem:2|h[Silver Ring]|h|r", name = "Silver Ring", q = 2, t = "Armor", st = "Miscellaneous", loc = "INVTYPE_FINGER", c = 1 } } }
	function GetContainerNumSlots(b) return b == 0 and 2 or 0 end
	function GetContainerItemLink(b, s) local it = bags[b] and bags[b][s]; return it and it.link end
	function GetContainerItemInfo(b, s) local it = bags[b] and bags[b][s]; if it then return "icon", it.c, false, it.q end end
	function GetItemInfo(link) for _, it in pairs(bags[0]) do if it.link == link then return it.name, link, it.q, 1, 1, it.t, it.st, 1, it.loc end end end
	local deleted = 0
	function ClearCursor() end
	function SplitContainerItem(b, s, n) bags[b][s].c = bags[b][s].c - n; _G.__cursor = true end
	function PickupContainerItem(b, s) bags[b][s] = nil; _G.__cursor = true end
	function DeleteCursorItem() if _G.__cursor then deleted = deleted + 1 end; _G.__cursor = false end
	-- gossip
	NUMGOSSIPBUTTONS = 32
	GossipFrame = newframe("Frame", "GossipFrame"); GossipGreetingText = newframe("FontString", "GossipGreetingText")
	GossipSpacerFrame = newframe("Frame", "GossipSpacerFrame")
	for i = 1, 32 do local b = newframe("Button", "GossipTitleButton" .. i); b.scripts.OnClick = function() b.orig = true end end
	function GossipFrameUpdate() for i = 1, 32 do _G["GossipTitleButton" .. i]:Hide() end; _G.GossipTitleButton1:Show(); _G.GossipTitleButton1:SetText("Real option") end
	if withElv then
		local S = {}
		for _, n in ipairs({ "HandleButton", "HandleCloseButton", "HandleScrollBar", "HandleCheckBox", "HandleSliderFrame" }) do S[n] = function(self, f) calls.skin[n] = (calls.skin[n] or 0) + 1 end end
		local E = { media = { normFont = "Fonts\\ARIALN.TTF" } }
		function E:GetModule(n) return S end
		ElvUI = { E }
		methods.SetTemplate = function(s, t) calls.skin.template = (calls.skin.template or 0) + 1 end
		ElvUF_Target = newframe("Frame", "ElvUF_Target")
	end

	-- ------------------------------------------------ load the add-on
	local N = {}
	for _, f in ipairs({ "Data", "Core", "UI" }) do assert(loadfile(ROOT .. "/" .. f .. ".lua"))("NonPlayerChat", N) end
	local function fire(ev, ...) for _, fr in ipairs(events[ev] or {}) do if fr.scripts.OnEvent then fr.scripts.OnEvent(fr, ev, ...) end end end
	fire("ADDON_LOADED", "Other")
	fire("ADDON_LOADED", "NonPlayerChat")
	check(N.db and N.cdb, "db made")
	fire("PLAYER_LOGIN")
	check(N.ui.dialog and N.ui.menu and N.ui.targetButton and N.ui.tracker and N.ui.minimap, (printed[1] or "") .. " all windows built (" .. (withElv and "elv" or "plain") .. ")")
	if withElv then check((calls.skin.HandleButton or 0) > 5 and (calls.skin.template or 0) > 3 and calls.skin.HandleScrollBar and calls.skin.HandleCheckBox and calls.skin.HandleSliderFrame, "ElvUI skinned") end

	-- ------------------------------------------------ the target button and the dialogue
	if not N.ui.targetButton then error(table.concat(printed, " | ")) end
	local tb = N.ui.targetButton
	N.UpdateTargetButton()
	check(tb.shown, "target button shown for a friendly humanoid")
	tb.scripts.OnClick(tb)
	local d = N.ui.dialog
	check(d.shown and d.pages and #d.pages >= 2, "dialogue opens with pages")
	check(N.cdb.npcs["Innkeeper Ella"] ~= nil, "npc recorded")
	-- typewriter finishes, click through, choices come
	local function finish()
		for i = 1, 40 do
			if d.typing then d.scripts.OnUpdate(d, 1) end
			if d.index < #d.pages and not d.typing then d.scripts.OnMouseUp(d) end
		end
		d.scripts.OnUpdate(d, 1)
	end
	finish()
	check(d.choices[1] and d.choices[1].shown and d.choices[1].text == "Speak", "Speak choice shown")
	check(d.choices[#d.choices].text == "Goodbye" and d.choices[#d.choices].shown, "Goodbye last")
	-- each choice works
	local function choose(label)
		for _, b in ipairs(d.choices) do if b.shown and b.text == label then b.scripts.OnClick(b); finish(); return true end end
		return false
	end
	check(choose("Speak"), "speak again"); check(choose("Speak"), "speak 3")
	check(N.cdb.npcs["Innkeeper Ella"].step == 2, "story moved on to Befriend")
	check(not choose("Flirt"), "no Flirt this early")
	N.cdb.npcs["Innkeeper Ella"].pts = 600
	N.RefreshAll(); finish(); N.ShowChoices()
	check(choose("Befriend"), "Befriend offered and used")
	check(N.cdb.npcs["Innkeeper Ella"].status == "friend", "friend through the UI")
	-- typing off
	N.db.typewriter = false; check(choose("Speak"), "speak without typing"); N.db.typewriter = true
	-- gifts
	local rec = N.cdb.npcs["Innkeeper Ella"]
	N.ShowChoices(); check(choose("Give a gift"), "gift picker opens")
	local g = N.ui.gift
	check(g and g.shown and g.cells[1].shown and g.cells[2].shown and not g.cells[3].shown, "two items listed")
	g.cells[1].scripts.OnClick(g.cells[1])
	check(lastPopup and lastPopup.which == "NPCHAT_GIFT", "confirmation asked")
	StaticPopupDialogs.NPCHAT_GIFT.OnAccept(nil, lastPopup.data)
	check(deleted == 1 and bags[0][1].c == 4, "one herb removed from the stack, deleted=" .. deleted)
	check(rec.gifts == 1 and not g.shown, "gift counted, picker closed")
	finish(); N.ShowChoices()
	check(choose("Give a gift"), "second gift same day answered"); check(not (N.ui.gift and N.ui.gift.shown), "no picker when the day's gift is given")
	-- close
	d:Hide(); check(not d.shown, "closed")

	-- ------------------------------------------------ the menu
	local m = N.ui.menu
	NonPlayerChat_Toggle(); check(m.shown, "menu opens")
	for i = 1, 5 do m.tabs[i].scripts.OnClick(m.tabs[i]) end
	N.SelectTab(1); check(m.pages[1].rows[1].shown and m.pages[1].rows[1].key == "Innkeeper Ella", "relationship row")
	m.pages[1].rows[1].scripts.OnClick(m.pages[1].rows[1])
	m.pages[1].detail.track.scripts.OnClick()
	check(N.cdb.tracked == "Innkeeper Ella", "tracking from the menu")
	check(N.ui.tracker.shown and N.ui.tracker.title.text:find("Innkeeper Ella"), "tracker shows quest")
	N.SelectTab(2); check(m.pages[2].rows[1].shown, "quest row")
	m.pages[2].rows[1].scripts.OnClick(m.pages[2].rows[1])
	N.SelectTab(3); check(m.pages[3].fs.text:find("Innkeeper Ella"), "journal lists events")
	N.SelectTab(4); check(m.pages[4].fs.text:find("People met: 1"), "records count")
	N.SelectTab(5)
	m.pages[5].checks.typewriter.checked = false; m.pages[5].checks.typewriter.scripts.OnClick(m.pages[5].checks.typewriter)
	check(N.db.typewriter == false, "option saved")
	m.pages[5].speed:SetValue(120); check(N.db.speed == 120, "speed saved")
	m.pages[5].checks.tracker.checked = false; m.pages[5].checks.tracker.scripts.OnClick(m.pages[5].checks.tracker)
	check(not N.ui.tracker.shown, "tracker off")
	N.db.typewriter, N.db.tracker = true, true; N.RefreshAll()
	-- end a relationship
	rec.status, rec.step = "dating", 5
	N.SelectTab(1); N.RefreshSocial(); check(m.pages[1].detail.breakup.shown, "end relationship offered")
	m.pages[1].detail.breakup.scripts.OnClick()
	StaticPopupDialogs.NPCHAT_BREAKUP.OnAccept(nil, lastPopup.data)
	check(rec.status == "friend", "relationship ended from the menu")
	m:Hide()

	-- ------------------------------------------------ the gossip window
	_G.__npc = "Farmer Bob"
	N.cdb.npcs["Farmer Bob"] = nil
	GossipFrameUpdate()
	local topic = _G.GossipTitleButton2
	check(topic.shown and topic.text:find("Speak"), "Speak topic added to gossip: " .. tostring(topic.text))
	check(_G.GossipTitleButton1.text == "Real option", "real option kept")
	_G.GossipTitleButton1.scripts.OnClick(_G.GossipTitleButton1); check(_G.GossipTitleButton1.orig, "original click still works")
	topic.scripts.OnClick(topic)
	check(N.ui.dialog.shown and N.current.name == "Farmer Bob", "gossip Speak opens the dialogue")
	N.ui.dialog:Hide()
	GossipFrameUpdate()   -- the next gossip window: the button is clean again
	check(_G.GossipTitleButton2.npchatKey == "speak", "topic rebuilt on the next window")
	_G.GossipFrameUpdate = GossipFrameUpdate

	-- ------------------------------------------------ zone errand, tracker, minimap, slash
	local e = N.cdb.npcs["Innkeeper Ella"]; e.step = 3; e.errandZone = "Ironforge"; e.q.visited = false
	_G.__zone = "Ironforge"; fire("ZONE_CHANGED_NEW_AREA")
	check(e.q.visited and #UIErrorsFrame.msgs > 0, "zone event completes the visit and announces it")
	N.ui.minimap.scripts.OnClick(); check(N.ui.menu.shown, "minimap opens the menu"); N.ui.menu:Hide()
	N.ui.minimap.scripts.OnDragStart(N.ui.minimap); N.ui.minimap.scripts.OnUpdate(); N.ui.minimap.scripts.OnDragStop(N.ui.minimap)
	check(type(N.db.minimapAngle) == "number", "minimap angle")
	_G.__npc = "Innkeeper Ella"
	SlashCmdList.NPCHAT(""); check(N.ui.menu.shown, "/npchat opens"); N.ui.menu:Hide()
	SlashCmdList.NPCHAT("track"); SlashCmdList.NPCHAT("dev hearts 12"); check(e.pts == 3000, "dev hearts")
	SlashCmdList.NPCHAT("reset"); check(N.cdb.npcs["Innkeeper Ella"], "reset asks first")
	SlashCmdList.NPCHAT("reset yes"); check(next(N.cdb.npcs) == nil, "reset forgets everyone")
	NonPlayerChat_TalkToTarget(); check(N.ui.dialog.shown, "key binding talks to target")
	-- the typewriter text cutter keeps colour codes whole
	check(N.Visible("|cffff0000Hello|r there", 3) == "|cffff0000Hel|r", "cut inside a colour is closed: " .. N.Visible("|cffff0000Hello|r there", 3))
	check(N.PlainLength("|cffff0000Hello|r there") == 11, "plain length")
end

run(false)
run(true)
print = io.write and function(...) io.write(table.concat({ ... }, " "), "\n") end or print
print(string.format("ui: %d failures", errors))
if errors > 0 then error("ui tests failed") end
