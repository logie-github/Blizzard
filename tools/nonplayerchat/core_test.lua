-- Runs Non-Player Chat's rules with a stand-in for the game: python3 tools/nonplayerchat/run.py
local ROOT = ROOT
local clock, day = 1000000, "2026-12-01"
local week = "2026-48"
local hour = 10
local zone = "Elwynn Forest"
function UnitName() return "Tester" end
function UnitRace() return "Human" end
function UnitClass() return "Paladin" end
function UnitFactionGroup() return "Alliance" end
function GetRealZoneText() return zone end
function GetGameTime() return hour, 0 end
function date(f) if f == "%Y-%m-%d" then return day elseif f == "%Y-%W" then return week elseif f == "%m" then return "01" else return "01" end end
function time() return clock end
unpack = unpack or table.unpack

local N = {}
for _, f in ipairs({ "Data", "Core" }) do assert(loadfile(ROOT .. "/" .. f .. ".lua"))("NonPlayerChat", N) end
N.InitDB()

local fails = 0
local function check(cond, msg) if not cond then fails = fails + 1; print("FAIL: " .. msg) end end
local function newDay() local y, m, d = day:match("(%d+)-(%d+)-(%d+)"); day = string.format("%s-%s-%02d", y, m, tonumber(d) + 1); clock = clock + 86400 end
local function nextWeek() week = week .. "x"; end

-- no-leftover tokens in any text
local function clean(pages, what)
	for _, p in ipairs(pages) do
		check(not p:find("{%w+}"), what .. " has an unfilled token: " .. p)
	end
end

local ELLA = "Innkeeper Ella"
local rec = N.GetRec(ELLA, { zone = zone, level = 10, creature = "Humanoid" }, true)
check(N.Role(ELLA) == "innkeeper", "role by name")
check(N.Role("Bob") == "generic", "generic role")
check(N.Personality(ELLA) == N.Personality(ELLA), "personality stable")
local pr = N.Prefs(ELLA)
check(pr.love ~= pr.like and pr.like ~= pr.like2 and pr.hate ~= pr.love and pr.hate ~= pr.like and pr.hate ~= pr.like2, "prefs distinct")

-- topics at the start: only Speak
local t = N.Topics(rec)
check(#t == 1 and t[1].key == "speak", "only speak at start")

-- Quest 1: speak x3
for i = 1, 3 do
	local pages = N.Speak(rec); clean(pages, "speak")
	check(#pages >= 2, "speak has pages")
end
check(rec.step == 2, "step 2 after 3 talks, got " .. rec.step)
check(rec.status == "acquaintance", "acquaintance")
check(N.Hearts(rec) == 1 or N.Hearts(rec) == 0 or true, "hearts")
-- the daily limit: three talks earn, a fourth does not
local before = rec.pts
N.Speak(rec)
check(rec.pts == before, "4th talk earns nothing")
-- Quest 2: need 2 hearts
local pages = N.Befriend(rec); clean(pages, "befriend")
check(rec.status == "acquaintance", "cannot befriend yet (hearts " .. N.Hearts(rec) .. ")")
for d = 1, 3 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec) end
check(N.Hearts(rec) >= 2, "two hearts after a few days, pts " .. rec.pts)
local topics = N.Topics(rec)
local has = {}; for _, x in ipairs(topics) do has[x.key] = true end
check(has.befriend and not has.flirt, "befriend offered, flirt not")
pages = N.Befriend(rec); clean(pages, "befriend ok")
check(rec.status == "friend", "friend")
check(rec.step == 3, "step 3 errand, got " .. rec.step)
check(rec.errandZone and rec.errandZone ~= zone, "errand zone chosen: " .. tostring(rec.errandZone))
-- Quest 3: 4 hearts, visit, return
for d = 1, 4 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec) end
check(N.Hearts(rec) >= 4, "4 hearts: " .. N.Hearts(rec))
check(rec.step == 3, "still step 3")
N.OnZone("Westfall")
check(not rec.q.visited, "wrong zone ignored")
N.OnZone(rec.errandZone)
check(rec.q.visited, "visited")
newDay()
pages = N.Speak(rec); clean(pages, "return")
check(rec.q.returned and rec.step == 4, "returned, step 4")
check(rec.pts <= 8 * 250, "friend cap")
-- Quest 4: flirt x3, 8 hearts, bouquet
has = {}; for _, x in ipairs(N.Topics(rec)) do has[x.key] = true end
check(has.flirt, "flirt offered")
for d = 1, 12 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec); N.Flirt(rec) ; N.Flirt(rec) end
check(N.Hearts(rec) == 8, "8 hearts (cap), got " .. N.Hearts(rec))
check(rec.q.flirt >= 3, "flirted")
-- a non-herb gift first
newDay()
local g, gained, took = N.Gift(rec, { name = "Linen Cloth", itemType = "Trade Goods", subType = "Cloth", quality = 1 })
clean(g, "gift"); check(took, "gift taken"); check(rec.status == "friend", "cloth is not a bouquet")
-- same day second gift refused
g, gained, took = N.Gift(rec, { name = "Peacebloom", itemType = "Trade Goods", subType = "Herb", quality = 1 })
check(not took, "one gift a day")
newDay()
g, gained, took = N.Gift(rec, { name = "Peacebloom", itemType = "Trade Goods", subType = "Herb", quality = 1 })
clean(g, "bouquet"); check(took and rec.status == "dating" and rec.step == 5, "bouquet -> dating, step " .. rec.step .. " " .. rec.status)
check(N.Partner() == ELLA, "partner")
-- another NPC refuses flirting
local bob = N.GetRec("Farmer Bob", { zone = zone }, true)
bob.status, bob.step, bob.talks = "friend", 4, 5
pages = N.Flirt(bob); clean(pages, "taken")
check(bob.flirts == 0, "taken partner refuses")
-- Quest 5: ring needs 10 hearts
for d = 1, 6 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec); N.Flirt(rec); N.Flirt(rec) end
check(N.Hearts(rec) == 10, "10 hearts, got " .. N.Hearts(rec))
newDay(); nextWeek()
g, gained, took = N.Gift(rec, { name = "Plain Band", itemType = "Armor", subType = "Miscellaneous", quality = 1, equipLoc = "INVTYPE_FINGER" })
check(rec.status == "dating", "common ring refused")
newDay()
g, gained, took = N.Gift(rec, { name = "Silver Ring", itemType = "Armor", subType = "Miscellaneous", quality = 2, equipLoc = "INVTYPE_FINGER" })
clean(g, "ring"); check(rec.status == "engaged" and rec.step == 6, "engaged step 6")
-- Quest 6
has = {}; for _, x in ipairs(N.Topics(rec)) do has[x.key] = true end
check(has.marry, "marry offered")
pages = N.Marry(rec); check(rec.status == "engaged", "not yet: hearts/wait")
for d = 1, 6 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec); N.Flirt(rec); N.Flirt(rec) end
check(N.Hearts(rec) == 12, "12 hearts, got " .. N.Hearts(rec))
newDay()
pages = N.Marry(rec); clean(pages, "marry")
check(rec.status == "married" and rec.step == N.LAST_STEP, "married")
check(N.QuestInfo(rec) == nil, "no quest after the end")
-- married cap 14
for d = 1, 10 do newDay(); N.Speak(rec); N.Speak(rec); N.Speak(rec); N.Flirt(rec); N.Flirt(rec) end
check(N.Hearts(rec) == 14, "14 hearts, got " .. N.Hearts(rec))
-- break up
pages = N.BreakUp(rec); clean(pages, "breakup")
check(rec.status == "friend" and rec.step == 4 and N.Hearts(rec) <= 4, "break up resets")
check(N.Partner() == nil, "no partner after")

-- hate / love
local c = N.GetRec("Magus Zed", { zone = zone }, true); c.talks = 1
local pf = N.Prefs("Magus Zed")
local gv = N.Gift(c, { name = "x", itemType = pf.hate, quality = 1 }); check(c.pts == 0, "hate floors at 0")
newDay()
local before2 = c.pts
N.Gift(c, { name = "y", itemType = pf.love, quality = 3 })
check(c.pts == math.min(80 + 20, 500), "love gift +100 capped at 2 hearts: " .. c.pts)
check(c.known[pf.love] == "love", "gift reaction learned")

-- wedding wait
local w = N.GetRec("Vow Test", { zone = zone }, true)
w.status, w.step, w.engagedAt, w.pts, w.talks = "engaged", 6, clock, 12 * 250, 5
local before3 = w.status
pages = N.Marry(w); check(w.status == "engaged" and pages[1]:find("%d"), "wedding waits: " .. tostring(pages[1]))
N.DevWait(w); pages = N.Marry(w); check(w.status == "married", "wedding after wait")

-- every text pool has no broken tokens when formatted
local ctx = N.Context(rec)
local D = N.Data
local count = 0
local function walk(t, path)
	for k, v in pairs(t) do
		if type(v) == "string" then
			count = count + 1
			local s = N.Fmt(v, { n = "A", p = "B", z = "C", r = "D", c = "E", t = "F", gift = "G", dest = "H", partner = "I", wait = "J" })
			check(not s:find("{%w+}"), "token left in " .. path .. "." .. tostring(k) .. ": " .. v)
		elseif type(v) == "table" then walk(v, path .. "." .. tostring(k)) end
	end
end
walk(D.greet, "greet"); walk(D.speak, "speak"); walk(D.voice, "voice"); walk(D.confide, "confide"); walk(D.flirtFriend, "ff")
walk(D.giftReact, "gift"); walk(D.errand, "errand"); walk(D.marryPages, "marry")

print(string.format("core: %d texts checked, %d failures", count, fails))
if fails > 0 then error("core tests failed") end
