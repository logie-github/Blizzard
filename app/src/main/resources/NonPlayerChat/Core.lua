-- Non-Player Chat: the rules. Relationships, the questline from hello to wedding, gifts, records.
-- Plain Lua 5.1 with a few game calls (UnitName, GetRealZoneText, date, time...), so it can be tested outside the game.
local ADDON, N = ...
local D = N.Data
local floor, min, max = math.floor, math.min, math.max

N.PTS = 250                    -- points in a heart
N.WEDDING_WAIT = 24 * 3600     -- seconds from the ring to the wedding
N.SPEAK_PER_DAY = 3            -- talks a day that earn points
N.FLIRT_PER_DAY = 2
N.GIFTS_PER_WEEK = 2
N.SPEAK_POINTS, N.FLIRT_POINTS = 50, 60

N.defaults = {
	typewriter = true, speed = 60, targetButton = true, tracker = true, minimap = true, elvui = true,
	minimapAngle = 200, gossip = true,
}

N.STATUS_ORDER = { stranger = 1, acquaintance = 2, friend = 3, dating = 4, engaged = 5, married = 6 }
N.STATUS_NAME = { stranger = "Stranger", acquaintance = "Acquaintance", friend = "Friend", dating = "Sweetheart", engaged = "Engaged", married = "Married" }
N.CAP = { stranger = 2, acquaintance = 2, friend = 8, dating = 10, engaged = 12, married = 14 }

---------------------------------------------------------------- small helpers
function N.Hash(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + s:byte(i)) % 2147483647 end
	return h
end

function N.Random(n) return math.random(n) end

function N.Pick(list, avoid)
	if #list == 1 then return list[1] end
	local item
	for _ = 1, 6 do
		item = list[N.Random(#list)]
		if item ~= avoid then break end
	end
	return item
end

function N.Fmt(text, ctx)
	return (text:gsub("{(%w+)}", function(k) local v = ctx[k]; if v == nil then return "{" .. k .. "}" end; return tostring(v) end))
end

function N.TimeWord()
	local h = GetGameTime and GetGameTime() or 12
	if h >= 5 and h < 12 then return "morning" elseif h >= 12 and h < 17 then return "afternoon" elseif h >= 17 and h < 21 then return "evening" end
	return "night"
end

function N.Today() return date("%Y-%m-%d") end
function N.Week() return date("%Y-%W") end
function N.Now() return time() end

function N.Duration(seconds)
	seconds = max(0, floor(seconds))
	local h, m = floor(seconds / 3600), floor((seconds % 3600) / 60)
	if h > 0 then return h .. "h " .. m .. "m" end
	if m > 0 then return m .. "m" end
	return seconds .. "s"
end

---------------------------------------------------------------- who an NPC is
function N.Personality(name) return D.personalities[N.Hash(name .. "|p") % #D.personalities + 1] end

function N.Birthday(name)
	return N.Hash(name .. "|m") % 12 + 1, N.Hash(name .. "|d") % 28 + 1
end

local MONTHS = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }
function N.BirthdayText(name) local m, d = N.Birthday(name); return MONTHS[m] .. " " .. d end
function N.IsBirthday(name)
	local m, d = N.Birthday(name)
	return tonumber(date("%m")) == m and tonumber(date("%d")) == d
end

-- Which kinds of items this person loves, likes and hates (always four different kinds).
function N.Prefs(name)
	local cats, n = D.giftCategories, #D.giftCategories
	local used, out = {}, {}
	local function pick(tag)
		local i = N.Hash(name .. "|" .. tag) % n + 1
		while used[i] do i = i % n + 1 end
		used[i] = true
		return cats[i]
	end
	out.love = pick("love"); out.like = pick("like"); out.like2 = pick("like2"); out.hate = pick("hate")
	return out
end

function N.Role(name, creatureType)
	local lower = name:lower()
	for _, role in ipairs({ "innkeeper", "smith", "guard", "merchant", "trainer", "scholar", "farmer", "sailor" }) do
		for _, w in ipairs(D.roleWords[role]) do
			if lower:find(w, 1, true) then return role end
		end
	end
	return "generic"
end

---------------------------------------------------------------- saved data
function N.InitDB()
	NonPlayerChatDB = NonPlayerChatDB or {}
	for k, v in pairs(N.defaults) do if NonPlayerChatDB[k] == nil then NonPlayerChatDB[k] = v end end
	NonPlayerChatCharDB = NonPlayerChatCharDB or {}
	local c = NonPlayerChatCharDB
	c.npcs = c.npcs or {}
	c.log = c.log or {}
	c.stats = c.stats or {}
	c.version = 1
	N.db, N.cdb = NonPlayerChatDB, c
end

function N.Log(text)
	local log = N.cdb.log
	table.insert(log, 1, { t = N.Now(), text = text })
	while #log > 200 do table.remove(log) end
end

function N.Stat(key, n) N.cdb.stats[key] = (N.cdb.stats[key] or 0) + (n or 1) end

function N.GetRec(name, info, create)
	local rec = N.cdb.npcs[name]
	if not rec and create then
		info = info or {}
		rec = {
			name = name, pts = 0, status = "stranger", step = 1,
			q = { speak = 0, flirt = 0, befriend = false, visited = false, returned = false, bouquet = false, ring = false },
			talks = 0, flirts = 0, gifts = 0, giftWeekCount = 0, speakPoints = 0, flirtPoints = 0,
			first = N.Now(), zone = info.zone, level = info.level, creature = info.creature,
			known = {},
		}
		N.cdb.npcs[name] = rec
		N.Log("You met " .. name .. (info.zone and (" in " .. info.zone) or "") .. ".")
		N.Stat("met")
	elseif rec and info then
		rec.zone = info.zone or rec.zone
		rec.level = info.level or rec.level
		rec.creature = info.creature or rec.creature
	end
	return rec
end

function N.Hearts(rec) return floor(rec.pts / N.PTS) end
function N.Cap(rec) return N.CAP[rec.status] or 2 end
function N.StatusAtLeast(rec, status) return N.STATUS_ORDER[rec.status] >= N.STATUS_ORDER[status] end

function N.Partner()
	for name, rec in pairs(N.cdb.npcs) do
		if rec.status == "dating" or rec.status == "engaged" or rec.status == "married" then return name, rec end
	end
end

-- Adds points up to the cap of this relationship. Returns what was added.
function N.AddPoints(rec, n)
	local before = rec.pts
	rec.pts = max(0, min(rec.pts + n, N.Cap(rec) * N.PTS))
	local delta = rec.pts - before
	if floor(rec.pts / N.PTS) > floor(before / N.PTS) then
		N.Log(rec.name .. " now likes you more: " .. N.Hearts(rec) .. " hearts.")
		N.Stat("hearts", N.Hearts(rec) - floor(before / N.PTS))
	end
	return delta
end

local function dayReset(rec)
	local today = N.Today()
	if rec.pointDay ~= today then
		rec.pointDay = today
		rec.speakPoints, rec.flirtPoints, rec.giftToday = 0, 0, false
	end
	local week = N.Week()
	if rec.giftWeek ~= week then rec.giftWeek, rec.giftWeekCount = week, 0 end
end

---------------------------------------------------------------- the questline
local function hearts(rec) return N.Hearts(rec) end

N.Quests = {
	{ title = "A Friendly Hello",
	  text = "{n} is someone worth knowing. Start by talking with them a few times.",
	  objectives = function(r) return {
		{ text = "Speak with {n} (" .. min(r.q.speak, 3) .. "/3)", done = r.q.speak >= 3 } } end,
	  reward = 40 },
	{ title = "Becoming Friends",
	  text = "{n} is warming to you. Earn two hearts, then ask to be friends.",
	  objectives = function(r) return {
		{ text = "Reach 2 hearts (" .. min(hearts(r), 2) .. "/2)", done = hearts(r) >= 2 },
		{ text = "Ask {n} to be friends (Befriend)", done = r.q.befriend } } end,
	  reward = 60 },
	{ title = "A Favor for a Friend",
	  text = "{n} dreams of faraway places. Visit {dest}, then come back and tell them about it.",
	  objectives = function(r) return {
		{ text = "Reach 4 hearts (" .. min(hearts(r), 4) .. "/4)", done = hearts(r) >= 4 },
		{ text = "Travel to {dest}", done = r.q.visited },
		{ text = "Return and speak with {n}", done = r.q.returned } } end,
	  reward = 100 },
	{ title = "Courting",
	  text = "There is something between you and {n}. Flirt, and offer a bouquet (an herb works well) once you have eight hearts.",
	  objectives = function(r) return {
		{ text = "Reach 8 hearts (" .. min(hearts(r), 8) .. "/8)", done = hearts(r) >= 8 },
		{ text = "Flirt with {n} (" .. min(r.q.flirt, 3) .. "/3)", done = r.q.flirt >= 3 },
		{ text = "Give {n} a bouquet: any herb (Gift)", done = r.q.bouquet } } end,
	  reward = 100 },
	{ title = "The Ring",
	  text = "You want to spend your life with {n}. Reach ten hearts, then offer a ring: any uncommon or better finger item.",
	  objectives = function(r) return {
		{ text = "Reach 10 hearts (" .. min(hearts(r), 10) .. "/10)", done = hearts(r) >= 10 },
		{ text = "Give {n} a ring (Gift)", done = r.q.ring } } end,
	  reward = 150 },
	{ title = "The Wedding",
	  text = "{n} said yes. Reach twelve hearts, give the preparations a day, and then say the vows.",
	  objectives = function(r)
		local left = (r.engagedAt or 0) + N.WEDDING_WAIT - N.Now()
		return {
		{ text = "Reach 12 hearts (" .. min(hearts(r), 12) .. "/12)", done = hearts(r) >= 12 },
		{ text = left > 0 and ("Preparations (" .. N.Duration(left) .. " left)") or "Preparations are done", done = left <= 0 },
		{ text = "Marry {n} (Marry)", done = r.status == "married" } } end,
	  reward = 200 },
}
N.LAST_STEP = #N.Quests + 1   -- step number of "all done"

function N.Context(rec)
	local ctx = {
		n = rec.name, p = UnitName("player") or "friend", z = GetRealZoneText() or rec.zone or "Azeroth",
		r = UnitRace("player") or "traveler", c = UnitClass("player") or "adventurer",
		t = N.TimeWord(), gift = rec.lastGift or "gift", dest = rec.errandZone or "a faraway city",
	}
	local partner = N.Partner()
	ctx.partner = partner or "someone"
	return ctx
end

function N.Tier(rec)
	if rec.status == "friend" or rec.status == "dating" or rec.status == "engaged" or rec.status == "married" then return rec.status end
	return rec.talks > 0 and "acquaintance" or "stranger"
end

function N.PickErrandZone(rec)
	local group = UnitFactionGroup and UnitFactionGroup("player") or "Neutral"
	local list = D.errandZones[group] or D.errandZones.Neutral
	local here = GetRealZoneText and GetRealZoneText() or ""
	local base = N.Hash(rec.name .. "|errand")
	for i = 0, #list - 1 do
		local z = list[(base + i) % #list + 1]
		if z ~= here then return z end
	end
	return list[1]
end

function N.QuestInfo(rec)
	-- The current quest as text for the journal, with the tokens filled in.
	local ctx = N.Context(rec)
	if rec.step == 3 and not rec.errandZone then rec.errandZone = N.PickErrandZone(rec); ctx.dest = rec.errandZone end
	local Q = N.Quests[rec.step]
	if not Q then return nil end
	local out = { title = Q.title, text = N.Fmt(Q.text, ctx), step = rec.step, objectives = {} }
	for i, o in ipairs(Q.objectives(rec)) do out.objectives[i] = { text = N.Fmt(o.text, ctx), done = o.done } end
	return out
end

function N.StepComplete(rec)
	local Q = N.Quests[rec.step]
	if not Q then return false end
	for _, o in ipairs(Q.objectives(rec)) do if not o.done then return false end end
	return true
end

-- Moves along the questline while the current step is done. Adds the news to [pages].
function N.CheckStep(rec, pages)
	local moved = false
	while N.StepComplete(rec) do
		local Q = N.Quests[rec.step]
		N.AddPoints(rec, Q.reward)
		N.Stat("quests")
		N.Log("Quest complete: " .. Q.title .. " (" .. rec.name .. ").")
		if pages then pages[#pages + 1] = "|cff55ff55Quest complete: " .. Q.title .. "|r" end
		rec.step = rec.step + 1
		moved = true
		if rec.step == 3 then rec.errandZone = rec.errandZone or N.PickErrandZone(rec) end
		local nextQ = N.Quests[rec.step]
		if nextQ and pages then pages[#pages + 1] = "|cffffd200New quest: " .. nextQ.title .. "|r" end
		if not nextQ and rec.status == "married" then N.Log("The story of " .. rec.name .. " is told. You are married.") end
	end
	return moved
end

-- You came to a new zone: errands that wait for it are done.
function N.OnZone(zone)
	if not N.cdb or not zone then return end
	for name, rec in pairs(N.cdb.npcs) do
		if rec.step == 3 and rec.errandZone and not rec.q.visited and rec.errandZone == zone then
			rec.q.visited = true
			N.Log("You reached " .. zone .. " for " .. name .. ".")
			if N.OnNews then N.OnNews("You reached " .. zone .. ". " .. name .. " would like to hear about it.") end
		end
	end
end

---------------------------------------------------------------- topics
function N.Topics(rec)
	local t = { { key = "speak", label = "Speak" } }
	if N.StatusAtLeast(rec, "friend") == false and rec.step >= 2 then t[#t + 1] = { key = "befriend", label = "Befriend" } end
	if rec.status == "friend" and rec.step >= 4 or N.StatusAtLeast(rec, "dating") then t[#t + 1] = { key = "flirt", label = "Flirt" } end
	if rec.talks > 0 then t[#t + 1] = { key = "gift", label = "Give a gift" } end
	if rec.status == "engaged" and rec.step == 6 then t[#t + 1] = { key = "marry", label = "Marry" } end
	return t
end

---------------------------------------------------------------- actions (each returns the pages to show)
local function line(list, ctx, avoid) return N.Fmt(N.Pick(list, avoid), ctx) end

local function voiceOpen(rec, ctx)
	local v = D.voice[N.Personality(rec.name)]
	return N.Fmt(N.Pick(v.open), ctx)
end
local function voiceClose(rec, ctx)
	local v = D.voice[N.Personality(rec.name)]
	return N.Fmt(N.Pick(v.close), ctx)
end

function N.Speak(rec)
	dayReset(rec)
	local ctx = N.Context(rec)
	local pages = {}
	local tier = N.Tier(rec)
	pages[1] = (rec.talks == 0) and line(D.greet.stranger, ctx) or (voiceOpen(rec, ctx) .. " " .. line(D.greet[tier], ctx))
	if N.IsBirthday(rec.name) then pages[#pages + 1] = "|cffffd200Today is " .. rec.name .. "'s birthday. A gift would mean a great deal.|r" end

	local role = N.Role(rec.name, rec.creature)
	local body = line(D.speak[role] or D.speak.generic, ctx, rec.lastBody)
	rec.lastBody = body
	pages[#pages + 1] = body .. " " .. voiceClose(rec, ctx)

	if D.confide[tier] and N.Hearts(rec) >= 3 and N.Random(100) <= 35 then pages[#pages + 1] = line(D.confide[tier], ctx) end
	if rec.lastGift and N.Random(100) <= 25 then pages[#pages + 1] = line(D.memory.gift, ctx) end

	-- the errand
	if rec.step == 3 and N.Hearts(rec) >= 4 and not rec.q.visited and rec.errandZone then
		pages[#pages + 1] = line(rec.askedErrand and D.errand.waiting or D.errand.ask, ctx)
		rec.askedErrand = true
	elseif rec.step == 3 and rec.q.visited and not rec.q.returned then
		rec.q.returned = true
		pages[#pages + 1] = line(D.errand.returned, ctx)
	end

	rec.talks = rec.talks + 1
	N.Stat("talks")
	if rec.status == "stranger" then rec.status = "acquaintance" end
	if rec.step == 1 then rec.q.speak = rec.q.speak + 1 end
	local gained = 0
	if rec.speakPoints < N.SPEAK_PER_DAY then
		rec.speakPoints = rec.speakPoints + 1
		gained = N.AddPoints(rec, N.SPEAK_POINTS)
	end
	rec.last = N.Now()
	rec.lastDay = N.Today()
	N.CheckStep(rec, pages)
	return pages, gained
end

function N.Befriend(rec)
	local ctx = N.Context(rec)
	local pages = {}
	if N.StatusAtLeast(rec, "friend") then
		pages[1] = line(D.befriendAlready, ctx)
	elseif rec.step < 2 or N.Hearts(rec) < 2 then
		pages[1] = line(D.befriendNo, ctx)
	else
		rec.q.befriend = true
		rec.status = "friend"
		N.Stat("friends")
		N.Log(rec.name .. " is your friend now.")
		pages[1] = line(D.befriendOk, ctx)
		N.CheckStep(rec, pages)
	end
	return pages, 0
end

function N.Flirt(rec)
	dayReset(rec)
	local ctx = N.Context(rec)
	local pages = {}
	if not N.StatusAtLeast(rec, "friend") or (rec.status == "friend" and rec.step < 4) then
		pages[1] = line(D.flirtNo, ctx)
		return pages, 0
	end
	local partner = N.Partner()
	if partner and partner ~= rec.name then
		pages[1] = line(D.flirtTaken, ctx)
		return pages, 0
	end
	if rec.status == "friend" and N.Hearts(rec) < 4 then
		pages[1] = line(D.flirtTooSoon, ctx)
		return pages, 0
	end
	local pool = D["flirt" .. rec.status:sub(1, 1):upper() .. rec.status:sub(2)] or D.flirtFriend
	pages[1] = line(pool, ctx) .. " " .. voiceClose(rec, ctx)
	local gained = 0
	if rec.flirtPoints < N.FLIRT_PER_DAY then
		rec.flirtPoints = rec.flirtPoints + 1
		gained = N.AddPoints(rec, N.FLIRT_POINTS)
	end
	rec.flirts = rec.flirts + 1
	N.Stat("flirts")
	if rec.step == 4 then rec.q.flirt = rec.q.flirt + 1 end
	N.CheckStep(rec, pages)
	return pages, gained
end

-- How [name] takes an item of this kind: "love", "like", "neutral" or "hate".
function N.Reaction(name, item)
	local prefs = N.Prefs(name)
	local kind = item.itemType or ""
	if kind == prefs.love then return "love" end
	if kind == prefs.like or kind == prefs.like2 then return "like" end
	if kind == prefs.hate then return "hate" end
	return "neutral"
end

N.GIFT_POINTS = { love = 80, like = 45, neutral = 20, hate = -40 }

-- Can a gift be taken today? Returns false and the pages when not.
function N.CanGift(rec)
	dayReset(rec)
	local ctx = N.Context(rec)
	if rec.giftToday then return false, { line(D.giftReact.full, ctx) } end
	if rec.giftWeekCount >= N.GIFTS_PER_WEEK then return false, { line(D.giftReact.week, ctx) } end
	return true
end

-- [item] = { name, itemType, subType, quality, equipLoc }. Returns pages, points, and whether the item was taken.
function N.Gift(rec, item)
	local ok, refuse = N.CanGift(rec)
	if not ok then return refuse, 0, false end
	local ctx = N.Context(rec)
	local pages = {}
	local gained = 0
	local partner = N.Partner()
	local taken = partner and partner ~= rec.name
	rec.giftToday = true
	rec.giftWeekCount = rec.giftWeekCount + 1
	rec.gifts = rec.gifts + 1
	rec.lastGift = item.name
	N.Stat("gifts")

	local isBouquet = rec.step == 4 and rec.status == "friend" and N.Hearts(rec) >= 8 and item.subType == "Herb"
	local isRing = rec.step == 5 and rec.status == "dating" and N.Hearts(rec) >= 10 and item.equipLoc == "INVTYPE_FINGER" and (item.quality or 0) >= 2
	if isBouquet and taken then
		pages[1] = line(D.bouquetTaken, ctx)
	elseif isBouquet then
		rec.q.bouquet = true
		rec.status = "dating"
		N.Stat("romance")
		N.Log(rec.name .. " accepted your bouquet. You are courting.")
		pages[1] = line(D.bouquetOk, ctx)
		gained = N.AddPoints(rec, 50)
		N.CheckStep(rec, pages)
	elseif isRing then
		rec.q.ring = true
		rec.status = "engaged"
		rec.engagedAt = N.Now()
		N.Log(rec.name .. " said yes. You are engaged.")
		pages[1] = line(D.ringOk, ctx)
		gained = N.AddPoints(rec, 50)
		N.CheckStep(rec, pages)
	else
		local reaction = N.Reaction(rec.name, item)
		rec.known[item.itemType or "?"] = reaction
		local pts = N.GIFT_POINTS[reaction] + 10 * max(0, (item.quality or 1) - 1)
		if reaction == "hate" then pts = N.GIFT_POINTS.hate end
		if N.IsBirthday(rec.name) and pts > 0 then pts = pts * 8; pages[#pages + 1] = line(D.giftReact.birthday, ctx) end
		table.insert(pages, 1, line(D.giftReact[reaction], ctx))
		gained = N.AddPoints(rec, pts)
	end
	N.Log("You gave " .. rec.name .. " " .. (item.name or "a gift") .. ".")
	return pages, gained, true
end

function N.Marry(rec)
	local ctx = N.Context(rec)
	local pages = {}
	if rec.status ~= "engaged" or rec.step ~= 6 then pages[1] = line(D.marryNo, ctx); return pages, 0 end
	if N.Hearts(rec) < 12 then pages[1] = line(D.marryNo, ctx); return pages, 0 end
	local left = (rec.engagedAt or 0) + N.WEDDING_WAIT - N.Now()
	if left > 0 then
		ctx.wait = N.Duration(left)
		pages[1] = line(D.marryWait, ctx)
		return pages, 0
	end
	for _, p in ipairs(D.marryPages) do pages[#pages + 1] = N.Fmt(p, ctx) end
	rec.status = "married"
	rec.marriedAt = N.Now()
	N.Stat("weddings")
	N.Log("You married " .. rec.name .. "!")
	N.CheckStep(rec, pages)
	return pages, 0
end

function N.BreakUp(rec)
	if not (rec.status == "dating" or rec.status == "engaged" or rec.status == "married") then return {} end
	local ctx = N.Context(rec)
	rec.status = "friend"
	rec.step = 4
	rec.q.flirt, rec.q.bouquet, rec.q.ring = 0, false, false
	rec.engagedAt, rec.marriedAt = nil, nil
	rec.pts = min(rec.pts, 4 * N.PTS)
	N.Log("You and " .. rec.name .. " parted ways.")
	N.Stat("breakups")
	return { line(D.breakup, ctx) }
end

function N.Do(key, rec, item)
	if key == "speak" then return N.Speak(rec)
	elseif key == "befriend" then return N.Befriend(rec)
	elseif key == "flirt" then return N.Flirt(rec)
	elseif key == "marry" then return N.Marry(rec)
	elseif key == "gift" then return N.Gift(rec, item) end
end

---------------------------------------------------------------- test helpers (used by /npchat dev)
function N.DevHearts(rec, h) rec.pts = max(0, min(h, 14)) * N.PTS end
function N.DevWait(rec) if rec.engagedAt then rec.engagedAt = rec.engagedAt - N.WEDDING_WAIT end end

function N.Sorted()
	local list = {}
	for _, rec in pairs(N.cdb.npcs) do list[#list + 1] = rec end
	table.sort(list, function(a, b)
		if a.pts ~= b.pts then return a.pts > b.pts end
		return a.name < b.name
	end)
	return list
end
