--[[
	NYXEL hub v2.0  |  Discord: https://discord.gg/qjVAc8Ms6n
	Join the Discord for updates, new scripts, keys & support: https://discord.gg/qjVAc8Ms6n
	Language (first launch) -> splash -> Platoboost key screen -> hub (CFG.KEY_SYSTEM).
	Obfuscate this file before giving the link to players (it contains the HMAC secret).

	Game scripts add their controls to the Home page through the NYXEL API:

		local N = getgenv().NYXEL
		N:Section("Combat")
		N:Toggle("Auto farm", false, function(on) end)
		N:Slider("Speed", 16, 100, 16, function(value) end)
		N:Dropdown("Mode", { "Legit", "Fast" }, "Legit", function(choice) end)
		N:Button("Teleport", function() end)
		N:Label("Some text")
		N:Notify("Hello")
]]

local CFG = {
	NAME       = "Nyxel",
	VERSION    = "v2.0",
	DISCORD    = "https://discord.gg/qjVAc8Ms6n", -- permanent invite (never expires)
	YOUTUBE    = "",          -- FILL (optional): link of the YouTube channel

	-- Key system (Platoboost). true = key screen before the hub. false = the hub opens directly.
	KEY_SYSTEM = true,
	SERVICE    = 38569,
	SECRET     = "f32228e4-0ccc-4d59-b0a2-5a4b09eb1878", -- HMAC secret (Platoboost > Settings). Obfuscate before release.
	USE_NONCE  = true,
	KEY_HOURS  = 24,          -- must match "Key duration" in the Platoboost settings
	-- Premium = gift keys made in Platoboost > Gifts whose value starts with this prefix (e.g. KEY_PREM_7F2A).
	-- The server still decides if a key is valid; this only shows "Premium" instead of the 24 h countdown.
	PREMIUM_PREFIX = "KEY_PREM",
	TOGGLE_KEY = Enum.KeyCode.RightShift,

	-- Logo: a PNG downloaded once from this link (put logo.png next to hub.lua on GitHub).
	-- LOGO = "rbxassetid://ID" also works. If neither loads, a drawn moon is used.
	LOGO_URL   = "https://raw.githubusercontent.com/CARRYMINNY/nyxel/main/logo.png",
	LOGO       = "",

	DEMO       = true,        -- shows a "UI preview" entry in Scripts. Set to false before release.

	-- places = {} -> universal. universe (optional) = the game's universe id: the script then matches every
	-- place of that game (lobby, matches...). Pictures, names and player counts come live from Roblox.
	SCRIPTS = {
		{ name = "Bedwars", places = { 6872265039 }, universe = 2619619496, url = "https://FILL/bedwars.lua" }, -- FILL: url
		-- { name = "Universal ESP", places = {}, url = "https://FILL/esp.lua" },
	},

	ICONS = { home = "⌂", scripts = "▦", account = "◉", settings = "⚙" },

	SAVE       = "nyxel_key.txt",
	LANG_SAVE  = "nyxel_lang.txt",
	BIND_SAVE  = "nyxel_bind.txt",
}

-- ================= Services =================
local Players      = game:GetService("Players")
local HttpService  = game:GetService("HttpService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService   = game:GetService("RunService")
local TextService  = game:GetService("TextService")
local LP           = Players.LocalPlayer

-- first real function among the candidates (executors name the same API differently; nil-safe)
local function pick(...)
	for i = 1, select("#", ...) do
		local f = select(i, ...)
		if type(f) == "function" then return f end
	end
end

local fRequest   = pick(request, http_request, syn and syn.request, http and http.request,
	fluxus and fluxus.request, krnl and krnl.request)
local fClipboard = pick(setclipboard, toclipboard, set_clipboard, Clipboard and Clipboard.set)
local fHwid      = pick(gethwid, get_hwid, syn and syn.gethwid) or function()
	local ok, id = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
	return (ok and id) or LP.UserId
end
local fAsset     = pick(getcustomasset, getsynasset, get_custom_asset)
local genv       = (getgenv and getgenv()) or _G
local unpack     = table.unpack or unpack

if not game:IsLoaded() then game.Loaded:Wait() end
if genv.__NYXEL_UNLOAD then pcall(genv.__NYXEL_UNLOAD) end -- running the loader twice replaces the old hub

-- ================= SHA-256 (lowercase hex, matches Platoboost lDigest) =================
local band, bor, bxor, bnot, rshift, lshift, rrot =
	bit32.band, bit32.bor, bit32.bxor, bit32.bnot, bit32.rshift, bit32.lshift, bit32.rrotate
local M32 = 2 ^ 32
local K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function sha256(msg)
	msg = tostring(msg)
	local H = { 0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19 }
	local ml = #msg
	local bits = ml * 8
	msg = msg .. "\128" .. string.rep("\0", (55 - ml) % 64) .. "\0\0\0\0"
		.. string.char(band(rshift(bits, 24), 255), band(rshift(bits, 16), 255), band(rshift(bits, 8), 255), band(bits, 255))
	local w = {}
	for chunk = 1, #msg, 64 do
		for i = 0, 15 do
			local a, b, c, d = string.byte(msg, chunk + i * 4, chunk + i * 4 + 3)
			w[i] = bor(lshift(a, 24), lshift(b, 16), lshift(c, 8), d)
		end
		for i = 16, 63 do
			local x, y = w[i - 15], w[i - 2]
			local s0 = bxor(rrot(x, 7), rrot(x, 18), rshift(x, 3))
			local s1 = bxor(rrot(y, 17), rrot(y, 19), rshift(y, 10))
			w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % M32
		end
		local a, b, c, d, e, f, g, h = unpack(H)
		for i = 0, 63 do
			local S1  = bxor(rrot(e, 6), rrot(e, 11), rrot(e, 25))
			local ch  = bxor(band(e, f), band(bnot(e), g))
			local t1  = (h + S1 + ch + K[i + 1] + w[i]) % M32
			local S0  = bxor(rrot(a, 2), rrot(a, 13), rrot(a, 22))
			local maj = bxor(band(a, b), band(a, c), band(b, c))
			local t2  = (S0 + maj) % M32
			h, g, f, e, d, c, b, a = g, f, e, (d + t1) % M32, c, b, a, (t1 + t2) % M32
		end
		H[1] = (H[1] + a) % M32; H[2] = (H[2] + b) % M32; H[3] = (H[3] + c) % M32; H[4] = (H[4] + d) % M32
		H[5] = (H[5] + e) % M32; H[6] = (H[6] + f) % M32; H[7] = (H[7] + g) % M32; H[8] = (H[8] + h) % M32
	end
	return string.format(string.rep("%08x", 8), unpack(H))
end

-- ================= HTTP / Platoboost =================
local onMessage = function(_) end

local function http(opts)
	if not fRequest then return nil end
	local ok, res = pcall(fRequest, opts)
	if ok and type(res) == "table" then return res end
	return nil
end

local function decode(body)
	local ok, data = pcall(HttpService.JSONDecode, HttpService, body or "")
	return ok and data or nil
end

local function getJSON(url)
	local r = http({ Url = url, Method = "GET" })
	if r and r.StatusCode == 200 then return decode(r.Body) end
	return nil
end

local function num(n) return string.format("%.0f", n) end

-- download a script: game:HttpGet first, request() as fallback (some mobile executors lack HttpGet)
local function fetch(url)
	local ok, body = pcall(function() return game:HttpGet(url) end)
	if ok and type(body) == "string" and body ~= "" then return body end
	local r = http({ Url = url, Method = "GET" })
	if r and r.StatusCode == 200 and type(r.Body) == "string" and r.Body ~= "" then return r.Body end
	return nil, "download failed"
end

-- api.platoboost.com now redirects to an unrelated site: never use it.
-- A host is accepted only if it answers the real Platoboost JSON ({"success":true}) or rate-limits us.
local HOSTS = { "https://api.platoboost.app", "https://api.platoboost.net" }
local host = HOSTS[1]
local function pickHost()
	for _, h in ipairs(HOSTS) do
		local r = http({ Url = h .. "/public/connectivity", Method = "GET" })
		if r and r.StatusCode == 429 then host = h; return end
		if r and r.StatusCode == 200 then
			local d = decode(r.Body)
			if d and d.success == true then host = h; return end
		end
	end
	host = HOSTS[1]
end

local okHwid, hwid = pcall(fHwid)
local identifier = sha256(tostring((okHwid and hwid) or LP.UserId))
local cachedLink, cachedTime = "", 0
local requestSending = false

local function nonce()
	local s = ""
	for _ = 1, 16 do s = s .. string.char(math.random(97, 122)) end
	return s
end

local function checkHash(data, n)
	if not CFG.USE_NONCE then return true end
	if data.hash == sha256("true-" .. n .. "-" .. CFG.SECRET) then return true end
	onMessage("failed to verify integrity.")
	return false
end

local function cacheLink(quiet)
	local say = quiet and function(_) end or function(msg) onMessage(msg) end
	if cachedTime + 600 >= os.time() and cachedLink ~= "" then return true, cachedLink end
	local r = http({
		Url = host .. "/public/start", Method = "POST",
		Body = HttpService:JSONEncode({ service = CFG.SERVICE, identifier = identifier }),
		Headers = { ["Content-Type"] = "application/json" },
	})
	if r and r.StatusCode == 200 then
		local d = decode(r.Body)
		if d and d.success == true and d.data and d.data.url then
			cachedLink, cachedTime = d.data.url, os.time()
			return true, cachedLink
		end
		say((d and d.message) or "Failed to get link."); return false
	elseif r and r.StatusCode == 429 then
		say("rate limited, wait 20 seconds and try again."); return false
	end
	say("Failed to get link."); return false
end

-- Both return: ok, kind. kind = "invalid" (server refused the key) or "error" (could not check).
local function redeemKey(key)
	local n = nonce()
	local body = { identifier = identifier, key = key }
	if CFG.USE_NONCE then body.nonce = n end
	local r = http({
		Url = host .. "/public/redeem/" .. tostring(CFG.SERVICE), Method = "POST",
		Body = HttpService:JSONEncode(body), Headers = { ["Content-Type"] = "application/json" },
	})
	if not r then onMessage("no response from server."); return false, "error" end
	if r.StatusCode == 429 then onMessage("rate limited, wait 20 seconds and try again."); return false, "error" end
	if r.StatusCode ~= 200 then onMessage("server error, try again later."); return false, "error" end
	local d = decode(r.Body)
	if not d then onMessage("bad server response."); return false, "error" end
	if d.success == true then
		if d.data and d.data.valid == true then
			if checkHash(d.data, n) then return true end
			return false, "error"
		end
		onMessage("key is invalid."); return false, "invalid"
	end
	if type(d.message) == "string" and d.message:sub(1, 27) == "unique constraint violation" then
		onMessage("you already have an active key, wait for it to expire.")
	else
		onMessage(d.message or "key is invalid.")
	end
	return false, "invalid"
end

local function verifyKey(key)
	if requestSending then onMessage("a request is already being sent, slow down."); return false, "error" end
	requestSending = true
	local n = nonce()
	local url = host .. "/public/whitelist/" .. tostring(CFG.SERVICE)
		.. "?identifier=" .. identifier .. "&key=" .. HttpService:UrlEncode(key)
	if CFG.USE_NONCE then url = url .. "&nonce=" .. n end
	local r = http({ Url = url, Method = "GET" })
	requestSending = false

	if not r then onMessage("no response from server."); return false, "error" end
	if r.StatusCode == 429 then onMessage("rate limited, wait 20 seconds and try again."); return false, "error" end
	if r.StatusCode ~= 200 then onMessage("server error, try again later."); return false, "error" end
	local d = decode(r.Body)
	if not d then onMessage("bad server response."); return false, "error" end
	if d.success ~= true then onMessage(d.message or "key is invalid."); return false, "invalid" end
	if d.data and d.data.valid == true then
		if checkHash(d.data, n) then return true end
		return false, "error"
	end
	if key:sub(1, 4) == "KEY_" then return redeemKey(key) end
	onMessage("key is invalid."); return false, "invalid"
end

-- ================= Live Roblox data (names, player counts, pictures) =================
local Live = { universe = {}, info = {} }

function Live.universeOf(placeId)
	if not placeId or placeId == 0 then return nil end
	if placeId == game.PlaceId then return game.GameId end
	local known = Live.universe[placeId]
	if known ~= nil then return known or nil end
	local d = getJSON("https://apis.roblox.com/universes/v1/places/" .. num(placeId) .. "/universe")
	local u = d and tonumber(d.universeId) or false
	Live.universe[placeId] = u
	return u or nil
end

function Live.refresh(ids)
	if #ids == 0 then return false end
	local d = getJSON("https://games.roblox.com/v1/games?universeIds=" .. table.concat(ids, ","))
	if d and type(d.data) == "table" then
		for _, g in ipairs(d.data) do
			local id = tonumber(g.id)
			if id then Live.info[id] = { name = g.name, playing = tonumber(g.playing) or 0 } end
		end
		return true
	end
	return false
end

-- Downloads a picture to a file and returns an asset the game can display (executor feature).
local function cacheImage(url, file, fresh)
	if not (fAsset and writefile and fRequest) then return nil end
	local ok, res = pcall(function()
		if fresh or not (isfile and isfile(file)) then
			local r = fRequest({ Url = url, Method = "GET" })
			if type(r) ~= "table" or r.StatusCode ~= 200 or type(r.Body) ~= "string" or #r.Body < 200 then return nil end
			writefile(file, r.Body)
		end
		return fAsset(file)
	end)
	return (ok and type(res) == "string" and res ~= "") and res or nil
end

-- ================= Strings =================
local STR = {
	en = {
		sp_connect   = "Connecting...",
		sp_key       = "Checking your key...",
		sp_ready     = "Ready",
		key_sub      = "Key verification",
		key_label    = "Access key",
		key_hint     = "Paste your key here",
		get_key      = "Get key",
		validate     = "Validate",
		step1        = "Copy the link",
		step2        = "Do the steps",
		step3        = "Paste the key",
		hint_start   = "Click Get key to start.",
		copied       = "Link copied. Open it in your browser, then paste the key.",
		link_is      = "Link: ",
		checking     = "Checking...",
		valid        = "Key valid!",
		invalid      = "Invalid key.",
		net_error    = "Could not check the key. Try again.",
		no_request   = "Your executor does not support HTTP requests.",
		key_valid    = "Key valid %d h",
		discord      = "Discord",
		discord_copy = "Discord link copied.",
		premium      = "💎  Want a Premium key? Join our Discord",
		premium_copy = "Discord link copied! Open a ticket in #support for a Premium key.",
		premium_label = "Premium",
		home         = "Home",
		scripts      = "Scripts",
		account      = "Account",
		settings     = "Settings",
		sub_home     = "Welcome back, %s",
		sub_scripts  = "%d available",
		sub_account  = "Your key and your profile",
		sub_settings = "Preferences",
		game_found   = "GAME DETECTED",
		st_none      = "No script for this game",
		st_loading   = "Loading...",
		st_loaded    = "Script loaded",
		st_error     = "Loading error",
		playing      = "%s playing",
		t_key        = "KEY",
		t_session    = "SESSION",
		acc_access   = "Access",
		free         = "Free",
		free_access  = "Free access",
		link_copied  = "%s link copied. Open it in your browser.",
		t_exec       = "EXECUTOR",
		t_perf       = "PERFORMANCE",
		left         = "left",
		expired      = "expired",
		features     = "FEATURES",
		no_features  = "The features of the loaded script will appear here.",
		search       = "Search a script...",
		tag_this     = "This game",
		tag_uni      = "Universal",
		tag_other    = "Other game",
		launch       = "Launch",
		launched     = "Launched",
		join         = "Join",
		joining      = "Joining %s...",
		demo_name    = "UI preview",
		acc_key      = "Key",
		acc_time     = "Time left",
		acc_system   = "Key system",
		free_key     = "Free key",
		premium_key  = "Premium key",
		copy         = "Copy",
		key_copied   = "Key copied.",
		change_key   = "Change key",
		set_lang     = "Language",
		set_lang_sub = "Language of the interface",
		set_bind     = "Toggle key",
		set_bind_sub = "Shows or hides the hub",
		press_key    = "Press a key...",
		unload       = "Close the hub",
		n_loaded     = "%s loaded",
		n_error      = "%s: loading error",
		welcome      = "Hub ready. Press %s to hide it.",
	},
	fr = {
		sp_connect   = "Connexion...",
		sp_key       = "Vérification de ta clé...",
		sp_ready     = "Prêt",
		key_sub      = "Vérification de la clé",
		key_label    = "Clé d'accès",
		key_hint     = "Colle ta clé ici",
		get_key      = "Obtenir la clé",
		validate     = "Valider",
		step1        = "Copier le lien",
		step2        = "Les étapes",
		step3        = "Coller la clé",
		hint_start   = "Clique sur « Obtenir la clé » pour commencer.",
		copied       = "Lien copié. Ouvre-le dans ton navigateur, puis colle la clé.",
		link_is      = "Lien : ",
		checking     = "Vérification...",
		valid        = "Clé valide !",
		invalid      = "Clé invalide.",
		net_error    = "Impossible de vérifier la clé. Réessaie.",
		no_request   = "Ton executor ne supporte pas les requêtes HTTP.",
		key_valid    = "Clé valable %d h",
		discord      = "Discord",
		discord_copy = "Lien Discord copié.",
		premium      = "💎  Envie d'une clé Premium ? Rejoins notre Discord",
		premium_copy = "Lien Discord copié ! Ouvre un ticket dans #support pour une clé Premium.",
		premium_label = "Premium",
		home         = "Accueil",
		scripts      = "Scripts",
		account      = "Compte",
		settings     = "Paramètres",
		sub_home     = "Content de te revoir, %s",
		sub_scripts  = "%d disponibles",
		sub_account  = "Ta clé et ton profil",
		sub_settings = "Préférences",
		game_found   = "JEU DÉTECTÉ",
		st_none      = "Aucun script pour ce jeu",
		st_loading   = "Chargement...",
		st_loaded    = "Script chargé",
		st_error     = "Erreur de chargement",
		playing      = "%s joueurs",
		t_key        = "CLÉ",
		t_session    = "SESSION",
		acc_access   = "Accès",
		free         = "Gratuit",
		free_access  = "Accès gratuit",
		link_copied  = "Lien %s copié. Ouvre-le dans ton navigateur.",
		t_exec       = "EXECUTOR",
		t_perf       = "PERFORMANCES",
		left         = "restant",
		expired      = "expirée",
		features     = "FONCTIONS",
		no_features  = "Les fonctions du script chargé apparaîtront ici.",
		search       = "Rechercher un script...",
		tag_this     = "Ce jeu",
		tag_uni      = "Universel",
		tag_other    = "Autre jeu",
		launch       = "Lancer",
		launched     = "Lancé",
		join         = "Rejoindre",
		joining      = "Connexion à %s...",
		demo_name    = "Aperçu de l'interface",
		acc_key      = "Clé",
		acc_time     = "Temps restant",
		acc_system   = "Système de clé",
		free_key     = "Clé gratuite",
		premium_key  = "Clé Premium",
		copy         = "Copier",
		key_copied   = "Clé copiée.",
		change_key   = "Changer de clé",
		set_lang     = "Langue",
		set_lang_sub = "Langue de l'interface",
		set_bind     = "Touche du hub",
		set_bind_sub = "Affiche ou masque le hub",
		press_key    = "Appuie sur une touche...",
		unload       = "Fermer le hub",
		n_loaded     = "%s chargé",
		n_error      = "%s : erreur de chargement",
		welcome      = "Hub prêt. Appuie sur %s pour le masquer.",
	},
}

local LANG = nil
local function T(k) return STR[LANG or "en"][k] or k end

-- ================= Lifetime helpers =================
local conns, i18nFns = {}, {}
local function bind(signal, fn) local c = signal:Connect(fn); conns[#conns + 1] = c; return c end
local function i18n(fn) i18nFns[#i18nFns + 1] = fn; fn() end
local function mark() return { #conns, #i18nFns } end
local function release(m)
	for i = #conns, m[1] + 1, -1 do
		local c = conns[i]
		pcall(function() c:Disconnect() end)
		conns[i] = nil
	end
	for i = #i18nFns, m[2] + 1, -1 do i18nFns[i] = nil end
end
local function setLang(code)
	LANG = code
	if writefile then pcall(writefile, CFG.LANG_SAVE, code) end
	for i = 1, #i18nFns do pcall(i18nFns[i]) end
end

if isfile and readfile and isfile(CFG.LANG_SAVE) then
	local saved = readfile(CFG.LANG_SAVE):gsub("%s", "")
	if STR[saved] then LANG = saved end
end

local BIND = CFG.TOGGLE_KEY
if isfile and readfile and isfile(CFG.BIND_SAVE) then
	local ok, kc = pcall(function() return Enum.KeyCode[(readfile(CFG.BIND_SAVE):gsub("%s", ""))] end)
	if ok and kc then BIND = kc end
end

-- ================= Theme =================
local C = {
	BG0    = Color3.fromRGB(10, 9, 24),
	BG     = Color3.fromRGB(15, 13, 36),
	BG2    = Color3.fromRGB(23, 19, 56),
	PANEL  = Color3.fromRGB(25, 22, 58),
	LINE   = Color3.fromRGB(46, 42, 90),
	TEXT   = Color3.fromRGB(236, 234, 255),
	MUTED  = Color3.fromRGB(142, 137, 190),
	ACCENT = Color3.fromRGB(108, 76, 247),
	BLUE   = Color3.fromRGB(88, 116, 250),
	CYAN   = Color3.fromRGB(34, 211, 238),
	GOOD   = Color3.fromRGB(74, 222, 128),
	WARN   = Color3.fromRGB(251, 191, 36),
	BAD    = Color3.fromRGB(248, 113, 113),
	WHITE  = Color3.new(1, 1, 1),
	BLACK  = Color3.new(0, 0, 0),
}
local GRAD = ColorSequence.new(C.ACCENT, C.CYAN)
local F_REG, F_MED, F_BOLD = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold
local CENTER = Enum.TextXAlignment.Center

-- ================= UI kit =================
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.IgnoreGuiInset, gui.DisplayOrder =
	"NYXEL", false, Enum.ZIndexBehavior.Sibling, true, 9999
pcall(function() if syn and syn.protect_gui then syn.protect_gui(gui) end end)
local okParent = pcall(function() gui.Parent = (gethui and gethui()) or game:GetService("CoreGui") end)
if not okParent or not gui.Parent then gui.Parent = LP:WaitForChild("PlayerGui") end

local function new(class, props, kids)
	local o = Instance.new(class)
	if o:IsA("GuiObject") then o.BorderSizePixel = 0 end
	local parent
	for k, v in pairs(props or {}) do
		if k == "Parent" then parent = v else o[k] = v end
	end
	for _, kid in ipairs(kids or {}) do kid.Parent = o end
	if parent then o.Parent = parent end
	return o
end

local function corner(r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }) end
local function round() return new("UICorner", { CornerRadius = UDim.new(1, 0) }) end
local function stroke(col, transp, thick)
	return new("UIStroke", {
		Color = col or C.LINE, Transparency = transp or 0, Thickness = thick or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end
local function gradient(rot, seq)
	return new("UIGradient", { Rotation = rot or 0, Color = seq or GRAD })
end
local function pad(l, t, r, b)
	return new("UIPadding", {
		PaddingLeft = UDim.new(0, l or 0), PaddingTop = UDim.new(0, t or 0),
		PaddingRight = UDim.new(0, r or 0), PaddingBottom = UDim.new(0, b or 0),
	})
end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quint, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function label(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or F_REG
	props.TextColor3 = props.TextColor3 or C.TEXT
	props.TextSize = props.TextSize or 13
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	if props.TextTruncate == nil then props.TextTruncate = Enum.TextTruncate.AtEnd end
	props.Text = props.Text or ""
	return new("TextLabel", props)
end

local function textWidth(str, size, font)
	local ok, v = pcall(function() return TextService:GetTextSize(str, size, font, Vector2.new(2000, 100)) end)
	return ((ok and v) and v.X or (#str * size * 0.55)) + 2
end

-- slowly rotating gradients (window borders)
local spinners = {}
bind(RunService.Heartbeat, function(dt)
	for g, speed in pairs(spinners) do
		if g.Parent then g.Rotation = (g.Rotation + dt * speed) % 360 else spinners[g] = nil end
	end
end)

local function glowStroke(parent, transp)
	local s = stroke(C.WHITE, transp or 0.3, 1.2)
	local g = gradient(45, ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.ACCENT), ColorSequenceKeypoint.new(0.5, C.CYAN), ColorSequenceKeypoint.new(1, C.ACCENT),
	}))
	g.Parent = s
	s.Parent = parent
	spinners[g] = 35
	return s
end

local function shadow(parent, transp)
	return new("ImageLabel", {
		Name = "Shadow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 4),
		Size = UDim2.new(1, 47, 1, 47), BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
		ImageColor3 = C.BLACK, ImageTransparency = transp or 0.4, ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450), ZIndex = 0, Parent = parent,
	})
end

local function fit(w, h)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.max(0.45, math.min(1, (vp.X - 20) / w, (vp.Y - 20) / h))
end

-- A window: shadow + rounded gradient body + animated border, with an open/close animation.
local function window(w, h)
	local root = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, Parent = gui,
	})
	local sc = new("UIScale", { Scale = fit(w, h) * 0.9, Parent = root })
	shadow(root)
	local body = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.WHITE, ClipsDescendants = true, Active = true, Parent = root,
	}, { corner(14), gradient(40, ColorSequence.new(C.BG2, C.BG0)) })
	glowStroke(body)
	-- frees the mouse in games that lock it (first person, shift lock)
	new("TextButton", { Modal = true, Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Text = "", Parent = root })
	tween(sc, 0.4, { Scale = fit(w, h) }, Enum.EasingStyle.Back)

	local win = { root = root, body = body, scale = sc, w = w, h = h }
	function win:Close()
		tween(sc, 0.16, { Scale = sc.Scale * 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.16, function() root:Destroy() end)
	end
	return win
end

local function dragHandle(parent, size)
	local h = new("TextButton", {
		Name = "DragHandle", Size = size, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = parent,
	})
	return h
end

local function draggable(handle, target)
	local st = { moved = false }
	local dragging, startInput, startPos = false, nil, nil
	bind(handle.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startInput, startPos, st.moved = true, i.Position, target.Position, false
		end
	end)
	bind(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if math.abs(d.X) + math.abs(d.Y) > 4 then st.moved = true end
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	bind(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	return st
end

-- Button. p.style: "primary" (gradient) | "outline" (cyan) | "danger" (red) | "ghost" (panel)
local function Btn(p)
	local style = p.style or "primary"
	local r = p.radius or 8
	local holder = new("Frame", {
		Size = p.Size, Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = p.LayoutOrder or 0, BackgroundColor3 = C.PANEL, Parent = p.Parent,
	}, { corner(r) })
	local textCol, hoverCol = C.TEXT, C.WHITE
	if style == "primary" then
		holder.BackgroundColor3 = C.WHITE
		gradient(15, ColorSequence.new(C.ACCENT, C.BLUE)).Parent = holder
		textCol = C.WHITE
	elseif style == "outline" then
		holder.BackgroundTransparency = 1
		stroke(C.CYAN, 0.25).Parent = holder
		textCol, hoverCol = C.CYAN, C.CYAN
	elseif style == "danger" then
		holder.BackgroundTransparency = 1
		stroke(C.BAD, 0.35).Parent = holder
		textCol, hoverCol = C.BAD, C.BAD
	else
		stroke(C.LINE).Parent = holder
	end
	local hover = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = hoverCol, BackgroundTransparency = 1, Parent = holder,
	}, { corner(r) })
	local b = new("TextButton", {
		Name = p.Name or "Button", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false,
		Text = p.Text or "", Font = p.Font or F_MED, TextSize = p.TextSize or 13, TextColor3 = textCol, Parent = holder,
	})
	local o = { frame = holder, btn = b, enabled = true }
	b.MouseEnter:Connect(function() if o.enabled then tween(hover, 0.15, { BackgroundTransparency = 0.9 }) end end)
	b.MouseLeave:Connect(function() tween(hover, 0.25, { BackgroundTransparency = 1 }) end)
	b.MouseButton1Down:Connect(function() if o.enabled then tween(hover, 0.08, { BackgroundTransparency = 0.78 }) end end)
	b.MouseButton1Up:Connect(function() tween(hover, 0.25, { BackgroundTransparency = 0.9 }) end)
	function o:SetText(t) b.Text = t end
	function o:SetEnabled(v)
		o.enabled = v and true or false
		b.TextTransparency = o.enabled and 0 or 0.55
	end
	function o:OnClick(fn) b.MouseButton1Click:Connect(function() if o.enabled then fn() end end) end
	return o
end

local function card(props, r)
	props.BackgroundColor3 = props.BackgroundColor3 or C.PANEL
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 0.2 end
	local f = new("Frame", props, { corner(r or 10) })
	local s = stroke(C.LINE, 0.35)
	s.Parent = f
	return f, s
end

-- Small coloured pill with an optional status dot. o:Set(text, colour, withDot)
local function chip(parent, order)
	local f = new("Frame", {
		Size = UDim2.fromOffset(40, 20), BackgroundColor3 = C.CYAN, BackgroundTransparency = 0.86,
		LayoutOrder = order or 0, Parent = parent,
	}, { round() })
	local dot = new("Frame", {
		Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 8, 0.5, -3), BackgroundColor3 = C.CYAN, Visible = false, Parent = f,
	}, { round() })
	local l = label({
		Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = 11, Font = F_MED,
		TextTruncate = Enum.TextTruncate.None, Parent = f,
	})
	local o = { frame = f }
	function o:Set(txt, col, withDot)
		col = col or C.CYAN
		local off = withDot and 12 or 0
		dot.Visible = withDot and true or false
		dot.BackgroundColor3 = col
		f.BackgroundColor3 = col
		l.TextColor3 = col
		l.Text = txt
		l.Position = UDim2.fromOffset(8 + off, 0)
		l.Size = UDim2.new(1, -16 - off, 1, 0)
		f.Size = UDim2.fromOffset(textWidth(txt, 11, F_MED) + 18 + off, 20)
	end
	return o
end

-- Progress bar. o:Set(0..1, colour)
local function progress(parent, pos, size)
	local track = new("Frame", { Size = size, Position = pos, BackgroundColor3 = C.LINE, BackgroundTransparency = 0.3, Parent = parent }, { round() })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.WHITE, Parent = track }, { round(), gradient(0) })
	local o = { track = track, fill = fill }
	function o:Set(frac, animate)
		frac = math.clamp(frac, 0, 1)
		if animate then tween(fill, 0.4, { Size = UDim2.fromScale(frac, 1) }) else fill.Size = UDim2.fromScale(frac, 1) end
	end
	return o
end

-- Vertical scrolling list whose canvas follows its content (also under a UIScale).
local function scroller(parent, pos, size, gap, getScale)
	local s = new("ScrollingFrame", {
		Size = size or UDim2.fromScale(1, 1), Position = pos or UDim2.new(), BackgroundTransparency = 1,
		ScrollBarThickness = 3, ScrollBarImageColor3 = C.ACCENT, ScrollBarImageTransparency = 0.3,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), Parent = parent,
	})
	local lay = new("UIListLayout", { Padding = UDim.new(0, gap or 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	pad(0, 0, 9, 0).Parent = s
	local function upd()
		local k = (getScale and getScale()) or 1
		if k <= 0 then k = 1 end
		s.CanvasSize = UDim2.fromOffset(0, lay.AbsoluteContentSize.Y / k + 6)
	end
	lay:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(upd)
	upd()
	return s
end

-- ================= Logo =================
local LOGO_ASSET = nil

local function logo(parent, size, pos, anchor)
	local box = new("Frame", {
		Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), AnchorPoint = anchor or Vector2.new(0, 0),
		BackgroundColor3 = C.BG0, ClipsDescendants = true, Parent = parent,
	}, { corner(math.floor(size * 0.26)) })
	if LOGO_ASSET then
		new("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = LOGO_ASSET, ScaleType = Enum.ScaleType.Crop, Parent = box,
		}, { corner(math.floor(size * 0.26)) })
		return box
	end
	-- drawn fallback: gradient moon, white star, cyan dot
	local s = math.floor(size * 0.6)
	new("Frame", {
		Size = UDim2.fromOffset(s, s), Position = UDim2.new(0.5, -s / 2 - size * 0.06, 0.5, -s / 2), BackgroundColor3 = C.WHITE, Parent = box,
	}, { round(), gradient(70) })
	local cut = math.floor(s * 0.8)
	new("Frame", {
		Size = UDim2.fromOffset(cut, cut), Position = UDim2.new(0.5, -cut / 2 + size * 0.1, 0.5, -cut / 2 - size * 0.08),
		BackgroundColor3 = C.BG0, Parent = box,
	}, { round() })
	local st = math.max(3, math.floor(size * 0.13))
	new("Frame", {
		Size = UDim2.fromOffset(st, st), Position = UDim2.new(0.5, size * 0.1, 0.5, -st / 2), Rotation = 45, BackgroundColor3 = C.WHITE, Parent = box,
	}, { corner(1) })
	local dt = math.max(2, math.floor(size * 0.06))
	new("Frame", {
		Size = UDim2.fromOffset(dt, dt), Position = UDim2.new(0.5, size * 0.26, 0.5, -size * 0.2), BackgroundColor3 = C.CYAN, Parent = box,
	}, { round() })
	return box
end

local function brand(parent, pos, size, textSize)
	local l = label({ Size = size, Position = pos, Text = CFG.NAME, Font = F_BOLD, TextSize = textSize or 17, TextColor3 = C.WHITE, Parent = parent })
	gradient(0, ColorSequence.new(Color3.fromRGB(196, 181, 253), C.CYAN)).Parent = l
	return l
end

-- ================= Toasts =================
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -16), Size = UDim2.fromOffset(310, 400),
	BackgroundTransparency = 1, Parent = gui,
}, { new("UIListLayout", {
	VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder,
}) })
local toastN = 0

local function notify(msg, kind)
	toastN = toastN + 1
	local col = (kind == "bad" and C.BAD) or (kind == "good" and C.GOOD) or C.CYAN
	local slot = new("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, LayoutOrder = toastN, Parent = toastHolder })
	local box = new("Frame", {
		Size = UDim2.fromScale(1, 1), Position = UDim2.new(1, 30, 0, 0), BackgroundColor3 = C.BG, ClipsDescendants = true, Parent = slot,
	}, { corner(10) })
	stroke(C.LINE).Parent = box
	new("Frame", { Size = UDim2.new(0, 3, 1, -20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = col, Parent = box }, { round() })
	label({ Size = UDim2.new(1, -36, 0, 16), Position = UDim2.fromOffset(24, 9), Text = CFG.NAME, Font = F_BOLD, TextSize = 12, Parent = box })
	label({
		Size = UDim2.new(1, -36, 0, 28), Position = UDim2.fromOffset(24, 27), Text = tostring(msg), TextSize = 11, TextColor3 = C.MUTED,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = box,
	})
	local line = new("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = col, BackgroundTransparency = 0.4, Parent = box })
	tween(box, 0.4, { Position = UDim2.new() })
	tween(line, 3.6, { Size = UDim2.new(0, 0, 0, 2) }, Enum.EasingStyle.Linear)
	task.delay(3.6, function()
		if not slot.Parent then return end
		tween(box, 0.3, { Position = UDim2.new(1, 30, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.wait(0.32)
		slot:Destroy()
	end)
end

-- ================= Saved key / formatting =================
local function readSaved()
	if not (isfile and readfile and isfile(CFG.SAVE)) then return nil end
	local key, at = readfile(CFG.SAVE):match("^%s*(%S+)%s*(%d*)")
	if not key or key == "" then return nil end
	return key, tonumber(at) or os.time()
end
local function writeSaved(key, at) if writefile then pcall(writefile, CFG.SAVE, key .. "\n" .. tostring(at)) end end
local function clearSaved() if delfile and isfile and isfile(CFG.SAVE) then pcall(delfile, CFG.SAVE) end end

local function fmtLeft(sec)
	if sec == math.huge then return T("premium_label") end
	if sec <= 0 then return T("expired") end
	local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
	if h > 0 then return string.format("%d h %02d", h, m) end
	return string.format("%d min", math.max(m, 1))
end

local function fmtClock(sec)
	sec = math.max(0, math.floor(sec))
	local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
	if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
	return string.format("%02d:%02d", m, s)
end

local function fmtCount(n)
	if n >= 1e6 then return string.format("%.1fM", n / 1e6) end
	if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
	return tostring(math.floor(n))
end

local showKey -- forward declaration
local activeHub = nil

-- ================= Hub: feature API (controls added by game scripts) =================
local function makeAPI(hub)
	local API = {}
	local function row(h)
		hub.order = hub.order + 1
		hub.empty.Visible = false
		return new("Frame", {
			Size = UDim2.new(1, 0, 0, h or 40), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.3,
			LayoutOrder = hub.order, ClipsDescendants = true, Parent = hub.home,
		}, { corner(8) })
	end

	function API:Section(name)
		hub.order = hub.order + 1
		hub.empty.Visible = false
		label({
			Size = UDim2.new(1, 0, 0, 22), Text = string.upper(tostring(name)), TextSize = 10, Font = F_BOLD,
			TextColor3 = C.CYAN, LayoutOrder = hub.order, Parent = hub.home,
		})
	end

	function API:Label(txt)
		hub.order = hub.order + 1
		hub.empty.Visible = false
		local l = label({
			Size = UDim2.new(1, 0, 0, 20), Text = tostring(txt), TextSize = 12, TextColor3 = C.MUTED,
			LayoutOrder = hub.order, Parent = hub.home,
		})
		return { Set = function(_, v) l.Text = tostring(v) end }
	end

	function API:Toggle(name, default, cb)
		local r = row(40)
		label({ Size = UDim2.new(1, -72, 1, 0), Position = UDim2.fromOffset(12, 0), Text = tostring(name), Parent = r })
		local track = new("Frame", { Size = UDim2.fromOffset(36, 20), Position = UDim2.new(1, -48, 0.5, -10), BackgroundColor3 = C.LINE, Parent = r }, { round() })
		local knob = new("Frame", { Size = UDim2.fromOffset(14, 14), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.MUTED, Parent = track }, { round() })
		local hit = new("TextButton", { Name = "Toggle", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = r })
		local state = default and true or false
		local function render(t)
			tween(track, t, { BackgroundColor3 = state and C.ACCENT or C.LINE })
			tween(knob, t, { Position = UDim2.fromOffset(state and 19 or 3, 3), BackgroundColor3 = state and C.WHITE or C.MUTED })
		end
		render(0)
		local obj = {}
		function obj:Set(v)
			state = v and true or false
			render(0.2)
			if cb then task.spawn(pcall, cb, state) end
		end
		function obj:Get() return state end
		hit.MouseButton1Click:Connect(function() obj:Set(not state) end)
		if state and cb then task.spawn(pcall, cb, state) end
		return obj
	end

	function API:Button(name, cb)
		hub.order = hub.order + 1
		hub.empty.Visible = false
		local b = Btn({ Size = UDim2.new(1, 0, 0, 36), Text = tostring(name), style = "ghost", LayoutOrder = hub.order, Parent = hub.home })
		b:OnClick(function() if cb then task.spawn(pcall, cb) end end)
		return b
	end

	function API:Slider(name, min, max, default, cb)
		local r = row(54)
		label({ Size = UDim2.new(1, -90, 0, 18), Position = UDim2.fromOffset(12, 8), Text = tostring(name), Parent = r })
		local valL = label({
			Size = UDim2.fromOffset(70, 18), Position = UDim2.new(1, -82, 0, 8), TextColor3 = C.CYAN, Font = F_MED,
			TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
		})
		local bar = new("Frame", { Size = UDim2.new(1, -24, 0, 4), Position = UDim2.fromOffset(12, 37), BackgroundColor3 = C.LINE, Parent = r }, { round() })
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.WHITE, Parent = bar }, { round(), gradient(0) })
		local knob = new("Frame", {
			Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = C.WHITE, Parent = bar,
		}, { round() })
		local hit = new("TextButton", {
			Name = "Slider", Size = UDim2.new(1, -24, 0, 24), Position = UDim2.fromOffset(12, 27), BackgroundTransparency = 1, Text = "", Parent = r,
		})
		min, max = tonumber(min) or 0, tonumber(max) or 100
		local value = math.clamp(tonumber(default) or min, min, max)
		local function set(v, fire)
			value = math.clamp(math.floor(v + 0.5), min, max)
			local frac = (value - min) / math.max(max - min, 1)
			fill.Size = UDim2.fromScale(frac, 1)
			knob.Position = UDim2.fromScale(frac, 0.5)
			valL.Text = tostring(value)
			if fire and cb then task.spawn(pcall, cb, value) end
		end
		set(value, false)
		local dragging = false
		local function fromX(x)
			set(min + (max - min) * math.clamp((x - hit.AbsolutePosition.X) / math.max(hit.AbsoluteSize.X, 1), 0, 1), true)
		end
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				fromX(i.Position.X)
			end
		end)
		bind(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
				fromX(i.Position.X)
			end
		end)
		bind(UIS.InputEnded, function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
		end)
		return { Set = function(_, v) set(tonumber(v) or min, true) end, Get = function() return value end }
	end

	function API:Dropdown(name, options, default, cb)
		options = options or {}
		local r = row(40)
		label({ Size = UDim2.new(0.5, -12, 0, 40), Position = UDim2.fromOffset(12, 0), Text = tostring(name), Parent = r })
		local cur = label({
			Size = UDim2.new(0.5, -40, 0, 40), Position = UDim2.new(0.5, 0, 0, 0), TextColor3 = C.CYAN, Font = F_MED,
			TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
		})
		local arrow = label({
			Size = UDim2.fromOffset(20, 40), Position = UDim2.new(1, -30, 0, 0), Text = "›", TextSize = 18, Rotation = 90,
			TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = r,
		})
		local head = new("TextButton", { Name = "Dropdown", Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = "", Parent = r })
		local value = default
		if value == nil then value = options[1] end
		cur.Text = tostring(value == nil and "" or value)
		local open = false
		local function setOpen(v)
			open = v
			tween(r, 0.25, { Size = UDim2.new(1, 0, 0, open and (46 + #options * 30) or 40) })
			tween(arrow, 0.25, { Rotation = open and 270 or 90 })
		end
		local obj = {}
		function obj:Set(v)
			value = v
			cur.Text = tostring(v)
			if cb then task.spawn(pcall, cb, v) end
		end
		function obj:Get() return value end
		for i, opt in ipairs(options) do
			local ob = new("TextButton", {
				Name = "Option", Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 42 + (i - 1) * 30),
				BackgroundColor3 = C.BG0, BackgroundTransparency = 0.4, AutoButtonColor = false, Text = tostring(opt),
				Font = F_REG, TextSize = 12, TextColor3 = C.TEXT, Parent = r,
			}, { corner(6) })
			ob.MouseEnter:Connect(function() tween(ob, 0.15, { BackgroundTransparency = 0 }) end)
			ob.MouseLeave:Connect(function() tween(ob, 0.2, { BackgroundTransparency = 0.4 }) end)
			ob.MouseButton1Click:Connect(function() obj:Set(opt); setOpen(false) end)
		end
		head.MouseButton1Click:Connect(function() setOpen(not open) end)
		return obj
	end

	function API:Notify(msg, kind) notify(msg, kind) end
	return API
end

-- Built-in preview so the interface can be judged without a real script (CFG.DEMO).
local function demoScript(N)
	N:Toggle("Example toggle", true, function(on) N:Notify("Toggle: " .. tostring(on)) end)
	N:Toggle("Another toggle", false, function() end)
	N:Slider("Example slider", 0, 100, 40, function() end)
	N:Dropdown("Example list", { "Option A", "Option B", "Option C" }, "Option A", function(v) N:Notify("Selected: " .. tostring(v)) end)
	N:Button("Example button", function() N:Notify("Button clicked", "good") end)
	N:Label("Your scripts add their own controls here.")
end

-- ================= Hub: sidebar =================
local function hubSidebar(hub)
	local SB, HH, body = hub.SB, hub.H, hub.body
	local side = new("Frame", { Size = UDim2.new(0, SB, 1, 0), BackgroundColor3 = C.BG0, Parent = body }, { corner(14) })
	new("Frame", { Size = UDim2.new(0, 16, 1, 0), Position = UDim2.new(1, -16, 0, 0), BackgroundColor3 = C.BG0, Parent = side })
	new("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.4, Parent = side })

	logo(side, 36, UDim2.fromOffset(16, 16))
	brand(side, UDim2.fromOffset(62, 16), UDim2.fromOffset(SB - 70, 20), 17)
	label({ Size = UDim2.fromOffset(SB - 70, 14), Position = UDim2.fromOffset(62, 37), Text = CFG.VERSION, TextSize = 10, TextColor3 = C.MUTED, Parent = side })
	draggable(dragHandle(side, UDim2.new(1, 0, 0, 70)), hub.win.root)

	hub.indicator = new("Frame", {
		Size = UDim2.fromOffset(3, 18), Position = UDim2.fromOffset(0, 87), BackgroundColor3 = C.WHITE, Parent = side,
	}, { round(), gradient(90) })

	for i, id in ipairs({ "home", "scripts", "account", "settings" }) do
		local y = 78 + (i - 1) * 40
		local item = new("TextButton", {
			Name = "nav_" .. id, Size = UDim2.fromOffset(SB - 20, 36), Position = UDim2.fromOffset(10, y),
			BackgroundColor3 = C.ACCENT, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = side,
		}, { corner(8) })
		local ic = label({
			Size = UDim2.fromOffset(24, 36), Position = UDim2.fromOffset(10, 0), Text = CFG.ICONS[id] or "•", TextSize = 17,
			Font = F_BOLD, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = item,
		})
		local tx = label({ Size = UDim2.new(1, -52, 1, 0), Position = UDim2.fromOffset(42, 0), Font = F_MED, TextColor3 = C.MUTED, Parent = item })
		i18n(function() tx.Text = T(id) end)
		hub.nav[id] = { item = item, ic = ic, tx = tx, y = y }
		item.MouseEnter:Connect(function() if hub.current ~= id then tween(item, 0.15, { BackgroundTransparency = 0.92 }) end end)
		item.MouseLeave:Connect(function() if hub.current ~= id then tween(item, 0.25, { BackgroundTransparency = 1 }) end end)
		item.MouseButton1Click:Connect(function() hub.show(id) end)
	end

	-- player card
	new("Frame", { Size = UDim2.new(1, -28, 0, 1), Position = UDim2.new(0, 14, 1, -66), BackgroundColor3 = C.LINE, BackgroundTransparency = 0.4, Parent = side })
	local av = new("ImageLabel", {
		Size = UDim2.fromOffset(34, 34), Position = UDim2.new(0, 14, 1, -50), BackgroundColor3 = C.PANEL,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. num(LP.UserId) .. "&w=150&h=150", Parent = side,
	}, { round() })
	stroke(C.ACCENT, 0.3).Parent = av
	label({ Size = UDim2.new(1, -70, 0, 16), Position = UDim2.new(0, 58, 1, -50), Text = LP.DisplayName, Font = F_MED, TextSize = 12, Parent = side })
	label({ Size = UDim2.new(1, -70, 0, 14), Position = UDim2.new(0, 58, 1, -33), Text = "@" .. LP.Name, TextSize = 10, TextColor3 = C.MUTED, Parent = side })
end

-- ================= Hub: home page =================
local function hubHome(hub)
	local page = hub.addPage("home")
	local home = scroller(page, nil, nil, 10, hub.getScale)
	hub.home = home
	local uni = game.GameId
	local iconUrl = "rbxthumb://type=GameIcon&id=" .. num(uni) .. "&w=150&h=150"

	-- hero banner: live game picture, name, status, players
	local hero = new("Frame", { Size = UDim2.new(1, 0, 0, 112), BackgroundColor3 = C.PANEL, LayoutOrder = 1, Parent = home }, { corner(12) })
	new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = iconUrl, ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Crop, Parent = hero,
	}, { corner(12) })
	local thumb = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
		Image = "rbxthumb://type=GameThumbnail&id=" .. num(uni) .. "&w=768&h=432", Parent = hero,
	}, { corner(12) })
	local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BG0, Parent = hero }, { corner(12) })
	new("UIGradient", { Transparency = NumberSequence.new(0.08, 0.7), Parent = shade })
	stroke(C.LINE, 0.3).Parent = hero

	local icon = new("ImageLabel", {
		Size = UDim2.fromOffset(72, 72), Position = UDim2.fromOffset(18, 20), BackgroundColor3 = C.BG0, Image = iconUrl, Parent = hero,
	}, { corner(12) })
	stroke(C.WHITE, 0.82).Parent = icon
	local found = label({ Size = UDim2.new(1, -124, 0, 14), Position = UDim2.fromOffset(106, 22), TextSize = 10, Font = F_BOLD, TextColor3 = C.CYAN, Parent = hero })
	i18n(function() found.Text = T("game_found") end)
	local nameL = label({ Size = UDim2.new(1, -124, 0, 22), Position = UDim2.fromOffset(106, 38), Text = "Roblox", TextSize = 17, Font = F_BOLD, Parent = hero })
	local chips = new("Frame", { Size = UDim2.new(1, -124, 0, 20), Position = UDim2.fromOffset(106, 68), BackgroundTransparency = 1, Parent = hero }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local statusChip = chip(chips, 1)
	local playChip = chip(chips, 2)
	playChip.frame.Visible = false

	hub.status, hub.statusName = "none", nil
	local STATUS_COL = { none = C.MUTED, loading = C.WARN, loaded = C.GOOD, error = C.BAD }
	local function renderStatus()
		local txt = T("st_" .. hub.status)
		if hub.status == "loaded" and hub.statusName then txt = hub.statusName .. " · " .. txt end
		statusChip:Set(txt, STATUS_COL[hub.status], true)
	end
	function hub.setStatus(kind, name)
		hub.status, hub.statusName = kind, name
		renderStatus()
	end
	i18n(renderStatus)

	local function renderLive()
		local info = Live.info[uni]
		if info then
			if info.name and info.name ~= "" then nameL.Text = info.name end
			playChip.frame.Visible = true
			playChip:Set(string.format(T("playing"), fmtCount(info.playing)), C.CYAN, false)
		end
	end
	hub.liveFns[#hub.liveFns + 1] = renderLive
	i18n(renderLive)

	task.spawn(function()
		local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
		if ok and type(info) == "table" and info.Name and not Live.info[uni] and nameL.Parent then nameL.Text = info.Name end
	end)
	-- if the direct thumbnail did not load, ask the Roblox thumbnails API for it
	task.spawn(function()
		task.wait(3)
		if not hub.alive or uni == 0 then return end
		local okL, isL = pcall(function() return thumb.IsLoaded end)
		if okL and isL then return end
		local d = getJSON("https://thumbnails.roblox.com/v1/games/multiget/thumbnails?universeIds=" .. num(uni)
			.. "&countPerUniverse=1&defaults=true&size=768x432&format=Png&isCircular=false")
		local t = d and d.data and d.data[1] and d.data[1].thumbnails and d.data[1].thumbnails[1]
		if t and type(t.imageUrl) == "string" and t.imageUrl ~= "" then
			local a = cacheImage(t.imageUrl, "nyxel_thumb.png", true)
			if a and thumb.Parent then thumb.Image = a end
		end
	end)

	-- stat tiles
	local tiles = new("Frame", { Size = UDim2.new(1, 0, 0, 64), BackgroundTransparency = 1, LayoutOrder = 2, Parent = home })
	local function tile(idx, titleKey)
		local f = card({ Size = UDim2.new(1 / 3, -6, 1, 0), Position = UDim2.new((idx - 1) / 3, (idx - 1) * 3, 0, 0), Parent = tiles })
		local t = label({ Size = UDim2.new(1, -24, 0, 12), Position = UDim2.fromOffset(12, 11), TextSize = 9, Font = F_BOLD, TextColor3 = C.MUTED, Parent = f })
		i18n(function() t.Text = T(titleKey) end)
		return f, label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 27), TextSize = 15, Font = F_BOLD, Parent = f })
	end
	local keyTile, keyV = tile(1, CFG.KEY_SYSTEM and "t_key" or "t_session")
	local keyBar = CFG.KEY_SYSTEM and progress(keyTile, UDim2.new(0, 12, 1, -10), UDim2.new(1, -24, 0, 3)) or nil
	local _, execV = tile(2, "t_exec")
	local _, perfV = tile(3, "t_perf")
	local okE, exName = pcall(function() return identifyexecutor and identifyexecutor() end)
	execV.Text = (okE and type(exName) == "string" and exName ~= "") and exName or "Unknown"

	hub.tickFns[#hub.tickFns + 1] = function(left, frac, fps, ping, session)
		if keyBar then
			keyV.Text = fmtLeft(left)
			keyV.TextColor3 = left > 0 and C.TEXT or C.BAD
			keyBar:Set(frac)
		else
			keyV.Text = fmtClock(session)
		end
		perfV.Text = string.format("%d FPS · %d ms", fps, ping)
	end

	-- features (filled by the script API)
	local head = label({ Size = UDim2.new(1, 0, 0, 18), TextSize = 10, Font = F_BOLD, TextColor3 = C.MUTED, LayoutOrder = 3, Parent = home })
	i18n(function() head.Text = T("features") end)
	hub.empty = card({ Size = UDim2.new(1, 0, 0, 52), LayoutOrder = 4, Parent = home })
	label({ Size = UDim2.fromOffset(20, 52), Position = UDim2.fromOffset(14, 0), Text = "ⓘ", TextSize = 15, Font = F_BOLD, TextColor3 = C.CYAN, Parent = hub.empty })
	local emptyL = label({ Size = UDim2.new(1, -54, 1, 0), Position = UDim2.fromOffset(40, 0), TextSize = 12, TextColor3 = C.MUTED, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = hub.empty })
	i18n(function() emptyL.Text = T("no_features") end)
end

-- ================= Hub: scripts page =================
local function hubScripts(hub)
	local page = hub.addPage("scripts")

	local searchBox = new("TextBox", {
		Name = "Search", Size = UDim2.new(1, -9, 0, 36), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.2, Text = "",
		TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED, ClearTextOnFocus = false, Font = F_REG, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = page,
	}, { corner(10), pad(14, 0, 14, 0) })
	local sStroke = stroke(C.LINE, 0.35)
	sStroke.Parent = searchBox
	searchBox.Focused:Connect(function() tween(sStroke, 0.2, { Color = C.ACCENT, Transparency = 0 }) end)
	searchBox.FocusLost:Connect(function() tween(sStroke, 0.2, { Color = C.LINE, Transparency = 0.35 }) end)
	i18n(function() searchBox.PlaceholderText = T("search") end)

	local list = scroller(page, UDim2.fromOffset(0, 46), UDim2.new(1, 0, 1, -46), 8, hub.getScale)

	local function stateOf(s)
		if s.demo or (#s.places == 0 and not s.universe) then return "uni" end
		if s.universe and s.universe == game.GameId then return "this" end
		for _, id in ipairs(s.places) do
			if id == game.PlaceId or id == game.GameId then return "this" end
		end
		return "other"
	end

	local entries = {}
	for _, s in ipairs(CFG.SCRIPTS) do entries[#entries + 1] = s end
	if CFG.DEMO then entries[#entries + 1] = { demo = true, places = {} } end
	local RANK = { this = 1, uni = 2, other = 3 }
	local TAG_COL = { this = C.GOOD, uni = C.ACCENT, other = C.MUTED }

	for idx, s in ipairs(entries) do
		local c = { s = s, state = stateOf(s), place = s.places[1] }
		if c.place == 0 then c.place = nil end
		if s.universe then c.universe = s.universe elseif c.state == "this" then c.universe = game.GameId end
		function c.name() return s.demo and T("demo_name") or s.name end

		local f, fStroke = card({ Size = UDim2.new(1, 0, 0, 68), LayoutOrder = RANK[c.state] * 100 + idx, Parent = list })
		f.MouseEnter:Connect(function() tween(fStroke, 0.2, { Color = C.ACCENT, Transparency = 0.1 }) end)
		f.MouseLeave:Connect(function() tween(fStroke, 0.3, { Color = C.LINE, Transparency = 0.35 }) end)

		local tileF = new("Frame", { Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.WHITE, Parent = f }, { corner(10), gradient(60) })
		label({ Size = UDim2.fromScale(1, 1), Text = "◆", TextSize = 20, Font = F_BOLD, TextColor3 = C.WHITE, TextXAlignment = CENTER, Parent = tileF })
		local img = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tileF }, { corner(10) })
		if c.universe and c.universe ~= 0 then
			img.Image = "rbxthumb://type=GameIcon&id=" .. num(c.universe) .. "&w=150&h=150"
		elseif c.place then
			img.Image = "rbxthumb://type=Asset&id=" .. num(c.place) .. "&w=150&h=150"
		end
		c.img = img

		local nameL = label({ Size = UDim2.new(1, -176, 0, 18), Position = UDim2.fromOffset(70, 14), Font = F_MED, TextSize = 14, Parent = f })
		local tag = chip(f)
		tag.frame.Position = UDim2.fromOffset(70, 37)
		local liveL = label({ Size = UDim2.new(1, -280, 0, 20), Position = UDim2.fromOffset(160, 37), TextSize = 11, TextColor3 = C.MUTED, Parent = f })

		local action = Btn({
			Name = "Action", Size = UDim2.fromOffset(88, 32), Position = UDim2.new(1, -98, 0.5, -16), TextSize = 12,
			style = (c.state == "other") and "ghost" or "primary", Parent = f,
		})

		function c.refresh()
			nameL.Text = c.name()
			tag:Set(T("tag_" .. c.state), TAG_COL[c.state], false)
			liveL.Position = UDim2.fromOffset(70 + tag.frame.Size.X.Offset + 8, 37)
			local info = c.universe and Live.info[c.universe]
			if info then
				liveL.Text = (info.name or "") .. " · " .. string.format(T("playing"), fmtCount(info.playing))
			else
				liveL.Text = ""
			end
			if c.state == "other" then
				action:SetText(T("join"))
				action:SetEnabled(c.place ~= nil)
			else
				action:SetText(hub.loaded[c] and T("launched") or T("launch"))
				action:SetEnabled(not hub.loaded[c])
			end
		end
		i18n(c.refresh)
		hub.liveFns[#hub.liveFns + 1] = c.refresh

		action:OnClick(function()
			if c.state == "other" then
				notify(string.format(T("joining"), c.name()))
				pcall(function() game:GetService("TeleportService"):Teleport(c.place, LP) end)
			else
				hub.run(c)
				hub.show("home")
			end
		end)

		c.frame = f
		hub.cards[#hub.cards + 1] = c
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local q = string.lower(searchBox.Text)
		for _, c in ipairs(hub.cards) do
			c.frame.Visible = (q == "") or (string.find(string.lower(c.name()), q, 1, true) ~= nil)
		end
	end)

	function hub.run(c)
		if hub.loaded[c] then return end
		hub.loaded[c] = true
		hub.setStatus("loading")
		c.refresh()
		task.spawn(function()
			hub.api:Section(c.name())
			local ok, err = pcall(function()
				if c.s.demo then
					demoScript(hub.api)
				else
					if not loadstring then error("loadstring not supported by this executor") end
					local src, e = fetch(c.s.url)
					if not src then error(e) end
					local fn, ce = loadstring(src)
					if not fn then error(ce) end
					fn()
				end
			end)
			if not hub.alive then return end
			if ok then
				hub.setStatus("loaded", c.name())
				notify(string.format(T("n_loaded"), c.name()), "good")
			else
				hub.loaded[c] = nil
				hub.setStatus("error")
				notify(string.format(T("n_error"), c.name()), "bad")
				warn("[NYXEL] " .. tostring(err))
			end
			c.refresh()
		end)
	end

	-- live data: resolve each game, switch to its real icon, then fetch names and player counts
	function hub.refreshLive()
		local ids, seen = {}, {}
		local function add(u)
			if u and u ~= 0 and not seen[u] then seen[u] = true; ids[#ids + 1] = num(u) end
		end
		add(game.GameId)
		for _, c in ipairs(hub.cards) do add(c.universe) end
		if Live.refresh(ids) then
			for i = 1, #hub.liveFns do pcall(hub.liveFns[i]) end
		end
	end
	task.spawn(function()
		for _, c in ipairs(hub.cards) do
			if not c.universe and c.place then
				c.universe = Live.universeOf(c.place)
				if c.universe and c.img.Parent then
					c.img.Image = "rbxthumb://type=GameIcon&id=" .. num(c.universe) .. "&w=150&h=150"
				end
			end
		end
		if hub.alive then hub.refreshLive() end
	end)
end

-- ================= Hub: account page =================
local function hubAccount(hub)
	local page = hub.addPage("account")
	local key = hub.key

	local prof = card({ Size = UDim2.new(1, -9, 0, 84), Parent = page })
	local av = new("ImageLabel", {
		Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(14, 14), BackgroundColor3 = C.BG0,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. num(LP.UserId) .. "&w=150&h=150", Parent = prof,
	}, { round() })
	glowStroke(av, 0.1)
	label({ Size = UDim2.new(1, -220, 0, 20), Position = UDim2.fromOffset(84, 22), Text = LP.DisplayName, Font = F_BOLD, TextSize = 16, Parent = prof })
	label({ Size = UDim2.new(1, -220, 0, 16), Position = UDim2.fromOffset(84, 44), Text = "@" .. LP.Name, TextSize = 12, TextColor3 = C.MUTED, Parent = prof })
	local plan = chip(prof)
	plan.frame.AnchorPoint = Vector2.new(1, 0)
	plan.frame.Position = UDim2.new(1, -14, 0, 14)
	local pfx0 = CFG.PREMIUM_PREFIX or ""
	local premKey = CFG.KEY_SYSTEM and pfx0 ~= "" and type(key) == "string" and key:sub(1, #pfx0) == pfx0
	i18n(function()
		if premKey then plan:Set(T("premium_key"), C.GOOD, true)
		else plan:Set(T(CFG.KEY_SYSTEM and "free_key" or "free_access"), C.CYAN, true) end
	end)

	local y = 94
	local buttons = {}
	if CFG.KEY_SYSTEM and key then
		local kc = card({ Size = UDim2.new(1, -9, 0, 136), Position = UDim2.fromOffset(0, y), Parent = page })
		local function line(ly, labelKey)
			local l = label({ Size = UDim2.new(0.5, -14, 0, 20), Position = UDim2.fromOffset(14, ly), TextColor3 = C.MUTED, Parent = kc })
			i18n(function() l.Text = T(labelKey) end)
			return label({ Size = UDim2.new(0.5, -14, 0, 20), Position = UDim2.new(0.5, 0, 0, ly), Font = F_MED, TextXAlignment = Enum.TextXAlignment.Right, Parent = kc })
		end
		local keyV = line(14, "acc_key")
		keyV.Size = UDim2.new(0.5, -90, 0, 20)
		keyV.Text = (#key > 12) and (key:sub(1, 6) .. "••••" .. key:sub(-4)) or key
		local copyB = Btn({ Name = "CopyKey", Size = UDim2.fromOffset(64, 24), Position = UDim2.new(1, -78, 0, 12), TextSize = 11, style = "ghost", radius = 6, Parent = kc })
		i18n(function() copyB:SetText(T("copy")) end)
		copyB:OnClick(function() if fClipboard then fClipboard(key); notify(T("key_copied"), "good") end end)

		local timeV = line(50, "acc_time")
		local bar = progress(kc, UDim2.fromOffset(14, 78), UDim2.new(1, -28, 0, 4))
		line(98, "acc_system").Text = "Platoboost"
		hub.tickFns[#hub.tickFns + 1] = function(left, frac)
			timeV.Text = fmtLeft(left)
			timeV.TextColor3 = left > 0 and C.TEXT or C.BAD
			bar:Set(frac)
		end
		y = y + 146
		buttons[#buttons + 1] = { name = "ChangeKey", style = "ghost", text = function() return T("change_key") end, click = function()
			clearSaved()
			hub.teardown()
			showKey()
		end }
	else
		local ac = card({ Size = UDim2.new(1, -9, 0, 50), Position = UDim2.fromOffset(0, y), Parent = page })
		local l = label({ Size = UDim2.new(0.5, -14, 1, 0), Position = UDim2.fromOffset(14, 0), TextColor3 = C.MUTED, Parent = ac })
		local v = label({ Size = UDim2.new(0.5, -14, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), Font = F_MED, TextColor3 = C.GOOD, TextXAlignment = Enum.TextXAlignment.Right, Parent = ac })
		i18n(function() l.Text = T("acc_access"); v.Text = T("free") end)
		y = y + 60
	end

	-- community links: the link is copied, the player opens it in a browser
	for _, lk in ipairs({ { "Discord", CFG.DISCORD }, { "YouTube", CFG.YOUTUBE } }) do
		if lk[2] ~= "" then
			buttons[#buttons + 1] = { name = lk[1], style = "outline", text = function() return lk[1] end, click = function()
				if fClipboard then fClipboard(lk[2]); notify(string.format(T("link_copied"), lk[1]), "good") end
			end }
		end
	end
	local n, gap = #buttons, 8
	for i, def in ipairs(buttons) do
		local wOff = -(9 + gap * (n - 1)) / n
		local b = Btn({
			Name = def.name, Size = UDim2.new(1 / n, wOff, 0, 38), Position = UDim2.new((i - 1) / n, (i - 1) * (wOff + gap), 0, y),
			style = def.style, Parent = page,
		})
		i18n(function() b:SetText(def.text()) end)
		b:OnClick(def.click)
	end
end

-- ================= Hub: settings page =================
local function hubSettings(hub)
	local page = hub.addPage("settings")
	local function setting(y, titleKey, subKey)
		local f = card({ Size = UDim2.new(1, -9, 0, 58), Position = UDim2.fromOffset(0, y), Parent = page })
		local t = label({ Size = UDim2.new(0.6, -14, 0, 18), Position = UDim2.fromOffset(14, 11), Font = F_MED, Parent = f })
		local s = label({ Size = UDim2.new(0.6, -14, 0, 14), Position = UDim2.fromOffset(14, 31), TextSize = 11, TextColor3 = C.MUTED, Parent = f })
		i18n(function() t.Text = T(titleKey); s.Text = T(subKey) end)
		return f
	end

	-- language: segmented control
	local langF = setting(0, "set_lang", "set_lang_sub")
	local seg = new("Frame", { Size = UDim2.fromOffset(112, 30), Position = UDim2.new(1, -126, 0.5, -15), BackgroundColor3 = C.BG0, Parent = langF }, { corner(8) })
	local pill = new("Frame", { Size = UDim2.fromOffset(52, 24), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.WHITE, Parent = seg }, { corner(6), gradient(15, ColorSequence.new(C.ACCENT, C.BLUE)) })
	local segBtns = {}
	for i, code in ipairs({ "en", "fr" }) do
		local b = new("TextButton", {
			Name = "lang_" .. code, Size = UDim2.fromOffset(52, 24), Position = UDim2.fromOffset(3 + (i - 1) * 54, 3),
			BackgroundTransparency = 1, AutoButtonColor = false, Text = string.upper(code), Font = F_BOLD, TextSize = 11,
			TextColor3 = C.MUTED, Parent = seg,
		})
		segBtns[code] = b
		b.MouseButton1Click:Connect(function() setLang(code) end)
	end
	i18n(function()
		local cur = (LANG == "fr") and "fr" or "en"
		tween(pill, 0.25, { Position = UDim2.fromOffset(cur == "fr" and 57 or 3, 3) })
		for code, b in pairs(segBtns) do b.TextColor3 = (code == cur) and C.WHITE or C.MUTED end
	end)

	-- toggle key
	local bindF = setting(68, "set_bind", "set_bind_sub")
	local bindB = Btn({ Name = "Bind", Size = UDim2.fromOffset(112, 30), Position = UDim2.new(1, -126, 0.5, -15), TextSize = 12, style = "ghost", Parent = bindF })
	i18n(function() bindB:SetText(hub.listening and T("press_key") or BIND.Name) end)
	bindB:OnClick(function()
		hub.listening = true
		bindB:SetText(T("press_key"))
	end)

	local unloadB = Btn({ Name = "Unload", Size = UDim2.new(1, -9, 0, 38), Position = UDim2.fromOffset(0, 138), style = "danger", Parent = page })
	i18n(function() unloadB:SetText(T("unload")) end)
	unloadB:OnClick(function() if genv.__NYXEL_UNLOAD then genv.__NYXEL_UNLOAD() end end)

	label({
		Size = UDim2.new(1, -9, 0, 14), Position = UDim2.fromOffset(0, 186), Text = CFG.NAME .. " " .. CFG.VERSION, TextSize = 10,
		TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = page,
	})
end

-- ================= Hub =================
local function openHub(key, keyAt)
	local m = mark()
	local W, HH, SB = 700, 440, 176
	local win = window(W, HH)
	local body = win.body
	local hub = {
		win = win, body = body, W = W, H = HH, SB = SB, key = key, keyAt = keyAt, alive = true, shown = true,
		pages = {}, nav = {}, cards = {}, loaded = {}, liveFns = {}, tickFns = {}, order = 100, listening = false,
	}
	function hub.getScale() return win.scale.Scale end

	-- content area
	local content = new("Frame", { Size = UDim2.new(1, -SB, 1, 0), Position = UDim2.fromOffset(SB, 0), BackgroundTransparency = 1, Parent = body })
	local title = label({ Size = UDim2.new(1, -220, 0, 22), Position = UDim2.fromOffset(22, 16), Font = F_BOLD, TextSize = 18, Parent = content })
	local subtitle = label({ Size = UDim2.new(1, -220, 0, 14), Position = UDim2.fromOffset(22, 40), TextSize = 11, TextColor3 = C.MUTED, Parent = content })
	draggable(dragHandle(content, UDim2.new(1, 0, 0, 62)), win.root) -- drag zone, under the buttons created after it

	local minB = Btn({ Name = "Minimize", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -50, 0, 18), Text = "–", TextSize = 16, style = "ghost", Parent = content })
	local badge = chip(content)
	badge.frame.AnchorPoint = Vector2.new(1, 0)
	badge.frame.Position = UDim2.new(1, -86, 0, 22)

	local holder = new("Frame", {
		Size = UDim2.new(1, -35, 1, -82), Position = UDim2.fromOffset(22, 68), BackgroundTransparency = 1, ClipsDescendants = true, Parent = content,
	})
	function hub.addPage(id)
		local p = new("Frame", { Name = "page_" .. id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = holder })
		hub.pages[id] = p
		return p
	end

	local function retitle()
		local id = hub.current
		if not id then return end
		title.Text = T(id)
		if id == "home" then
			subtitle.Text = string.format(T("sub_home"), LP.DisplayName)
		elseif id == "scripts" then
			subtitle.Text = string.format(T("sub_scripts"), #hub.cards)
		else
			subtitle.Text = T("sub_" .. id)
		end
	end
	i18n(retitle)

	function hub.show(id)
		if hub.current == id or not hub.pages[id] then return end
		hub.current = id
		for pid, p in pairs(hub.pages) do p.Visible = (pid == id) end
		local pg = hub.pages[id]
		pg.Position = UDim2.fromOffset(0, 14)
		tween(pg, 0.35, { Position = UDim2.new() })
		for nid, n in pairs(hub.nav) do
			local on = nid == id
			tween(n.item, 0.2, { BackgroundTransparency = on and 0.82 or 1 })
			tween(n.ic, 0.2, { TextColor3 = on and C.CYAN or C.MUTED })
			tween(n.tx, 0.2, { TextColor3 = on and C.TEXT or C.MUTED })
		end
		if hub.nav[id] then tween(hub.indicator, 0.35, { Position = UDim2.fromOffset(0, hub.nav[id].y + 9) }) end
		retitle()
	end

	-- floating bubble shown while the hub is minimised
	local bubble = new("Frame", {
		Size = UDim2.fromOffset(52, 52), Position = UDim2.new(0, 20, 0.5, -26), BackgroundColor3 = C.BG, Visible = false, Parent = gui,
	}, { corner(15) })
	glowStroke(bubble, 0.1)
	logo(bubble, 40, UDim2.fromOffset(6, 6))
	local bubbleHit = new("TextButton", { Name = "Bubble", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = bubble })
	local bubbleDrag = draggable(bubbleHit, bubble)

	local function setShown(v)
		hub.shown = v
		bubble.Visible = not v
		win.root.Visible = v
		if v then
			win.scale.Scale = fit(W, HH) * 0.92
			tween(win.scale, 0.35, { Scale = fit(W, HH) }, Enum.EasingStyle.Back)
		end
	end
	minB:OnClick(function() setShown(false) end)
	bubbleHit.MouseButton1Click:Connect(function() if not bubbleDrag.moved then setShown(true) end end)

	function hub.teardown()
		if not hub.alive then return end
		hub.alive = false
		if activeHub == hub then activeHub = nil end
		release(m)
		win.root:Destroy()
		bubble:Destroy()
		if genv.NYXEL == hub.api then genv.NYXEL = nil end
	end

	-- build every part; a failure in one page must not take the hub down
	hub.api = makeAPI(hub)
	for _, part in ipairs({ hubSidebar, hubHome, hubScripts, hubAccount, hubSettings }) do
		local ok, err = pcall(part, hub)
		if not ok then warn("[NYXEL] interface error: " .. tostring(err)) end
	end
	genv.NYXEL = hub.api

	-- keyboard: rebinding + show/hide
	bind(UIS.InputBegan, function(input, gp)
		if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
		if hub.listening then
			hub.listening = false
			BIND = input.KeyCode
			if writefile then pcall(writefile, CFG.BIND_SAVE, BIND.Name) end
			for i = 1, #i18nFns do pcall(i18nFns[i]) end
			return
		end
		if not gp and input.KeyCode == BIND then setShown(not hub.shown) end
	end)

	-- clock: key time, fps, ping, live player counts
	local frames, fps, ping = 0, 60, 0
	bind(RunService.RenderStepped, function() frames = frames + 1 end)
	local started = os.time()
	badge.frame.Visible = CFG.KEY_SYSTEM
	local pfx = CFG.PREMIUM_PREFIX or ""
	local isPremium = pfx ~= "" and type(key) == "string" and key:sub(1, #pfx) == pfx
	local function tick()
		local total = CFG.KEY_HOURS * 3600
		local left = isPremium and math.huge or ((keyAt or started) + total - os.time())
		if CFG.KEY_SYSTEM then badge:Set(fmtLeft(left), left > 0 and C.GOOD or C.BAD, true) end
		for i = 1, #hub.tickFns do pcall(hub.tickFns[i], left, math.clamp(left / total, 0, 1), fps, ping, os.time() - started) end
	end
	i18n(tick)
	task.spawn(function()
		local n = 0
		while hub.alive do
			task.wait(1)
			if not hub.alive then break end
			n = n + 1
			fps, frames = frames, 0
			local okP, p = pcall(function() return LP:GetNetworkPing() end)
			ping = (okP and type(p) == "number") and math.floor(p * 1000 + 0.5) or 0
			tick()
			if n % 60 == 0 and hub.refreshLive then task.spawn(hub.refreshLive) end
		end
	end)

	activeHub = hub
	hub.show("home")
	notify(string.format(T("welcome"), BIND.Name))

	-- auto-load the script made for this game
	for _, c in ipairs(hub.cards) do
		if c.state == "this" and hub.run then hub.run(c); break end
	end
	return hub
end

-- ================= Key screen =================
showKey = function(prefill, startKey)
	local m = mark()
	local W, HH = 420, 360
	local win = window(W, HH)
	local body = win.body
	logo(body, 40, UDim2.fromOffset(22, 22))
	brand(body, UDim2.fromOffset(74, 23), UDim2.fromOffset(180, 20), 17)
	local sub = label({ Size = UDim2.fromOffset(200, 14), Position = UDim2.fromOffset(74, 45), TextSize = 11, TextColor3 = C.MUTED, Parent = body })
	draggable(dragHandle(body, UDim2.new(1, 0, 0, 76)), win.root)

	local closeB = Btn({ Name = "Close", Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(W - 50, 26), Text = "×", TextSize = 16, style = "ghost", Parent = body })
	local langB = Btn({ Name = "Lang", Size = UDim2.fromOffset(36, 28), Position = UDim2.fromOffset(W - 92, 26), TextSize = 11, Font = F_BOLD, style = "ghost", Parent = body })

	-- steps
	local steps = {}
	local stepW = (W - 44) / 3
	for i = 1, 3 do
		local x = 22 + (i - 1) * stepW
		local dotF = new("Frame", { Size = UDim2.fromOffset(20, 20), Position = UDim2.fromOffset(x, 86), BackgroundColor3 = C.PANEL, Parent = body }, { round() })
		local st = stroke(C.LINE)
		st.Parent = dotF
		local numL = label({ Size = UDim2.fromScale(1, 1), Text = tostring(i), TextSize = 11, Font = F_BOLD, TextXAlignment = CENTER, TextColor3 = C.MUTED, Parent = dotF })
		local txt = label({ Size = UDim2.fromOffset(stepW - 30, 20), Position = UDim2.fromOffset(x + 26, 86), TextSize = 11, TextColor3 = C.MUTED, Parent = body })
		i18n(function() txt.Text = T("step" .. i) end)
		steps[i] = { dot = dotF, st = st, num = numL, txt = txt }
	end
	local stepNow = 0
	local function setStep(n)
		if n == stepNow then return end
		stepNow = n
		for i, s in ipairs(steps) do
			local done, active = i < n, i == n
			tween(s.dot, 0.25, { BackgroundColor3 = active and C.ACCENT or (done and C.CYAN or C.PANEL) })
			s.st.Transparency = (active or done) and 1 or 0
			s.num.TextColor3 = active and C.WHITE or (done and C.BG0 or C.MUTED)
			s.txt.TextColor3 = (active or done) and C.TEXT or C.MUTED
		end
	end

	local kl = label({ Size = UDim2.fromOffset(W - 44, 14), Position = UDim2.fromOffset(22, 122), TextSize = 11, Font = F_MED, TextColor3 = C.MUTED, Parent = body })
	local box = new("TextBox", {
		Name = "KeyBox", Size = UDim2.fromOffset(W - 44, 40), Position = UDim2.fromOffset(22, 142), BackgroundColor3 = C.BG0,
		BackgroundTransparency = 0.25, Text = prefill or "", TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED,
		ClearTextOnFocus = false, Font = F_REG, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
		ClipsDescendants = true, Parent = body,
	}, { corner(10), pad(14, 0, 14, 0) })
	local boxStroke = stroke(C.LINE)
	boxStroke.Parent = box
	box.Focused:Connect(function() tween(boxStroke, 0.2, { Color = C.ACCENT }) end)

	-- loading line under the field
	local loadTrack = new("Frame", { Size = UDim2.fromOffset(W - 64, 2), Position = UDim2.fromOffset(32, 185), BackgroundTransparency = 1, ClipsDescendants = true, Parent = body })
	local loadSeg = new("Frame", { Size = UDim2.new(0.35, 0, 1, 0), Position = UDim2.fromScale(-0.4, 0), BackgroundColor3 = C.WHITE, Visible = false, Parent = loadTrack }, { round(), gradient(0) })

	local bw = (W - 44 - 10) / 2
	local getB = Btn({ Name = "GetKey", Size = UDim2.fromOffset(bw, 40), Position = UDim2.fromOffset(22, 194), radius = 10, Parent = body })
	local goB = Btn({ Name = "Validate", Size = UDim2.fromOffset(bw, 40), Position = UDim2.fromOffset(22 + bw + 10, 194), radius = 10, style = "outline", Parent = body })

	local info = card({ Size = UDim2.fromOffset(W - 44, 38), Position = UDim2.fromOffset(22, 244), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.35 })
	info.Parent = body
	local infoIcon = label({ Size = UDim2.fromOffset(20, 38), Position = UDim2.fromOffset(12, 0), Text = "ⓘ", TextSize = 14, Font = F_BOLD, TextColor3 = C.CYAN, Parent = info })
	local infoText = label({
		Size = UDim2.new(1, -48, 1, 0), Position = UDim2.fromOffset(36, 0), TextSize = 11, TextColor3 = C.MUTED,
		TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = info,
	})

	local hasDiscord = CFG.DISCORD ~= ""
	-- premium teaser: copies the Discord invite (premium keys get announced there)
	local premB = new("TextButton", {
		Name = "PremiumLink", Size = UDim2.fromOffset(W - 44, 32), Position = UDim2.fromOffset(22, 290), BackgroundColor3 = C.ACCENT,
		BackgroundTransparency = 0.82, AutoButtonColor = false, Font = F_BOLD, TextSize = 12, TextColor3 = C.TEXT,
		Visible = hasDiscord, Parent = body,
	}, { corner(10) })
	local premStroke = stroke(C.ACCENT)
	premStroke.Transparency = 0.45
	premStroke.Parent = premB
	premB.MouseEnter:Connect(function() tween(premB, 0.15, { BackgroundTransparency = 0.65 }) end)
	premB.MouseLeave:Connect(function() tween(premB, 0.15, { BackgroundTransparency = 0.82 }) end)
	local dcB = new("TextButton", {
		Name = "DiscordLink", Size = UDim2.fromOffset(120, 16), Position = UDim2.fromOffset(22, 333), BackgroundTransparency = 1,
		AutoButtonColor = false, Font = F_MED, TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "Discord", Visible = hasDiscord, Parent = body,
	})
	local dur = label({ Size = UDim2.fromOffset(200, 16), Position = UDim2.fromOffset(W - 222, 333), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Parent = body })

	local infoKey, infoRaw, infoKind = "hint_start", nil, "info"
	local function say(key, raw, kind)
		infoKey, infoRaw, infoKind = key, raw, kind or "info"
		local col = (infoKind == "bad" and C.BAD) or (infoKind == "good" and C.GOOD) or C.CYAN
		infoIcon.TextColor3 = col
		infoText.TextColor3 = (infoKind == "info") and C.MUTED or col
		infoText.Text = (infoKey and T(infoKey) or "") .. (infoRaw or "")
		if infoKind == "bad" then tween(boxStroke, 0.2, { Color = C.BAD }) end
	end

	i18n(function()
		sub.Text = T("key_sub")
		kl.Text = T("key_label")
		box.PlaceholderText = T("key_hint")
		getB:SetText(T("get_key"))
		goB:SetText(T("validate"))
		dur.Text = string.format(T("key_valid"), CFG.KEY_HOURS)
		premB.Text = T("premium")
		langB:SetText((LANG == "fr") and "FR" or "EN")
		say(infoKey, infoRaw, infoKind)
	end)
	setStep((prefill and prefill ~= "") and 3 or 1)

	onMessage = function(msg) say(nil, tostring(msg), "bad") end
	if not fRequest then say("no_request", nil, "bad") end

	local closed = false
	local function close()
		if closed then return end
		closed = true
		onMessage = function(_) end
		release(m)
		win:Close()
	end

	langB:OnClick(function() setLang((LANG == "fr") and "en" or "fr") end)
	closeB:OnClick(close)
	dcB.MouseButton1Click:Connect(function() if fClipboard then fClipboard(CFG.DISCORD); say("discord_copy") end end)
	premB.MouseButton1Click:Connect(function()
		if fClipboard then fClipboard(CFG.DISCORD); say("premium_copy", nil, "good")
		else say(nil, CFG.DISCORD) end
	end)

	getB:OnClick(function()
		if not fRequest then say("no_request", nil, "bad"); return end
		task.spawn(function()
			local ok, link = cacheLink()
			if closed or not ok or not link then return end
			if fClipboard then
				fClipboard(link)
				say("copied")
			else
				box.Text = link
				say("link_is", link)
			end
			setStep(2)
		end)
	end)

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if box.Text ~= "" and stepNow < 3 and not box.Text:find("^https?://") then setStep(3) end
	end)

	local busy = false
	local function setBusy(v)
		busy = v
		getB:SetEnabled(not v)
		goB:SetEnabled(not v)
		loadSeg.Visible = v
		if v then
			task.spawn(function()
				while busy and not closed do
					loadSeg.Position = UDim2.fromScale(-0.4, 0)
					tween(loadSeg, 0.9, { Position = UDim2.fromScale(1.05, 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
					task.wait(0.95)
				end
			end)
		end
	end

	local function submit(key, keyAt)
		if busy or closed then return end
		key = (key or ""):gsub("%s", "")
		if key == "" then say("invalid", nil, "bad"); return end
		setBusy(true)
		say("checking")
		task.spawn(function()
			local ok, kind = verifyKey(key)
			if closed then return end
			setBusy(false)
			if ok then
				local at = keyAt or os.time()
				writeSaved(key, at)
				say("valid", nil, "good")
				setStep(4)
				task.wait(0.45)
				close()
				openHub(key, at)
			else
				if kind == "invalid" and keyAt then clearSaved() end
				if infoKey == "checking" then say(kind == "invalid" and "invalid" or "net_error", nil, "bad") end
			end
		end)
	end
	goB:OnClick(function() submit(box.Text) end)
	box.FocusLost:Connect(function(enter)
		tween(boxStroke, 0.2, { Color = (infoKind == "bad") and C.BAD or C.LINE })
		if enter then submit(box.Text) end
	end)

	task.spawn(cacheLink, true) -- warm the link so "Get key" answers instantly
	if startKey then say(startKey, nil, "bad") end
end

-- ================= Splash =================
local function splash()
	local win = window(280, 190)
	local body = win.body
	logo(body, 60, UDim2.new(0.5, 0, 0, 30), Vector2.new(0.5, 0))
	local b = brand(body, UDim2.fromOffset(0, 100), UDim2.new(1, 0, 0, 24), 20)
	b.TextXAlignment = CENTER
	local status = label({ Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 128), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = body })
	local bar = progress(body, UDim2.new(0.5, -80, 0, 156), UDim2.fromOffset(160, 4))
	local o = {}
	function o:Set(frac, key)
		status.Text = T(key)
		bar:Set(frac, true)
	end
	function o:Close() win:Close() end
	return o
end

-- ================= Language picker (first launch only) =================
local function pickLanguage(done)
	local W, HH = 360, 236
	local win = window(W, HH)
	local body = win.body
	logo(body, 44, UDim2.new(0.5, 0, 0, 24), Vector2.new(0.5, 0))
	local b = brand(body, UDim2.fromOffset(0, 76), UDim2.new(1, 0, 0, 22), 18)
	b.TextXAlignment = CENTER
	label({
		Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 102), Text = "Choose your language  ·  Choisis ta langue",
		TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = body,
	})
	draggable(dragHandle(body, UDim2.new(1, 0, 0, 126)), win.root)
	local bw = (W - 44 - 10) / 2
	local picked = false
	for i, opt in ipairs({ { "en", "EN", "English" }, { "fr", "FR", "Français" } }) do
		local f, st = card({ Size = UDim2.fromOffset(bw, 72), Position = UDim2.fromOffset(22 + (i - 1) * (bw + 10), 136), Parent = body })
		local code = label({ Size = UDim2.new(1, 0, 0, 26), Position = UDim2.fromOffset(0, 12), Text = opt[2], TextSize = 20, Font = F_BOLD, TextColor3 = C.WHITE, TextXAlignment = CENTER, Parent = f })
		gradient(0, ColorSequence.new(Color3.fromRGB(196, 181, 253), C.CYAN)).Parent = code
		label({ Size = UDim2.new(1, 0, 0, 16), Position = UDim2.fromOffset(0, 42), Text = opt[3], TextSize = 12, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = f })
		local hit = new("TextButton", { Name = "pick_" .. opt[1], Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = f })
		hit.MouseEnter:Connect(function() tween(st, 0.2, { Color = C.CYAN, Transparency = 0 }); tween(f, 0.2, { BackgroundTransparency = 0 }) end)
		hit.MouseLeave:Connect(function() tween(st, 0.3, { Color = C.LINE, Transparency = 0.35 }); tween(f, 0.3, { BackgroundTransparency = 0.2 }) end)
		hit.MouseButton1Click:Connect(function()
			if picked then return end
			picked = true
			LANG = opt[1]
			if writefile then pcall(writefile, CFG.LANG_SAVE, LANG) end
			win:Close()
			task.delay(0.18, done)
		end)
	end
end

-- ================= Start =================
genv.__NYXEL_UNLOAD = function()
	genv.__NYXEL_UNLOAD = nil
	if activeHub then pcall(activeHub.teardown) end
	release({ 0, 0 })
	if genv.NYXEL then genv.NYXEL = nil end
	pcall(function() gui:Destroy() end)
end

if CFG.LOGO ~= "" then
	LOGO_ASSET = CFG.LOGO
elseif CFG.LOGO_URL ~= "" then
	LOGO_ASSET = cacheImage(CFG.LOGO_URL, "nyxel_logo_v2.png", false)
end

local function boot()
	local sp = splash()
	sp:Set(0.25, "sp_connect")
	if not CFG.KEY_SYSTEM then
		task.wait(0.5)
		sp:Set(1, "sp_ready")
		task.wait(0.5)
		sp:Close()
		task.wait(0.18)
		openHub(nil, nil)
		return
	end
	print("[NYXEL] Discord (updates, keys, support): " .. CFG.DISCORD)
	pickHost()
	local key, at = readSaved()
	local ok, kind = false, nil
	if key then
		sp:Set(0.65, "sp_key")
		ok, kind = verifyKey(key)
	end
	sp:Set(1, "sp_ready")
	task.wait(0.4)
	sp:Close()
	task.wait(0.18)
	if ok then
		openHub(key, at)
	elseif key and kind == "invalid" then
		clearSaved()
		showKey()
	elseif key then
		showKey(key, "net_error")
	else
		showKey()
	end
end

if LANG then boot() else pickLanguage(boot) end
