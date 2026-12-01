-- Non-Player Chat: the words. {n} the NPC, {p} you, {z} the zone, {r} your race, {c} your class,
-- {t} the time of day, {gift} the last gift, {dest} the errand's place.
local ADDON, N = ...
local D = {}
N.Data = D

D.personalities = { "Shy", "Bold", "Gruff", "Cheerful", "Wry", "Earnest", "Dreamy", "Stoic" }

-- What each personality sounds like: a way to open and a way to close a line.
D.voice = {
	Shy      = { open = { "Oh... hello.", "Um, hi.", "Oh! I did not see you there." }, close = { "Sorry, I talk too much.", "...That is all I wanted to say.", "I should stop rambling." } },
	Bold     = { open = { "Well, look who it is!", "Ha! There you are.", "Good to see a face worth seeing." }, close = { "Mark my words.", "And that is that!", "Nobody tells it better than me." } },
	Gruff    = { open = { "Hm. {p}.", "What is it?", "Make it quick." }, close = { "That is all.", "Do not make me repeat it.", "Hmph." } },
	Cheerful = { open = { "Hello, hello!", "Oh, what a lovely {t} to see you!", "{p}! Just the person I hoped for!" }, close = { "Is it not wonderful?", "Come back soon!", "Smiles are free, you know." } },
	Wry      = { open = { "Ah. You again. Wonderful.", "Look who wandered over.", "Do not tell me, you want to talk." }, close = { "Try to look surprised.", "Or so I am told.", "Riveting, is it not?" } },
	Earnest  = { open = { "Good {t}, {p}. I mean that.", "I am glad you stopped by.", "Thank you for taking the time." }, close = { "I truly believe that.", "I hope that helps.", "Thank you for listening." } },
	Dreamy   = { open = { "Oh... {p}. I was just thinking about you. About everything.", "Have you ever looked at the sky at {t}?", "Hello, wanderer." }, close = { "Funny, the things we remember.", "Perhaps I imagined it.", "The world is so wide." } },
	Stoic    = { open = { "{p}.", "You are here.", "I am listening." }, close = { "That is the truth of it.", "Nothing more to say.", "So it is." } },
}

-- Greetings by how close you are.
D.greet = {
	stranger     = { "I do not believe we have met. I am {n}.", "A stranger! Well, I am {n}. What brings a {r} {c} to {z}?", "Hello there. {n}, at your service, if you need me." },
	acquaintance = { "Back again, {p}? Good to see a familiar face.", "Ah, {p}. {z} is a little less lonely with you around.", "Hello again, {p}." },
	friend       = { "{p}! My friend! I was hoping you would come by.", "There you are, {p}. I saved you a seat in my day.", "Good {t}, friend. How have you been?" },
	dating       = { "{p}... I was thinking of you just now.", "You always know when to find me. Hello, my dear {p}.", "Good {t}, {p}. You made my day a little brighter." },
	engaged      = { "My {p}. Soon, we will not have to say goodbye so often.", "{p}! The wedding is all I think about.", "Good {t}, my love. Everything feels possible." },
	married      = { "Welcome home, {p}.", "My heart, my {p}. How was the road?", "Good {t}, dearest {p}. I missed you." },
}

-- Everyday conversation by what the person does (found from their name and what the game says).
D.roleWords = {
	guard     = { "guard", "sentry", "watchman", "watcher", "captain", "sergeant", "soldier", "footman", "grunt", "peacekeeper", "warden", "patrol", "marshal", "defender", "protector" },
	innkeeper = { "innkeeper", "barkeep", "barmaid", "bartender", "tavern", "cook", "baker", "brewer", "brewmaster", "chef", "waitress", "waiter" },
	merchant  = { "merchant", "vendor", "trader", "peddler", "supplier", "goods", "provisioner", "salesman", "shopkeeper", "tradesman", "grocer", "jeweler", "tailor", "seller", "innkeep" },
	smith     = { "smith", "blacksmith", "armorer", "weaponsmith", "engineer", "tinker", "mason", "miner", "forgemaster", "leatherworker", "skinner", "carpenter" },
	trainer   = { "trainer", "master", "instructor", "teacher", "weaponmaster", "mentor", "journeyman", "apprentice", "grand", "expert" },
	scholar   = { "mage", "wizard", "sorcerer", "priest", "priestess", "acolyte", "archivist", "scholar", "sage", "librarian", "cleric", "shaman", "druid", "warlock", "enchanter", "alchemist", "apothecary", "historian", "oracle", "seer", "keeper" },
	farmer    = { "farmer", "herbalist", "gardener", "shepherd", "rancher", "fisherman", "fisher", "hunter", "woodcutter", "lumberjack", "stable", "stablemaster", "forager", "villager", "peasant", "settler" },
	sailor    = { "sailor", "captain", "dockhand", "ferryman", "harbor", "deckhand", "boatswain", "mariner", "fisherwoman", "pilot", "flight", "gryphon", "wind rider", "bat handler" },
}

D.speak = {
	generic = {
		"It is a fine {t} here in {z}. Most days I would not ask for more.",
		"People come and go, but {z} has a way of keeping its own.",
		"I hear things, you know. The world is far noisier than it looks.",
		"I have been standing here since before the {t} bells. My feet remember each hour.",
		"Strange times. Everyone is in a hurry, yet nobody seems to arrive.",
		"I have a small dream: a quiet home, a warm meal, and a friend to share it with.",
		"I do not get many visitors who stop to talk. It is kind of you, {p}.",
		"When the weather turns in {z}, you can feel it in the bones before the sky agrees.",
		"They say a {r} can go far if they listen more than they speak. I try to listen.",
		"Every day here is the same, and every day somehow different. Hard to explain.",
		"I knew someone once who left {z} for adventure. I think of them often.",
		"I wonder what a {c} sees when looking at a place like this. Danger? Opportunity?",
	},
	guard = {
		"Long watch tonight. Quiet is good, but quiet can lull you to sleep.",
		"I have stood at this post longer than I care to count. The road remembers every boot.",
		"Trouble comes from the roads, never from where you expect. Keep your blade handy, {p}.",
		"They taught us to watch the hands, not the faces. Faces lie more.",
		"A watchman's pay is not much, but when a child waves, it is plenty.",
		"I trained for war. Peace is harder; it takes more patience than I thought.",
	},
	innkeeper = {
		"The stew is the best thing about {z}, and I will hear no arguments.",
		"Travelers tell me everything, whether they mean to or not. A tavern is a library of secrets.",
		"Warm bed, hot meal, a story for the road. That is all anyone really wants.",
		"I water the ale a little in winter. Do not tell the regulars.",
		"A full house is loud, but an empty one is worse.",
		"My grandmother's recipe has fed a hundred adventurers. Not one has complained.",
	},
	merchant = {
		"Business is slow, but slow is not dead. Trade always comes back.",
		"A good price makes two friends. A bad one makes enemies. I prefer friends.",
		"The best goods are never the ones in the window. Ask me nicely and we shall see.",
		"Coin is only useful when it moves. I try to keep mine travelling.",
		"I once sold a rusted lantern to a king. It had a good story attached.",
		"Every customer is a story. Some of them even pay.",
	},
	smith = {
		"Steel remembers every hammer stroke. Rush the work and it shows.",
		"My hands are scarred, but they are honest. Every scar is a lesson.",
		"There is a rhythm to the forge. You do not hear it until you stop.",
		"A good blade is balanced like a good argument. Too heavy and it falls flat.",
		"The fire is never done with me. I am never done with it.",
		"You can tell a person by how they hold a hammer. You hold yours like a {c}.",
	},
	trainer = {
		"Skill is not given, it is earned, one tired morning at a time.",
		"A student asks what to do. A master asks what they may have missed.",
		"I have taught a hundred {r} fighters. The best listened more than they swung.",
		"Practice when no one is watching. That is when you grow.",
		"Fear is only knowledge you have not used yet.",
		"If you ever feel you have learned everything, that is the day to start over.",
	},
	scholar = {
		"Books are conversations with the dead, and they are far better listeners than the living.",
		"The old tomes disagree on almost everything, yet I trust them more than rumors.",
		"Magic is not a gift, it is a debt. We all pay in the end.",
		"The stars over {z} tell a story older than any kingdom. I am still learning to read it.",
		"Every answer I find opens three new questions. I would not trade that.",
		"Knowledge is a light, but even light casts shadows. Be careful what you read, {p}.",
	},
	farmer = {
		"The soil does not care for titles. It only asks for work.",
		"I rise before the sun, and the animals rise before me. Who is truly in charge, I wonder.",
		"A good harvest feeds the village. A great one feeds the soul.",
		"When the rain comes late, I count what is in the barn, and I hope.",
		"My hands know the land better than any map. I could walk it blindfolded.",
		"There is peace in a field at {t}. You should stop and breathe it in.",
	},
	sailor = {
		"The sea does not hate you, and does not love you. It is simply bigger.",
		"I have seen horizons you would not believe. And a few you should not.",
		"Land is steady, but I miss the sway. Strange, is it not?",
		"Every harbor smells different. {z} smells like home, after a fashion.",
		"A ship is only as good as the crew who trust each other.",
		"They say that fog hides the dead. I say it hides the shy living.",
	},
}

-- Personal confessions that appear only for those who have grown close.
D.confide = {
	friend = {
		"Can I tell you something, {p}? I have not told many. I worry I will never leave {z}.",
		"You are easy to talk to, did you know? I am not usually like this.",
		"There was a time I almost gave up everything. Then a stranger was kind to me. I try to be that for others now.",
	},
	dating = {
		"I find myself looking for you in crowds. Silly, is it not?",
		"I used to dread the end of the day. Now it is the part I wait for.",
		"If I could pick one thing to keep forever, it would be this {t} with you.",
	},
	engaged = {
		"We should plan a place for the wedding. Somewhere quiet, with a view.",
		"I cannot stop smiling. People are starting to ask what is wrong with me.",
		"Promise me one thing: whatever road we take, we take it together.",
	},
	married = {
		"I fell in love with you a little more today. I do that daily, you know.",
		"Home is wherever you are, {p}. {z} just happens to be the place we stand.",
		"After all we have seen, I would choose this life again in a heartbeat.",
	},
}

D.memory = {
	gift = {
		"Thank you again for the {gift}. I still think of it.",
		"I kept the {gift} you gave me. It brightens the place.",
		"Every time I see the {gift} I remember who gave it. It is a good memory.",
	},
}

D.befriendNo = {
	"It is kind of you to ask, but let us get to know each other first.",
	"Friends? I would like that, but I barely know you. Come talk with me a few more times.",
	"I am not ready to call you a friend yet. Give it time, {p}.",
}
D.befriendOk = {
	"Friends. Yes. I would like that very much, {p}.",
	"You will not find me pushing you away. Friends it is!",
	"Well, that is a first in a long while. Friends, then.",
}
D.befriendAlready = { "We are already friends, {p}. You do not have to ask twice.", "You are my friend, {p}. That is not going to change." }

D.flirtNo = {
	"{p}... that is sweet, but I do not think of you in that way. Not yet.",
	"Oh, um. I think we should be friends first. Maybe more later.",
	"You are charming, but it is too early. Talk with me more.",
}
D.flirtTooSoon = {
	"I like you, I do, but I need more time. Let us keep getting to know each other.",
	"A bit forward, {p}. Perhaps when we know each other better.",
}
D.flirtTaken = {
	"I am flattered, but I hear your heart already belongs to {partner}. I would not want to come between you.",
	"Word travels, {p}. You have {partner}. I would never be a wedge.",
}
D.flirtFriend = {
	"You are making me blush, {p}. I do not mind it at all.",
	"If you keep looking at me like that, I might lose my train of thought.",
	"Hm. You are smoother than I expected. I like it.",
}
D.flirtDating = {
	"You know exactly how to make my heart race.",
	"I would walk to the edge of the world if you asked, {p}.",
	"Stay a moment longer. The world can wait.",
}
D.flirtEngaged = {
	"Soon we will not have to say goodbye at the end of the day.",
	"I keep looking at the ring. And then at you. And then at the ring.",
}
D.flirtMarried = {
	"After all this time, you still make me feel like the first day.",
	"I love you, {p}. Today and every day after.",
}

D.giftReact = {
	love = { "This is perfect! How did you know?", "I love it! Thank you, {p}. Truly.", "You remembered! This is wonderful." },
	like = { "Oh, that is lovely. Thank you!", "I like it very much. It was kind of you to think of me.", "Thank you, {p}. That is a nice thing to receive." },
	neutral = { "Thank you. It is the thought that counts.", "Oh. Thanks. I will find a place for it.", "That was kind of you." },
	hate = { "Oh... I do not like this at all. I am sorry.", "Hm. Where did you find this? I do not want it.", "I suppose it is the thought that counts, but... no." },
	birthday = { "And on my birthday, of all days! I will remember this.", "You remembered my birthday? That means the world." },
	full = { "I cannot accept more gifts today, {p}. You are too generous.", "Another gift? Please, let me enjoy the last one." },
	week = { "You have been very generous this week. Save something for later, {p}.", "Truly, I have enough for now. Let us talk instead." },
}
D.bouquetOk = {
	"Flowers... for me? {p}, I... yes. Yes, I would like to be with you.",
	"I did not expect this. You are... yes. Let us see where this goes.",
}
D.bouquetTaken = { "These are beautiful, {p}, but I hear you are with {partner}. I cannot." }
D.ringOk = {
	"A ring? {p}... Oh. Yes! A thousand times, yes!",
	"I was hoping you would ask. Yes. I will marry you.",
}
D.marryNo = {
	"We are not ready yet, {p}. Let us give each other more time.",
	"It must be perfect. Please, a little more time to know each other.",
}
D.marryWait = { "The preparations are not done yet, {p}. Come back in {wait}." }
D.marryPages = {
	"The whole of {z} seems to hold its breath. The {t} is bright, and the guests are few, but all are glad.",
	"{n} stands in front of you, hands trembling slightly.",
	"\"{p}, in a world full of battles, you are my peace. I promise to stand beside you in all things.\"",
	"You say your vows. Your voice does not shake. It is the easiest thing you have ever done.",
	"You and {n} are married. People cheer. Somewhere, a gryphon screeches an approving cry.",
}
D.breakup = {
	"I understand. I did not want it to end this way, but I will respect your choice.",
	"If this is what you want... I wish you well, {p}.",
}

D.errand = {
	ask = {
		"Could you do something for me, {p}? I would love to hear what {dest} looks like these days. Go and see it, then come tell me.",
		"I have always wondered about {dest}. Would you go, and tell me what you saw?",
		"There is something in {dest} I have been meaning to ask after. Could you travel there, then return and tell me about it?",
	},
	waiting = { "Have you been to {dest} yet? I am dying to hear about it.", "Take your time. {dest} is not going anywhere." },
	returned = {
		"You went to {dest}! Tell me everything. ...Oh, it sounds just as I imagined. Thank you for this, {p}.",
		"So that is what {dest} is like. I feel as though I was there with you. Thank you.",
	},
}

D.errandZones = {
	Alliance = { "Stormwind City", "Ironforge", "Darnassus", "The Exodar", "Dalaran" },
	Horde = { "Orgrimmar", "Thunder Bluff", "Undercity", "Silvermoon City", "Dalaran" },
	Neutral = { "Dalaran", "Shattrath City", "Booty Bay" },
}

D.giftCategories = { "Consumable", "Trade Goods", "Weapon", "Armor", "Gem", "Container", "Miscellaneous", "Recipe", "Quest", "Reagent", "Projectile", "Key" }
