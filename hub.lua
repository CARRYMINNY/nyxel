--[[
	NYXEL hub v3.0.1  |  Discord: https://discord.gg/qjVAc8Ms6n
	Join the Discord for updates, new scripts, keys & support: https://discord.gg/qjVAc8Ms6n
	Splash -> Platoboost key screen -> hub (CFG.KEY_SYSTEM). Starts in English; EN/FR switch on the key screen and in Settings.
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
	VERSION    = "v3.0.2",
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

	DEMO       = false,       -- true shows a "UI preview" entry in Scripts (to judge the interface without a real script).

	-- places = {} -> universal. universe (optional) = the game's universe id: the script then matches every
	-- place of that game (lobby, matches...). Pictures, names and player counts come live from Roblox.
	-- builtin = "universal" -> the script shipped inside this file. A url that still contains FILL shows "Soon".
	-- ownWindow = true -> the script opens its own window: the hub folds into its bubble once the script is running.
	SCRIPTS = {
		{ name = "Throw Food For Animals", places = { 120219252362013 }, universe = 10766972131,
			url = "https://raw.githubusercontent.com/CARRYMINNY/nyxel/main/tffa_v3.lua", ownWindow = true },
		{ name = "Universal", places = {}, builtin = "universal" },
		-- game script example: { name = "My game", places = { 123456 }, universe = 654321, url = "https://.../script.lua" },
	},

	ICONS = { home = "⌂", scripts = "▦", account = "◉", settings = "⚙" },

	SAVE       = "nyxel_key.txt",
	PICK_SAVE  = "nyxel_pick.txt",  -- game picked with Join: started by itself once the teleport is done
	SELF_URL   = "https://raw.githubusercontent.com/CARRYMINNY/nyxel/main/hub.lua", -- reopened after a Join teleport
	LANG_SAVE  = "nyxel_lang.txt",
	BIND_SAVE  = "nyxel_bind.txt",
	SFX_SAVE   = "nyxel_sfx.txt",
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
		tagline      = "Moonlit script hub",
		sp_connect   = "Connecting...",
		sp_key       = "Checking your key...",
		sp_ready     = "Ready",
		key_title    = "Unlock Nyxel",
		key_sub      = "Grab a free key in under a minute.",
		key_label    = "ACCESS KEY",
		key_hint     = "Paste your key here",
		get_key      = "Get key",
		validate     = "Validate",
		step1        = "Copy the link",
		step2        = "Do the steps",
		step3        = "Paste the key",
		step1_d      = "Get key puts the link in your clipboard",
		step2_d      = "Open it and pass the 2 checkpoints",
		step3_d      = "Come back, paste and validate",
		hint_start   = "Click Get key to start.",
		copied       = "Link copied. Open it in your browser, then paste the key.",
		link_is      = "Link: ",
		checking     = "Checking...",
		valid        = "Key valid! Opening the hub...",
		invalid      = "Invalid key.",
		net_error    = "Could not check the key. Try again.",
		no_request   = "Your executor does not support HTTP requests.",
		key_valid    = "Free key · %d h",
		discord      = "Discord",
		discord_copy = "Discord link copied.",
		premium      = "Want a Premium key?",
		premium_sub  = "No ads, no countdown. Ask on our Discord.",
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
		offer_title  = "No script for this game yet",
		offer_sub    = "Universal works everywhere: speed, fly, ESP and more.",
		offer_btn    = "Launch Universal",
		search       = "Search a script...",
		f_all        = "All",
		tag_this     = "This game",
		tag_uni      = "Universal",
		tag_other    = "Other game",
		no_match     = "No script matches your search.",
		launch       = "Launch",
		launched     = "Launched",
		join         = "Join",
		soon         = "Soon",
		joining      = "Joining %s...",
		demo_name    = "UI preview",
		acc_key      = "KEY",
		acc_time     = "TIME LEFT",
		acc_system   = "KEY SYSTEM",
		free_key     = "Free key",
		premium_key  = "Premium key",
		copy         = "Copy",
		key_copied   = "Key copied.",
		change_key   = "Change key",
		set_lang     = "Language",
		set_lang_sub = "Language of the interface",
		set_sfx      = "Interface sounds",
		set_sfx_sub  = "Clicks, chimes and transitions",
		set_bind     = "Toggle key",
		set_bind_sub = "Shows or hides the hub",
		press_key    = "Press a key...",
		unload       = "Close the hub",
		n_loaded     = "%s loaded",
		n_error      = "%s: loading error",
		welcome      = "Hub ready. Press %s to hide it.",
	},
	fr = {
		tagline      = "Le hub de scripts sous la lune",
		sp_connect   = "Connexion...",
		sp_key       = "Vérification de ta clé...",
		sp_ready     = "Prêt",
		key_title    = "Déverrouille Nyxel",
		key_sub      = "Récupère une clé gratuite en moins d'une minute.",
		key_label    = "CLÉ D'ACCÈS",
		key_hint     = "Colle ta clé ici",
		get_key      = "Obtenir la clé",
		validate     = "Valider",
		step1        = "Copier le lien",
		step2        = "Faire les étapes",
		step3        = "Coller la clé",
		step1_d      = "« Obtenir la clé » copie le lien",
		step2_d      = "Ouvre-le et passe les 2 checkpoints",
		step3_d      = "Reviens, colle la clé et valide",
		hint_start   = "Clique sur « Obtenir la clé » pour commencer.",
		copied       = "Lien copié. Ouvre-le dans ton navigateur, puis colle la clé.",
		link_is      = "Lien : ",
		checking     = "Vérification...",
		valid        = "Clé valide ! Ouverture du hub...",
		invalid      = "Clé invalide.",
		net_error    = "Impossible de vérifier la clé. Réessaie.",
		no_request   = "Ton executor ne supporte pas les requêtes HTTP.",
		key_valid    = "Clé gratuite · %d h",
		discord      = "Discord",
		discord_copy = "Lien Discord copié.",
		premium      = "Envie d'une clé Premium ?",
		premium_sub  = "Sans pub, sans compte à rebours. Demande sur notre Discord.",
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
		offer_title  = "Pas encore de script pour ce jeu",
		offer_sub    = "Universal marche partout : vitesse, vol, ESP et plus.",
		offer_btn    = "Lancer Universal",
		search       = "Rechercher un script...",
		f_all        = "Tous",
		tag_this     = "Ce jeu",
		tag_uni      = "Universel",
		tag_other    = "Autre jeu",
		no_match     = "Aucun script ne correspond à ta recherche.",
		launch       = "Lancer",
		launched     = "Lancé",
		join         = "Rejoindre",
		soon         = "Bientôt",
		joining      = "Connexion à %s...",
		demo_name    = "Aperçu de l'interface",
		acc_key      = "CLÉ",
		acc_time     = "TEMPS RESTANT",
		acc_system   = "SYSTÈME DE CLÉ",
		free_key     = "Clé gratuite",
		premium_key  = "Clé Premium",
		copy         = "Copier",
		key_copied   = "Clé copiée.",
		change_key   = "Changer de clé",
		set_lang     = "Langue",
		set_lang_sub = "Langue de l'interface",
		set_sfx      = "Sons de l'interface",
		set_sfx_sub  = "Clics, carillons et transitions",
		set_bind     = "Touche du hub",
		set_bind_sub = "Affiche ou masque le hub",
		press_key    = "Appuie sur une touche...",
		unload       = "Fermer le hub",
		n_loaded     = "%s chargé",
		n_error      = "%s : erreur de chargement",
		welcome      = "Hub prêt. Appuie sur %s pour le masquer.",
	},
}

-- English by default: no language screen. The player switches on the key screen or in Settings.
local LANG = "en"
local function T(k) return STR[LANG][k] or STR.en[k] or k end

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
	if not STR[code] then return end
	LANG = code
	if writefile then pcall(writefile, CFG.LANG_SAVE, code) end
	for i = 1, #i18nFns do pcall(i18nFns[i]) end
end

-- reads a small settings file; nil when it does not exist
local function readSetting(file)
	if not (isfile and readfile) then return nil end
	local ok, txt = pcall(function() return isfile(file) and readfile(file) or nil end)
	if ok and type(txt) == "string" then return (txt:gsub("%s", "")) end
	return nil
end

do
	local saved = readSetting(CFG.LANG_SAVE)
	if saved and STR[saved] then LANG = saved end
end

local BIND = CFG.TOGGLE_KEY
do
	local saved = readSetting(CFG.BIND_SAVE)
	if saved and saved ~= "" then
		local ok, kc = pcall(function() return Enum.KeyCode[saved] end)
		if ok and kc then BIND = kc end
	end
end

local SFX_ON = readSetting(CFG.SFX_SAVE) ~= "0"

-- ================= Theme =================
local C = {
	BG0    = Color3.fromRGB(10, 9, 24),
	BG     = Color3.fromRGB(15, 13, 36),
	BG2    = Color3.fromRGB(23, 19, 56),
	PANEL  = Color3.fromRGB(25, 22, 58),
	LINE   = Color3.fromRGB(46, 42, 90),
	TEXT   = Color3.fromRGB(236, 234, 255),
	MUTED  = Color3.fromRGB(142, 137, 190),
	LILAC  = Color3.fromRGB(196, 181, 253),
	ACCENT = Color3.fromRGB(108, 76, 247),
	BLUE   = Color3.fromRGB(88, 116, 250),
	CYAN   = Color3.fromRGB(34, 211, 238),
	GOOD   = Color3.fromRGB(74, 222, 128),
	WARN   = Color3.fromRGB(251, 191, 36),
	BAD    = Color3.fromRGB(248, 113, 113),
	WHITE  = Color3.new(1, 1, 1),
	BLACK  = Color3.new(0, 0, 0),
}
local GRAD     = ColorSequence.new(C.ACCENT, C.CYAN)
local GRAD_BTN = ColorSequence.new(C.ACCENT, C.BLUE)
local GRAD_TXT = ColorSequence.new(C.LILAC, C.CYAN)
local F_REG, F_MED, F_BOLD, F_BLACK = Enum.Font.Gotham, Enum.Font.GothamMedium, Enum.Font.GothamBold, Enum.Font.GothamBlack
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local ES, ED = Enum.EasingStyle, Enum.EasingDirection
local MID = Vector2.new(0.5, 0.5)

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
local function tween(o, t, props, style, dir, delay)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or ES.Quint, dir or ED.Out, 0, false, delay or 0), props)
	tw:Play()
	return tw
end
-- endless back-and-forth tween (breathing glows, drifting halos)
local function loopTween(o, t, props, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or ES.Sine, ED.InOut, -1, true, 0), props)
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

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
local function isMove(input)
	return input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch
end

-- ================= Sounds =================
-- Sounds shipped with Roblox. Both file extensions are tried: the one that loads is the one that plays.
local SFX = {
	hover   = { "clickfast", 2.0, 0.10 },
	click   = { "clickfast", 1.0, 0.45 },
	on      = { "switch", 1.25, 0.40 },
	off     = { "switch", 0.90, 0.35 },
	tick    = { "clickfast", 2.6, 0.06 },
	nav     = { "swoosh", 1.7, 0.16 },
	open    = { "swoosh", 1.0, 0.28 },
	notify  = { "electronicpingshort", 1.5, 0.22 },
	error   = { "electronicpingshort", 0.55, 0.30 },
	note    = { "electronicpingshort", 1.0, 0.30 },
}
local sndCache = {}
local function soundFor(base)
	local set = sndCache[base]
	if not set then
		set = {}
		for i, ext in ipairs({ ".wav", ".mp3" }) do
			set[i] = new("Sound", { Name = base .. ext, SoundId = "rbxasset://sounds/" .. base .. ext, Volume = 0.3, Parent = gui })
		end
		sndCache[base] = set
	end
	for i = 1, #set do
		if set[i].TimeLength > 0 then return set[i] end
	end
	return set[1]
end
local function sfx(name, speed)
	if not SFX_ON then return end
	local d = SFX[name]
	if not d then return end
	pcall(function()
		local s = soundFor(d[1])
		s.PlaybackSpeed = speed or d[2]
		s.Volume = d[3]
		s.TimePosition = 0
		s:Play()
	end)
end
-- small melodies built from one sample at several pitches
local CHIMES = {
	success = { 1.0, 1.26, 1.5, 2.0 },
	welcome = { 1.5, 2.0 },
	fail    = { 0.7, 0.55 },
}
local function chime(name)
	if not SFX_ON then return end
	local notes = CHIMES[name]
	if not notes then return end
	task.spawn(function()
		for i = 1, #notes do
			sfx("note", notes[i])
			task.wait(0.09)
		end
	end)
end
for _, d in pairs(SFX) do pcall(soundFor, d[1]) end -- preload

-- ================= Effects =================
-- one Heartbeat loop for every animated decoration; a function that returns false is removed
local fxList = {}
local function addFx(fn) fxList[#fxList + 1] = fn end
bind(RunService.Heartbeat, function(dt)
	local now = os.clock()
	local i = 1
	while i <= #fxList do
		local ok, keep = pcall(fxList[i], dt, now)
		if ok and keep ~= false then i = i + 1 else table.remove(fxList, i) end
	end
end)

local function glowStroke(parent, transp, thick)
	local s = stroke(C.WHITE, transp or 0.3, thick or 1.2)
	local g = gradient(45, ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.ACCENT), ColorSequenceKeypoint.new(0.5, C.CYAN), ColorSequenceKeypoint.new(1, C.ACCENT),
	}))
	g.Parent = s
	s.Parent = parent
	addFx(function(dt)
		if not s.Parent then return false end
		g.Rotation = (g.Rotation + dt * 40) % 360
	end)
	return s
end

local function shadow(parent, transp)
	return new("ImageLabel", {
		Name = "Shadow", AnchorPoint = MID, Position = UDim2.new(0.5, 0, 0.5, 6),
		Size = UDim2.new(1, 60, 1, 60), BackgroundTransparency = 1, Image = "rbxassetid://6014261993",
		ImageColor3 = C.BLACK, ImageTransparency = transp or 0.35, ScaleType = Enum.ScaleType.Slice,
		SliceCenter = Rect.new(49, 49, 450, 450), ZIndex = 0, Parent = parent,
	})
end

-- soft round glow made of stacked translucent discs (no image needed)
local function halo(parent, pos, size, col, strength, z)
	local h = new("Frame", {
		Name = "Halo", AnchorPoint = MID, Position = pos, Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1, ZIndex = z or 0, Parent = parent,
	})
	local n = 8
	for i = 1, n do
		new("Frame", {
			AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(i / n, i / n),
			BackgroundColor3 = col, BackgroundTransparency = 1 - (strength or 0.035), Parent = h,
		}, { round() })
	end
	return h
end

local function shootingStar(layer)
	local x, y = 0.4 + math.random() * 0.5, 0.04 + math.random() * 0.3
	local s = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(x, y), Size = UDim2.fromOffset(0, 2), Rotation = -27,
		BackgroundColor3 = C.WHITE, BackgroundTransparency = 0.1, Parent = layer,
	}, { round(), new("UIGradient", { Transparency = NumberSequence.new(0, 1) }) })
	tween(s, 0.25, { Size = UDim2.fromOffset(110, 2) })
	tween(s, 0.9, { Position = UDim2.new(x, -260, y, 132) }, ES.Quad)
	tween(s, 0.5, { BackgroundTransparency = 1 }, ES.Quad, ED.In, 0.4)
	task.delay(1, function() s:Destroy() end)
end

-- Night sky: drifting glows, twinkling stars that follow the mouse a little, shooting stars.
local function sky(parent, count, aurora)
	local layer = new("Frame", {
		Name = "Sky", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.new(1, 48, 1, 48),
		BackgroundTransparency = 1, ZIndex = 0, Parent = parent,
	})
	if aurora ~= false then
		local a = halo(layer, UDim2.fromScale(0.1, 0.08), 520, C.ACCENT, 0.04)
		local b = halo(layer, UDim2.fromScale(0.92, 0.96), 460, C.CYAN, 0.022)
		loopTween(a, 9, { Position = UDim2.fromScale(0.2, 0.18) })
		loopTween(b, 11, { Position = UDim2.fromScale(0.82, 0.84) })
	end
	local stars = {}
	for i = 1, count or 44 do
		local s = (math.random() < 0.2) and 3 or 2
		local base = 0.3 + math.random() * 0.45
		local dot = new("Frame", {
			Position = UDim2.fromScale(math.random(), math.random()), Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = (math.random() < 0.25) and C.CYAN or C.WHITE, BackgroundTransparency = base, Parent = layer,
		}, { round() })
		stars[i] = { dot, base, math.random() * 6.28, 0.6 + math.random() * 1.8 }
	end
	local nextShoot = os.clock() + 2 + math.random() * 4
	addFx(function(_, now)
		if not layer.Parent then return false end
		for i = 1, #stars do
			local st = stars[i]
			st[1].BackgroundTransparency = math.clamp(st[2] + 0.3 * math.sin(now * st[4] + st[3]), 0, 1)
		end
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize
		if vp and vp.X > 0 and vp.Y > 0 then
			local m = UIS:GetMouseLocation()
			local tx, ty = (m.X / vp.X - 0.5) * -18, (m.Y / vp.Y - 0.5) * -18
			local p = layer.Position
			layer.Position = UDim2.new(0.5, p.X.Offset + (tx - p.X.Offset) * 0.06, 0.5, p.Y.Offset + (ty - p.Y.Offset) * 0.06)
		end
		if now >= nextShoot then
			nextShoot = now + 5 + math.random() * 7
			shootingStar(layer)
		end
	end)
	return layer
end

-- rings that grow and fade around a point, for as long as the parent exists
local function pulseRings(parent, pos, size, col, z)
	task.spawn(function()
		while parent.Parent do
			local r = new("Frame", {
				AnchorPoint = MID, Position = pos, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1,
				ZIndex = z or 0, Parent = parent,
			}, { round() })
			local st = stroke(col or C.CYAN, 0.45, 1.5)
			st.Parent = r
			tween(r, 2.4, { Size = UDim2.fromOffset(size * 2.1, size * 2.1) }, ES.Quad)
			tween(st, 2.4, { Transparency = 1 }, ES.Quad)
			task.delay(2.5, function() r:Destroy() end)
			task.wait(0.9)
		end
	end)
end

-- particles thrown from a point
local BURST_COLS = { C.CYAN, C.ACCENT, C.LILAC, C.WHITE }
local function burst(parent, pos, n, z)
	for _ = 1, n or 18 do
		local ang = math.random() * math.pi * 2
		local dist = 60 + math.random() * 150
		local s = math.random(3, 6)
		local p = new("Frame", {
			AnchorPoint = MID, Position = pos, Size = UDim2.fromOffset(s, s),
			BackgroundColor3 = BURST_COLS[math.random(1, #BURST_COLS)], ZIndex = z or 40, Parent = parent,
		}, { round() })
		local t = 0.7 + math.random() * 0.6
		tween(p, t, {
			Position = UDim2.new(pos.X.Scale, pos.X.Offset + math.cos(ang) * dist, pos.Y.Scale, pos.Y.Offset + math.sin(ang) * dist + 30),
			Size = UDim2.fromOffset(0, 0), BackgroundTransparency = 1,
		}, ES.Quad)
		task.delay(t + 0.05, function() p:Destroy() end)
	end
end

-- circle that spreads from the click point inside a button
local function ripple(holder, at, col)
	local abs, size = holder.AbsolutePosition, holder.AbsoluteSize
	if size.X <= 0 or size.Y <= 0 then return end
	local c = new("Frame", {
		AnchorPoint = MID, Position = UDim2.fromScale((at.X - abs.X) / size.X, (at.Y - abs.Y) / size.Y),
		Size = UDim2.fromScale(0, 0), SizeConstraint = Enum.SizeConstraint.RelativeXX,
		BackgroundColor3 = col or C.WHITE, BackgroundTransparency = 0.72, ZIndex = 2, Parent = holder,
	}, { round() })
	tween(c, 0.55, { Size = UDim2.fromScale(2.4, 2.4), BackgroundTransparency = 1 }, ES.Quad)
	task.delay(0.6, function() c:Destroy() end)
end

-- Dark veil + stars over the whole screen, behind the splash and the key window.
local Backdrop = {}
function Backdrop.show()
	if Backdrop.f and Backdrop.f.Parent then return end
	local f = new("Frame", {
		Name = "Backdrop", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BG0, BackgroundTransparency = 1,
		ZIndex = 0, Parent = gui,
	})
	Backdrop.f = f
	Backdrop.sky = sky(f, 70, false)
	tween(f, 0.6, { BackgroundTransparency = 0.35 }, ES.Quad)
end
function Backdrop.hide()
	local f = Backdrop.f
	if not f then return end
	Backdrop.f = nil
	if Backdrop.sky then Backdrop.sky.Visible = false end
	tween(f, 0.45, { BackgroundTransparency = 1 }, ES.Quad)
	task.delay(0.5, function() f:Destroy() end)
end

local function fit(w, h)
	local cam = workspace.CurrentCamera
	local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return math.max(0.45, math.min(1, (vp.X - 20) / w, (vp.Y - 20) / h))
end

-- A window: shadow + rounded gradient body + night sky + animated border, with an open/close animation.
local function window(w, h)
	local root = new("Frame", {
		AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1, ZIndex = 2, Parent = gui,
	})
	local sc = new("UIScale", { Scale = fit(w, h) * 0.84, Parent = root })
	shadow(root)
	local body = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.WHITE, ClipsDescendants = true, Active = true, Parent = root,
	}, { corner(18), gradient(35, ColorSequence.new(C.BG2, C.BG0)) })
	sky(body, 44)
	glowStroke(body)
	-- frees the mouse in games that lock it (first person, shift lock)
	new("TextButton", { Modal = true, Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, Text = "", Parent = root })
	-- the content appears from behind a veil while the window grows
	local veil = new("Frame", {
		Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BG0, ZIndex = 60, Parent = body,
	}, { corner(18) })
	tween(veil, 0.55, { BackgroundTransparency = 1 }, ES.Quad)
	task.delay(0.6, function() veil.Visible = false end)
	tween(sc, 0.55, { Scale = fit(w, h) }, ES.Back)
	sfx("open")

	local win = { root = root, body = body, scale = sc, w = w, h = h }
	function win:Close()
		veil.Visible = true
		tween(veil, 0.16, { BackgroundTransparency = 0 }, ES.Quad)
		tween(sc, 0.2, { Scale = sc.Scale * 0.9 }, ES.Quad, ED.In)
		task.delay(0.2, function() root:Destroy() end)
	end
	return win
end

local function dragHandle(parent, size)
	return new("TextButton", {
		Name = "DragHandle", Size = size, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = parent,
	})
end

local function draggable(handle, target)
	local st = { moved = false }
	local dragging, startInput, startPos = false, nil, nil
	bind(handle.InputBegan, function(i)
		if isPress(i) then dragging, startInput, startPos, st.moved = true, i.Position, target.Position, false end
	end)
	bind(UIS.InputChanged, function(i)
		if dragging and isMove(i) then
			local d = i.Position - startInput
			if math.abs(d.X) + math.abs(d.Y) > 4 then st.moved = true end
			target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	bind(UIS.InputEnded, function(i)
		if isPress(i) then dragging = false end
	end)
	return st
end

-- Button. p.style: "primary" (gradient) | "outline" (cyan) | "danger" (red) | "ghost" (panel)
-- Grows under the mouse, shrinks when pressed, light sweep on primary, ripple and sound on click.
local function Btn(p)
	local style = p.style or "primary"
	local r = p.radius or 10
	local slot = new("Frame", {
		Size = p.Size, Position = p.Position or UDim2.new(), AnchorPoint = p.AnchorPoint or Vector2.new(0, 0),
		LayoutOrder = p.LayoutOrder or 0, BackgroundTransparency = 1, Parent = p.Parent,
	})
	local holder = new("Frame", {
		AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.PANEL, ClipsDescendants = true, Parent = slot,
	}, { corner(r) })
	local sc = new("UIScale", { Parent = holder })
	local textCol, hoverCol, st = C.TEXT, C.WHITE, nil
	if style == "primary" then
		holder.BackgroundColor3 = C.WHITE
		gradient(20, GRAD_BTN).Parent = holder
		textCol = C.WHITE
	elseif style == "outline" then
		holder.BackgroundColor3 = C.CYAN
		holder.BackgroundTransparency = 0.92
		st = stroke(C.CYAN, 0.3)
		textCol, hoverCol = C.CYAN, C.CYAN
	elseif style == "danger" then
		holder.BackgroundColor3 = C.BAD
		holder.BackgroundTransparency = 0.92
		st = stroke(C.BAD, 0.4)
		textCol, hoverCol = C.BAD, C.BAD
	else
		holder.BackgroundTransparency = 0.25
		st = stroke(C.LINE, 0.15)
	end
	if st then st.Parent = holder end
	local hover = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = hoverCol, BackgroundTransparency = 1, Parent = holder,
	}, { corner(r) })
	local shine = nil
	if style == "primary" then
		shine = new("Frame", {
			AnchorPoint = MID, Position = UDim2.fromScale(-0.3, 0.5), Size = UDim2.fromScale(0.35, 1),
			BackgroundColor3 = C.WHITE, Parent = holder,
		}, { new("UIGradient", { Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1),
		}) }) })
	end
	local b = new("TextButton", {
		Name = p.Name or "Button", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false,
		Text = p.Text or "", Font = p.Font or F_BOLD, TextSize = p.TextSize or 13, TextColor3 = textCol, ZIndex = 3, Parent = holder,
	})
	local o = { frame = slot, holder = holder, btn = b, enabled = true }
	b.MouseEnter:Connect(function()
		if not o.enabled then return end
		sfx("hover")
		tween(hover, 0.15, { BackgroundTransparency = 0.9 })
		tween(sc, 0.25, { Scale = 1.035 }, ES.Back)
		if shine then
			shine.Position = UDim2.fromScale(-0.3, 0.5)
			tween(shine, 0.65, { Position = UDim2.fromScale(1.3, 0.5) }, ES.Quad)
		end
	end)
	b.MouseLeave:Connect(function()
		tween(hover, 0.25, { BackgroundTransparency = 1 })
		tween(sc, 0.25, { Scale = 1 })
	end)
	b.MouseButton1Down:Connect(function() if o.enabled then tween(sc, 0.08, { Scale = 0.96 }) end end)
	b.MouseButton1Up:Connect(function() tween(sc, 0.25, { Scale = 1.035 }, ES.Back) end)
	b.InputBegan:Connect(function(i)
		if o.enabled and isPress(i) then ripple(holder, i.Position, hoverCol) end
	end)
	function o:SetText(t) b.Text = t end
	function o:SetEnabled(v)
		o.enabled = v and true or false
		b.TextTransparency = o.enabled and 0 or 0.55
	end
	function o:OnClick(fn)
		b.MouseButton1Click:Connect(function()
			if o.enabled then sfx("click"); fn() end
		end)
	end
	return o
end

-- Glass panel: translucent fill, thin edge that is brighter at the top.
local function card(props, r)
	props.BackgroundColor3 = props.BackgroundColor3 or C.PANEL
	if props.BackgroundTransparency == nil then props.BackgroundTransparency = 0.28 end
	local f = new("Frame", props, { corner(r or 12) })
	local s = stroke(C.LILAC, 0.72)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.75), Parent = s })
	s.Parent = f
	return f, s
end
-- the edge of a card lights up while the mouse is over `hit`
local function hoverGlow(hit, s)
	hit.MouseEnter:Connect(function() tween(s, 0.2, { Color = C.CYAN, Transparency = 0.25 }) end)
	hit.MouseLeave:Connect(function() tween(s, 0.35, { Color = C.LILAC, Transparency = 0.72 }) end)
end

-- Small coloured pill with an optional status dot. o:Set(text, colour, withDot)
local function chip(parent, order)
	local f = new("Frame", {
		Size = UDim2.fromOffset(40, 22), BackgroundColor3 = C.CYAN, BackgroundTransparency = 0.86,
		LayoutOrder = order or 0, Parent = parent,
	}, { round() })
	local dot = new("Frame", {
		Size = UDim2.fromOffset(6, 6), Position = UDim2.new(0, 9, 0.5, -3), BackgroundColor3 = C.CYAN, Visible = false, Parent = f,
	}, { round() })
	local l = label({
		Size = UDim2.new(1, -18, 1, 0), Position = UDim2.fromOffset(9, 0), TextSize = 11, Font = F_MED,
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
		l.Position = UDim2.fromOffset(9 + off, 0)
		l.Size = UDim2.new(1, -18 - off, 1, 0)
		f.Size = UDim2.fromOffset(textWidth(txt, 11, F_MED) + 20 + off, 22)
	end
	return o
end

-- Progress bar. o:Set(0..1, animate)
local function progress(parent, pos, size)
	local track = new("Frame", { Size = size, Position = pos, BackgroundColor3 = C.LINE, BackgroundTransparency = 0.3, Parent = parent }, { round() })
	local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.WHITE, Parent = track }, { round(), gradient(0) })
	local o = { track = track, fill = fill }
	function o:Set(frac, animate)
		frac = math.clamp(frac, 0, 1)
		if animate then tween(fill, 0.5, { Size = UDim2.fromScale(frac, 1) }) else fill.Size = UDim2.fromScale(frac, 1) end
	end
	return o
end

-- Round gauge drawn with two half circles. o:Set(0..1), clockwise from the top.
local function ring(parent, pos, size, thick)
	local box = new("Frame", { Position = pos, Size = UDim2.fromOffset(size, size), BackgroundTransparency = 1, Parent = parent })
	local d = size - thick * 2
	local track = new("Frame", {
		Position = UDim2.fromOffset(thick, thick), Size = UDim2.fromOffset(d, d), BackgroundTransparency = 1, Parent = box,
	}, { round() })
	stroke(C.LINE, 0.25, thick).Parent = track
	local grads = {}
	for i = 1, 2 do
		local clip = new("Frame", {
			Position = UDim2.fromScale(i == 1 and 0.5 or 0, 0), Size = UDim2.fromScale(0.5, 1),
			BackgroundTransparency = 1, ClipsDescendants = true, Parent = box,
		})
		local circle = new("Frame", {
			Position = UDim2.fromOffset(i == 1 and (thick - size / 2) or thick, thick), Size = UDim2.fromOffset(d, d),
			BackgroundTransparency = 1, Parent = clip,
		}, { round() })
		local st = stroke(C.CYAN, 0, thick)
		grads[i] = new("UIGradient", {
			Rotation = (i == 1) and 0 or 180,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0),
				NumberSequenceKeypoint.new(0.501, 1), NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = st,
		})
		st.Parent = circle
	end
	local o = { box = box }
	function o:Set(frac)
		local deg = math.clamp(frac, 0, 1) * 360
		grads[1].Rotation = math.clamp(deg, 0, 180)
		grads[2].Rotation = math.clamp(deg, 180, 360)
	end
	return o
end

-- On/off switch. o.state, o:Render(seconds)
local function switch(parent, pos, state)
	local track = new("Frame", { Size = UDim2.fromOffset(42, 24), Position = pos, BackgroundColor3 = C.LINE, Parent = parent }, { round() })
	local fill = new("Frame", {
		Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.WHITE, BackgroundTransparency = 1, Parent = track,
	}, { round(), gradient(0) })
	local knob = new("Frame", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.MUTED, Parent = track }, { round() })
	local o = { track = track, state = state and true or false }
	function o:Render(t)
		tween(fill, t, { BackgroundTransparency = o.state and 0 or 1 })
		tween(knob, t, { BackgroundColor3 = o.state and C.WHITE or C.MUTED })
		tween(knob, t * 1.4, { Position = UDim2.fromOffset(o.state and 21 or 3, 3) }, ES.Back)
	end
	o:Render(0)
	return o
end

-- Vertical scrolling list (or 2-column grid) whose canvas follows its content, also under a UIScale.
local function scroller(parent, pos, size, gap, getScale, grid)
	local s = new("ScrollingFrame", {
		Size = size or UDim2.fromScale(1, 1), Position = pos or UDim2.new(), BackgroundTransparency = 1,
		ScrollBarThickness = 3, ScrollBarImageColor3 = C.ACCENT, ScrollBarImageTransparency = 0.3,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), Parent = parent,
	})
	local lay
	if grid then
		lay = new("UIGridLayout", {
			CellSize = UDim2.new(0.5, -(gap or 10), 0, grid), CellPadding = UDim2.fromOffset(gap or 10, gap or 10),
			SortOrder = Enum.SortOrder.LayoutOrder, Parent = s,
		})
	else
		lay = new("UIListLayout", { Padding = UDim.new(0, gap or 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
	end
	pad(1, 1, 9, 0).Parent = s
	local function upd()
		local k = (getScale and getScale()) or 1
		if k <= 0 then k = 1 end
		s.CanvasSize = UDim2.fromOffset(0, lay.AbsoluteContentSize.Y / k + 8)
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
	}, { corner(math.floor(size * 0.28)) })
	if LOGO_ASSET then
		new("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = LOGO_ASSET, ScaleType = Enum.ScaleType.Crop, Parent = box,
		}, { corner(math.floor(size * 0.28)) })
		return box
	end
	-- drawn fallback: gradient crescent moon, white star, cyan dot
	local s = math.floor(size * 0.6)
	new("Frame", {
		Size = UDim2.fromOffset(s, s), Position = UDim2.new(0.5, -s / 2 - size * 0.06, 0.5, -s / 2), BackgroundColor3 = C.WHITE, Parent = box,
	}, { round(), gradient(70, GRAD_TXT) })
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

-- Small night scene used as the picture of the built-in script: glow, a few stars, the moon.
local function moonArt(parent, size)
	halo(parent, UDim2.fromScale(0.5, 0.5), size * 3, C.CYAN, 0.03, 1)
	for _ = 1, 14 do
		local d = (math.random() < 0.3) and 3 or 2
		new("Frame", {
			Position = UDim2.fromScale(0.04 + math.random() * 0.92, 0.08 + math.random() * 0.84), Size = UDim2.fromOffset(d, d),
			BackgroundColor3 = C.WHITE, BackgroundTransparency = 0.15 + math.random() * 0.5, Parent = parent,
		}, { round() })
	end
	local m = logo(parent, size, UDim2.fromScale(0.5, 0.5), MID)
	stroke(C.LILAC, 0.55).Parent = m
	return m
end

-- Roblox pictures (rbxthumb) normally load by themselves. When one has not loaded after a few seconds, its address
-- is asked to the public thumbnails API (no key needed) and a cached copy is shown instead.
local function ensureImage(img, apiUrl, file)
	task.spawn(function()
		task.wait(3)
		if not img.Parent then return end
		local okL, isL = pcall(function() return img.IsLoaded end)
		if okL and isL then return end
		local d = getJSON(apiUrl)
		local t = d and type(d.data) == "table" and d.data[1]
		if type(t) == "table" and type(t.thumbnails) == "table" then t = t.thumbnails[1] end
		if type(t) == "table" and type(t.imageUrl) == "string" and t.imageUrl ~= "" then
			local a = cacheImage(t.imageUrl, file, true)
			if a and img.Parent then img.Image = a end
		end
	end)
end
local THUMB_API = "https://thumbnails.roblox.com/v1/"
local function avatarApi(userId)
	return THUMB_API .. "users/avatar-headshot?userIds=" .. num(userId) .. "&size=150x150&format=Png&isCircular=false"
end
local function iconApi(universe)
	return THUMB_API .. "games/icons?universeIds=" .. num(universe) .. "&returnPolicy=PlaceHolder&size=150x150&format=Png&isCircular=false"
end
local function thumbApi(universe)
	return THUMB_API .. "games/multiget/thumbnails?universeIds=" .. num(universe) .. "&countPerUniverse=1&defaults=true&size=768x432&format=Png&isCircular=false"
end

local function brand(parent, pos, size, textSize)
	local l = label({ Size = size, Position = pos, Text = CFG.NAME, Font = F_BOLD, TextSize = textSize or 17, TextColor3 = C.WHITE, Parent = parent })
	gradient(0, GRAD_TXT).Parent = l
	return l
end

-- The name in wide capitals, one label per letter so they can appear one after the other.
local function wordmark(parent, pos, textSize, gap)
	local name = string.upper(CFG.NAME)
	local holder = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = pos, Size = UDim2.fromOffset(#name * gap, textSize + 6),
		BackgroundTransparency = 1, Parent = parent,
	})
	local letters = {}
	for i = 1, #name do
		local l = label({
			Size = UDim2.new(0, gap, 1, 0), Position = UDim2.fromOffset((i - 1) * gap, 0), Text = name:sub(i, i),
			Font = F_BLACK, TextSize = textSize, TextColor3 = C.WHITE, TextXAlignment = CENTER,
			TextTruncate = Enum.TextTruncate.None, Parent = holder,
		})
		gradient(90, GRAD_TXT).Parent = l
		letters[i] = l
	end
	local o = { frame = holder, letters = letters }
	function o:Reveal(delay)
		for i, l in ipairs(letters) do
			l.TextTransparency = 1
			l.Position = UDim2.fromOffset((i - 1) * gap, 14)
			tween(l, 0.5, { TextTransparency = 0, Position = UDim2.fromOffset((i - 1) * gap, 0) }, ES.Back, ED.Out, (delay or 0) + i * 0.07)
		end
	end
	return o
end

-- ================= Toasts =================
local toastHolder = new("Frame", {
	AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -18, 1, -18), Size = UDim2.fromOffset(330, 420),
	BackgroundTransparency = 1, ZIndex = 20, Parent = gui,
}, { new("UIListLayout", {
	VerticalAlignment = Enum.VerticalAlignment.Bottom, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder,
}) })
local toastN = 0

local function notify(msg, kind)
	toastN = toastN + 1
	local col = (kind == "bad" and C.BAD) or (kind == "good" and C.GOOD) or C.CYAN
	local glyph = (kind == "bad" and "!") or (kind == "good" and "✓") or "i"
	local slot = new("Frame", { Size = UDim2.new(1, 0, 0, 66), BackgroundTransparency = 1, LayoutOrder = toastN, Parent = toastHolder })
	local box = new("Frame", {
		Size = UDim2.fromScale(1, 1), Position = UDim2.new(1, 50, 0, 0), BackgroundColor3 = C.BG, BackgroundTransparency = 0.04,
		ClipsDescendants = true, Parent = slot,
	}, { corner(12) })
	stroke(col, 0.55).Parent = box
	local ic = new("Frame", {
		Size = UDim2.fromOffset(30, 30), Position = UDim2.fromOffset(14, 17), BackgroundColor3 = col, BackgroundTransparency = 0.82, Parent = box,
	}, { round() })
	label({ Size = UDim2.fromScale(1, 1), Text = glyph, Font = F_BOLD, TextSize = 14, TextColor3 = col, TextXAlignment = CENTER, Parent = ic })
	label({ Size = UDim2.new(1, -70, 0, 16), Position = UDim2.fromOffset(56, 11), Text = CFG.NAME, Font = F_BOLD, TextSize = 12, Parent = box })
	label({
		Size = UDim2.new(1, -70, 0, 28), Position = UDim2.fromOffset(56, 28), Text = tostring(msg), TextSize = 11, TextColor3 = C.MUTED,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = box,
	})
	local line = new("Frame", { Size = UDim2.new(1, 0, 0, 2), Position = UDim2.new(0, 0, 1, -2), BackgroundColor3 = col, BackgroundTransparency = 0.3, Parent = box })
	tween(box, 0.5, { Position = UDim2.new() }, ES.Back)
	tween(line, 3.8, { Size = UDim2.new(0, 0, 0, 2) }, ES.Linear)
	sfx(kind == "bad" and "error" or "notify")
	task.delay(3.8, function()
		if not slot.Parent then return end
		tween(box, 0.3, { Position = UDim2.new(1, 50, 0, 0) }, ES.Quad, ED.In)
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
-- Controls are grouped in section cards on the Home page. A control added before any Section opens one by itself.
local function makeAPI(hub)
	local API = {}
	local HEAD, GAP = 40, 6
	local cur = nil

	local function openSection(name)
		hub.order = hub.order + 1
		hub.empty.Visible = false
		if hub.offer then hub.offer.Visible = false end
		local f = card({ Size = UDim2.new(1, 0, 0, HEAD + GAP), LayoutOrder = hub.order, ClipsDescendants = true, Parent = hub.home }, 12)
		new("Frame", { Size = UDim2.fromOffset(3, 14), Position = UDim2.fromOffset(14, 13), BackgroundColor3 = C.WHITE, Parent = f }, { round(), gradient(90) })
		label({
			Size = UDim2.new(1, -40, 0, HEAD), Position = UDim2.fromOffset(26, 0), Text = string.upper(tostring(name)), TextSize = 11,
			Font = F_BOLD, TextColor3 = C.LILAC, Parent = f,
		})
		local inner = new("Frame", {
			Size = UDim2.new(1, -20, 0, 0), Position = UDim2.fromOffset(10, HEAD), BackgroundTransparency = 1, Parent = f,
		}, { new("UIListLayout", { Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder }) })
		local sec = { frame = f, inner = inner, rows = {} }
		function sec.resize(animate)
			local total = 0
			for _, info in ipairs(sec.rows) do total = total + info.h + GAP end
			inner.Size = UDim2.new(1, -20, 0, total)
			local size = UDim2.new(1, 0, 0, HEAD + total + GAP)
			if animate then tween(f, 0.28, { Size = size }) else f.Size = size end
		end
		function sec.slot(h)
			local info = { h = h, order = #sec.rows + 1 }
			sec.rows[info.order] = info
			sec.resize(false)
			return info
		end
		cur = sec
		return sec
	end

	local function row(h)
		local sec = cur or openSection(T("features"))
		local info = sec.slot(h)
		local r = new("Frame", {
			Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.45,
			LayoutOrder = info.order, ClipsDescendants = true, Parent = sec.inner,
		}, { corner(9) })
		return r, info, sec
	end
	local function rowHover(hit, r)
		hit.MouseEnter:Connect(function() tween(r, 0.15, { BackgroundTransparency = 0.2 }) end)
		hit.MouseLeave:Connect(function() tween(r, 0.25, { BackgroundTransparency = 0.45 }) end)
	end

	function API:Section(name)
		openSection(name)
	end

	function API:Label(txt)
		local sec = cur or openSection(T("features"))
		local info = sec.slot(20)
		local l = label({
			Size = UDim2.new(1, 0, 0, 20), Text = "  " .. tostring(txt), TextSize = 12, TextColor3 = C.MUTED,
			LayoutOrder = info.order, Parent = sec.inner,
		})
		return { Set = function(_, v) l.Text = "  " .. tostring(v) end }
	end

	function API:Toggle(name, default, cb)
		local r = row(44)
		label({ Size = UDim2.new(1, -76, 1, 0), Position = UDim2.fromOffset(14, 0), Text = tostring(name), Font = F_MED, Parent = r })
		local sw = switch(r, UDim2.new(1, -54, 0.5, -12), default)
		local hit = new("TextButton", { Name = "Toggle", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = r })
		rowHover(hit, r)
		local obj = {}
		function obj:Set(v)
			sw.state = v and true or false
			sw:Render(0.22)
			if cb then task.spawn(pcall, cb, sw.state) end
		end
		function obj:Get() return sw.state end
		hit.MouseButton1Click:Connect(function()
			sfx(sw.state and "off" or "on")
			obj:Set(not sw.state)
		end)
		if sw.state and cb then task.spawn(pcall, cb, sw.state) end
		return obj
	end

	function API:Button(name, cb)
		local sec = cur or openSection(T("features"))
		local info = sec.slot(38)
		local b = Btn({ Size = UDim2.new(1, 0, 0, 38), Text = tostring(name), style = "ghost", radius = 9, LayoutOrder = info.order, Parent = sec.inner })
		b:OnClick(function() if cb then task.spawn(pcall, cb) end end)
		return b
	end

	function API:Slider(name, min, max, default, cb)
		local r = row(58)
		label({ Size = UDim2.new(1, -100, 0, 18), Position = UDim2.fromOffset(14, 9), Text = tostring(name), Font = F_MED, Parent = r })
		local pill = new("Frame", {
			Size = UDim2.fromOffset(52, 20), Position = UDim2.new(1, -66, 0, 8), BackgroundColor3 = C.CYAN, BackgroundTransparency = 0.86, Parent = r,
		}, { round() })
		local valL = label({ Size = UDim2.fromScale(1, 1), TextColor3 = C.CYAN, Font = F_BOLD, TextSize = 11, TextXAlignment = CENTER, Parent = pill })
		local bar = new("Frame", { Size = UDim2.new(1, -28, 0, 5), Position = UDim2.fromOffset(14, 40), BackgroundColor3 = C.LINE, Parent = r }, { round() })
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.WHITE, Parent = bar }, { round(), gradient(0) })
		local knob = new("Frame", {
			Size = UDim2.fromOffset(14, 14), AnchorPoint = MID, Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = C.WHITE, Parent = bar,
		}, { round() })
		local knobGlow = stroke(C.CYAN, 1, 4)
		knobGlow.Parent = knob
		local hit = new("TextButton", {
			Name = "Slider", Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 29), BackgroundTransparency = 1, Text = "", Parent = r,
		})
		min, max = tonumber(min) or 0, tonumber(max) or 100
		local value = math.clamp(tonumber(default) or min, min, max)
		local function set(v, fire)
			local old = value
			value = math.clamp(math.floor(v + 0.5), min, max)
			local frac = (value - min) / math.max(max - min, 1)
			fill.Size = UDim2.fromScale(frac, 1)
			knob.Position = UDim2.fromScale(frac, 0.5)
			valL.Text = tostring(value)
			if fire and value ~= old then
				sfx("tick")
				if cb then task.spawn(pcall, cb, value) end
			end
		end
		set(value, false)
		local dragging = false
		local function fromX(x)
			set(min + (max - min) * math.clamp((x - hit.AbsolutePosition.X) / math.max(hit.AbsoluteSize.X, 1), 0, 1), true)
		end
		local function grab(on)
			dragging = on
			tween(knob, 0.15, { Size = UDim2.fromOffset(on and 18 or 14, on and 18 or 14) })
			tween(knobGlow, 0.15, { Transparency = on and 0.7 or 1 })
		end
		hit.InputBegan:Connect(function(i)
			if isPress(i) then grab(true); fromX(i.Position.X) end
		end)
		bind(UIS.InputChanged, function(i)
			if dragging and isMove(i) then fromX(i.Position.X) end
		end)
		bind(UIS.InputEnded, function(i)
			if dragging and isPress(i) then grab(false) end
		end)
		return { Set = function(_, v) set(tonumber(v) or min, true) end, Get = function() return value end }
	end

	function API:Dropdown(name, options, default, cb)
		options = options or {}
		local r, info, sec = row(44)
		label({ Size = UDim2.new(0.5, -14, 0, 44), Position = UDim2.fromOffset(14, 0), Text = tostring(name), Font = F_MED, Parent = r })
		local cur2 = label({
			Size = UDim2.new(0.5, -44, 0, 44), Position = UDim2.new(0.5, 0, 0, 0), TextColor3 = C.CYAN, Font = F_MED,
			TextXAlignment = RIGHT, Parent = r,
		})
		local arrow = label({
			Size = UDim2.fromOffset(20, 44), Position = UDim2.new(1, -32, 0, 0), Text = "›", TextSize = 18, Rotation = 90,
			TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = r,
		})
		local head = new("TextButton", { Name = "Dropdown", Size = UDim2.new(1, 0, 0, 44), BackgroundTransparency = 1, Text = "", Parent = r })
		local value = default
		if value == nil then value = options[1] end
		cur2.Text = tostring(value == nil and "" or value)
		local open = false
		local marks = {}
		local function renderMarks()
			for opt, m in pairs(marks) do m.Visible = (opt == value) end
		end
		local function setOpen(v)
			open = v
			info.h = open and (50 + #options * 32) or 44
			tween(r, 0.28, { Size = UDim2.new(1, 0, 0, info.h) })
			tween(arrow, 0.28, { Rotation = open and 270 or 90 })
			sec.resize(true)
			sfx(open and "on" or "off")
		end
		local obj = {}
		function obj:Set(v)
			value = v
			cur2.Text = tostring(v)
			renderMarks()
			if cb then task.spawn(pcall, cb, v) end
		end
		function obj:Get() return value end
		for i, opt in ipairs(options) do
			local ob = new("TextButton", {
				Name = "Option", Size = UDim2.new(1, -16, 0, 28), Position = UDim2.fromOffset(8, 46 + (i - 1) * 32),
				BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.5, AutoButtonColor = false, Text = "   " .. tostring(opt),
				Font = F_REG, TextSize = 12, TextColor3 = C.TEXT, TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
			}, { corner(7) })
			marks[opt] = label({
				Size = UDim2.fromOffset(20, 28), Position = UDim2.new(1, -28, 0, 0), Text = "✓", Font = F_BOLD, TextSize = 12,
				TextColor3 = C.CYAN, TextXAlignment = CENTER, Visible = false, Parent = ob,
			})
			ob.MouseEnter:Connect(function() tween(ob, 0.15, { BackgroundTransparency = 0.1 }) end)
			ob.MouseLeave:Connect(function() tween(ob, 0.2, { BackgroundTransparency = 0.5 }) end)
			ob.MouseButton1Click:Connect(function() obj:Set(opt); setOpen(false) end)
		end
		renderMarks()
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

-- ================= Built-in Universal script =================
-- Works in every game. Never started automatically: the player launches it from Home or Scripts.
-- Everything it changes is put back when the hub closes (hub.cleanups).
local function universalScript(N, hub)
	local Lighting = game:GetService("Lighting")
	local TeleportService = game:GetService("TeleportService")
	local alive = true
	local cons = {}
	local function on(signal, fn) local c = signal:Connect(fn); cons[#cons + 1] = c; return c end
	local function hum() local c = LP.Character; return c and c:FindFirstChildOfClass("Humanoid") end
	local function rootPart() local c = LP.Character; return c and c:FindFirstChild("HumanoidRootPart") end

	local S = {
		speedOn = false, speed = 50, jumpOn = false, jump = 100, infJump = false,
		fly = false, flySpeed = 60, noclip = false, esp = false, bright = false, fov = nil, afk = false,
	}
	local base = {}

	-- fly: the character is carried by a BodyVelocity that follows the camera
	local flyBV, flyBG = nil, nil
	local function stopFly()
		if flyBV then pcall(function() flyBV:Destroy() end); flyBV = nil end
		if flyBG then pcall(function() flyBG:Destroy() end); flyBG = nil end
		local h = hum()
		if h then h.PlatformStand = false end
	end
	local function flyStep()
		local r, h, cam = rootPart(), hum(), workspace.CurrentCamera
		if not (r and h and cam) then return end
		if not flyBV or flyBV.Parent ~= r then
			stopFly()
			flyBV = new("BodyVelocity", { MaxForce = Vector3.new(1e9, 1e9, 1e9), Velocity = Vector3.new(0, 0, 0), Parent = r })
			flyBG = new("BodyGyro", { MaxTorque = Vector3.new(1e9, 1e9, 1e9), P = 9e4, CFrame = r.CFrame, Parent = r })
		end
		h.PlatformStand = true
		local cf = cam.CFrame
		local dir = Vector3.new(0, 0, 0)
		if not UIS:GetFocusedTextBox() then
			-- MoveDirection covers keyboard, gamepad and the mobile stick
			local md = h.MoveDirection
			if md.Magnitude > 0.05 then
				local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				if look.Magnitude > 0.001 then look = look.Unit end
				dir = cf.LookVector * md:Dot(look) + cf.RightVector * md:Dot(cf.RightVector)
			end
			if UIS:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
			if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
		end
		if dir.Magnitude > 0.001 then dir = dir.Unit end
		flyBV.Velocity = dir * S.flySpeed
		flyBG.CFrame = cf
	end

	-- ESP: outline + name and distance above every other player
	local espFolder = new("Folder", { Name = "NYXEL_ESP" })
	pcall(function() espFolder.Parent = gui.Parent end)
	local espOf = {}
	local function espClear(plr)
		local e = espOf[plr]
		if not e then return end
		espOf[plr] = nil
		for _, x in ipairs(e.items) do pcall(function() x:Destroy() end) end
	end
	local function espBuild(plr)
		espClear(plr)
		if not S.esp or plr == LP then return end
		local c = plr.Character
		if not c then return end
		local e = { items = {}, name = plr.DisplayName }
		e.items[1] = new("Highlight", {
			Adornee = c, FillColor = C.ACCENT, FillTransparency = 0.7, OutlineColor = C.CYAN, OutlineTransparency = 0,
			DepthMode = Enum.HighlightDepthMode.AlwaysOnTop, Parent = espFolder,
		})
		local head = c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart")
		if head then
			local bb = new("BillboardGui", {
				Adornee = head, Size = UDim2.fromOffset(180, 26), StudsOffset = Vector3.new(0, 2.6, 0), AlwaysOnTop = true, Parent = espFolder,
			})
			e.label = label({
				Size = UDim2.fromScale(1, 1), Text = e.name, Font = F_BOLD, TextSize = 13, TextColor3 = C.WHITE,
				TextXAlignment = CENTER, TextStrokeTransparency = 0.4, TextTruncate = Enum.TextTruncate.None, Parent = bb,
			})
			e.head = head
			e.items[2] = bb
		end
		espOf[plr] = e
	end
	local function espAll()
		for _, plr in ipairs(Players:GetPlayers()) do
			if S.esp then espBuild(plr) else espClear(plr) end
		end
	end
	local function watch(plr)
		if plr == LP then return end
		on(plr.CharacterAdded, function()
			task.wait(0.5)
			if alive then espBuild(plr) end
		end)
	end
	for _, plr in ipairs(Players:GetPlayers()) do watch(plr) end
	on(Players.PlayerAdded, watch)
	on(Players.PlayerRemoving, espClear)

	-- fullbright: the lighting is remembered, then forced while the option is on
	local litSaved = nil
	local function setBright(v)
		if v then
			litSaved = litSaved or {
				Brightness = Lighting.Brightness, ClockTime = Lighting.ClockTime, FogEnd = Lighting.FogEnd,
				GlobalShadows = Lighting.GlobalShadows, Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient,
			}
		elseif litSaved then
			for k, val in pairs(litSaved) do pcall(function() Lighting[k] = val end) end
			litSaved = nil
		end
	end

	-- ---------- controls ----------
	N:Section("Movement")
	N:Toggle("Custom speed", false, function(v)
		S.speedOn = v
		local h = hum()
		if not h then return end
		if v then base.speed = base.speed or h.WalkSpeed
		else h.WalkSpeed = base.speed or 16; base.speed = nil end
	end)
	N:Slider("Speed", 16, 250, 50, function(v) S.speed = v end)
	N:Toggle("Custom jump", false, function(v)
		S.jumpOn = v
		local h = hum()
		if not h then return end
		if v then
			base.jumpPower, base.jumpHeight = base.jumpPower or h.JumpPower, base.jumpHeight or h.JumpHeight
		else
			h.JumpPower, h.JumpHeight = base.jumpPower or 50, base.jumpHeight or 7.2
			base.jumpPower, base.jumpHeight = nil, nil
		end
	end)
	N:Slider("Jump power", 50, 300, 100, function(v) S.jump = v end)
	N:Toggle("Infinite jump", false, function(v) S.infJump = v end)
	N:Toggle("Fly  (Space up, Left Ctrl down)", false, function(v)
		S.fly = v
		if not v then stopFly() end
	end)
	N:Slider("Fly speed", 20, 300, 60, function(v) S.flySpeed = v end)
	N:Toggle("Noclip", false, function(v) S.noclip = v end)

	N:Section("Visuals")
	N:Toggle("Player ESP", false, function(v) S.esp = v; espAll() end)
	N:Toggle("Fullbright", false, function(v) S.bright = v; setBright(v) end)
	local cam0 = workspace.CurrentCamera
	base.fov = cam0 and cam0.FieldOfView or 70
	N:Slider("Field of view", 30, 120, math.floor(base.fov + 0.5), function(v) S.fov = v end)

	N:Section("Server")
	N:Toggle("Anti-AFK", false, function(v) S.afk = v end)
	N:Button("Reset character", function()
		local h = hum()
		if h then h.Health = 0 end
	end)
	N:Button("Rejoin this server", function()
		N:Notify("Rejoining...")
		pcall(function()
			if #Players:GetPlayers() <= 1 then TeleportService:Teleport(game.PlaceId, LP)
			else TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, LP) end
		end)
	end)
	N:Button("Server hop", function()
		N:Notify("Looking for another server...")
		local d = getJSON("https://games.roblox.com/v1/games/" .. num(game.PlaceId) .. "/servers/Public?sortOrder=Desc&excludeFullGames=true&limit=100")
		local list = {}
		if d and type(d.data) == "table" then
			for _, sv in ipairs(d.data) do
				if type(sv) == "table" and type(sv.id) == "string" and sv.id ~= game.JobId
					and (tonumber(sv.playing) or 0) < (tonumber(sv.maxPlayers) or 0) then
					list[#list + 1] = sv.id
				end
			end
		end
		if #list == 0 then N:Notify("No other server found.", "bad"); return end
		local id = list[math.random(1, #list)]
		pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LP) end)
	end)

	-- ---------- loops ----------
	on(RunService.Heartbeat, function()
		local h = hum()
		if h then
			if S.speedOn and h.WalkSpeed ~= S.speed then h.WalkSpeed = S.speed end
			if S.jumpOn then
				if h.UseJumpPower then
					if h.JumpPower ~= S.jump then h.JumpPower = S.jump end
				else
					local jh = S.jump * 0.144
					if h.JumpHeight ~= jh then h.JumpHeight = jh end
				end
			end
		end
		if S.fly then flyStep() end
	end)
	on(RunService.Stepped, function()
		if not S.noclip then return end
		local c = LP.Character
		if not c then return end
		for _, p in ipairs(c:GetDescendants()) do
			if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
		end
	end)
	on(RunService.RenderStepped, function()
		local cam = workspace.CurrentCamera
		if S.fov and cam and cam.FieldOfView ~= S.fov then cam.FieldOfView = S.fov end
	end)
	on(UIS.JumpRequest, function()
		if not S.infJump then return end
		local h = hum()
		if h then h:ChangeState(Enum.HumanoidStateType.Jumping) end
	end)
	on(LP.Idled, function()
		if not S.afk then return end
		pcall(function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:ClickButton2(Vector2.new(0, 0))
		end)
	end)
	task.spawn(function()
		while alive do
			if S.bright then
				pcall(function()
					Lighting.Brightness, Lighting.ClockTime, Lighting.FogEnd, Lighting.GlobalShadows = 2, 14, 100000, false
					Lighting.Ambient, Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178), Color3.fromRGB(178, 178, 178)
				end)
			end
			if S.esp then
				local r = rootPart()
				for _, plr in ipairs(Players:GetPlayers()) do
					local e = espOf[plr]
					if plr ~= LP and plr.Character then
						if not (e and e.head and e.head.Parent) then
							espBuild(plr)
						elseif e.label and r then
							e.label.Text = string.format("%s  ·  %dm", e.name, math.floor((e.head.Position - r.Position).Magnitude + 0.5))
						end
					end
				end
			end
			task.wait(0.35)
		end
	end)

	hub.cleanups[#hub.cleanups + 1] = function()
		alive = false
		for _, c in ipairs(cons) do pcall(function() c:Disconnect() end) end
		S.esp, S.fly, S.noclip, S.infJump, S.afk, S.bright = false, false, false, false, false, false
		stopFly()
		setBright(false)
		for _, plr in ipairs(Players:GetPlayers()) do espClear(plr) end
		pcall(function() espFolder:Destroy() end)
		local h = hum()
		if h then
			if S.speedOn then h.WalkSpeed = base.speed or 16 end
			if S.jumpOn then h.JumpPower, h.JumpHeight = base.jumpPower or 50, base.jumpHeight or 7.2 end
		end
		local cam = workspace.CurrentCamera
		if S.fov and cam then cam.FieldOfView = base.fov end
		S.fov = nil
	end
end

-- ================= Hub: sidebar =================
local function hubSidebar(hub)
	local SB, body = hub.SB, hub.body
	local side = new("Frame", { Name = "Sidebar", Size = UDim2.new(0, SB, 1, 0), BackgroundTransparency = 1, Parent = body })
	-- divider that fades out at both ends
	new("Frame", { Size = UDim2.new(0, 1, 1, -44), Position = UDim2.new(1, 0, 0, 22), BackgroundColor3 = C.LILAC, Parent = side }, {
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.8),
			NumberSequenceKeypoint.new(0.8, 0.8), NumberSequenceKeypoint.new(1, 1),
		}) }),
	})

	logo(side, 40, UDim2.fromOffset(20, 22))
	brand(side, UDim2.fromOffset(70, 23), UDim2.fromOffset(SB - 80, 20), 18)
	label({ Size = UDim2.fromOffset(SB - 80, 14), Position = UDim2.fromOffset(70, 45), Text = CFG.VERSION, TextSize = 10, Font = F_MED, TextColor3 = C.MUTED, Parent = side })
	draggable(dragHandle(side, UDim2.new(1, 0, 0, 84)), hub.win.root)

	-- the highlight slides behind the active entry
	local NAV_Y, NAV_H, STEP = 104, 42, 48
	local pill = new("Frame", {
		Size = UDim2.fromOffset(SB - 28, NAV_H), Position = UDim2.fromOffset(14, NAV_Y), BackgroundColor3 = C.WHITE,
		BackgroundTransparency = 0.8, Parent = side,
	}, { corner(11), gradient(0, GRAD_BTN) })
	stroke(C.ACCENT, 0.4).Parent = pill
	new("Frame", { Size = UDim2.fromOffset(3, 18), Position = UDim2.new(0, 0, 0.5, -9), BackgroundColor3 = C.CYAN, Parent = pill }, { round() })
	hub.pill = pill

	for i, id in ipairs({ "home", "scripts", "account", "settings" }) do
		local y = NAV_Y + (i - 1) * STEP
		local item = new("TextButton", {
			Name = "nav_" .. id, Size = UDim2.fromOffset(SB - 28, NAV_H), Position = UDim2.fromOffset(14, y),
			BackgroundColor3 = C.WHITE, BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = side,
		}, { corner(11) })
		local ic = label({
			Size = UDim2.fromOffset(24, NAV_H), Position = UDim2.fromOffset(14, 0), Text = CFG.ICONS[id] or "•", TextSize = 18,
			Font = F_BOLD, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = item,
		})
		local tx = label({ Size = UDim2.new(1, -60, 1, 0), Position = UDim2.fromOffset(48, 0), Font = F_MED, TextSize = 14, TextColor3 = C.MUTED, Parent = item })
		i18n(function() tx.Text = T(id) end)
		hub.nav[id] = { item = item, ic = ic, tx = tx, y = y }
		item.MouseEnter:Connect(function()
			if hub.current == id then return end
			sfx("hover")
			tween(item, 0.15, { BackgroundTransparency = 0.94 })
			tween(tx, 0.2, { Position = UDim2.fromOffset(52, 0) })
		end)
		item.MouseLeave:Connect(function()
			tween(item, 0.25, { BackgroundTransparency = 1 })
			tween(tx, 0.25, { Position = UDim2.fromOffset(48, 0) })
		end)
		item.MouseButton1Click:Connect(function() hub.show(id) end)
	end

	-- key (or session) card
	local kc = card({ Size = UDim2.fromOffset(SB - 28, 70), Position = UDim2.new(0, 14, 1, -150), Parent = side }, 12)
	local kTitle = label({ Size = UDim2.new(1, -24, 0, 12), Position = UDim2.fromOffset(12, 11), TextSize = 9, Font = F_BOLD, TextColor3 = C.MUTED, Parent = kc })
	i18n(function() kTitle.Text = T(CFG.KEY_SYSTEM and "t_key" or "t_session") end)
	local kValue = label({ Size = UDim2.new(1, -24, 0, 20), Position = UDim2.fromOffset(12, 26), TextSize = 15, Font = F_BOLD, Parent = kc })
	local kBar = CFG.KEY_SYSTEM and progress(kc, UDim2.new(0, 12, 1, -14), UDim2.new(1, -24, 0, 4)) or nil
	hub.tickFns[#hub.tickFns + 1] = function(left, frac, _, _, session)
		if kBar then
			kValue.Text = fmtLeft(left)
			kValue.TextColor3 = left > 0 and C.TEXT or C.BAD
			kBar:Set(frac)
		else
			kValue.Text = fmtClock(session)
		end
	end

	-- player card
	local av = new("ImageLabel", {
		Size = UDim2.fromOffset(38, 38), Position = UDim2.new(0, 16, 1, -62), BackgroundColor3 = C.PANEL,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. num(LP.UserId) .. "&w=150&h=150", Parent = side,
	}, { round() })
	glowStroke(av, 0.2, 1.5)
	ensureImage(av, avatarApi(LP.UserId), "nyxel_avatar.png")
	label({ Size = UDim2.new(1, -78, 0, 16), Position = UDim2.new(0, 64, 1, -60), Text = LP.DisplayName, Font = F_BOLD, TextSize = 12, Parent = side })
	label({ Size = UDim2.new(1, -78, 0, 14), Position = UDim2.new(0, 64, 1, -42), Text = "@" .. LP.Name, TextSize = 10, TextColor3 = C.MUTED, Parent = side })
end

-- ================= Hub: home page =================
local function hubHome(hub)
	local page = hub.addPage("home")
	local home = scroller(page, nil, nil, 12, hub.getScale)
	hub.home = home
	local uni = game.GameId
	local iconUrl = "rbxthumb://type=GameIcon&id=" .. num(uni) .. "&w=150&h=150"

	-- hero banner: live game picture, name, status, players
	local hero = new("Frame", { Name = "Hero", Size = UDim2.new(1, 0, 0, 136), BackgroundColor3 = C.PANEL, LayoutOrder = 1, Parent = home }, { corner(14) })
	new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = iconUrl, ImageTransparency = 0.45,
		ScaleType = Enum.ScaleType.Crop, Parent = hero,
	}, { corner(14) })
	local thumb = new("ImageLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop,
		Image = "rbxthumb://type=GameThumbnail&id=" .. num(uni) .. "&w=768&h=432", Parent = hero,
	}, { corner(14) })
	local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BG0, Parent = hero }, { corner(14) })
	new("UIGradient", { Transparency = NumberSequence.new(0.05, 0.72), Parent = shade })
	glowStroke(hero, 0.45)

	local icon = new("ImageLabel", {
		Size = UDim2.fromOffset(84, 84), Position = UDim2.fromOffset(22, 26), BackgroundColor3 = C.BG0, Image = iconUrl, Parent = hero,
	}, { corner(16) })
	stroke(C.WHITE, 0.8, 1.5).Parent = icon
	local found = label({ Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(124, 28), TextSize = 10, Font = F_BOLD, TextColor3 = C.CYAN, Parent = hero })
	i18n(function() found.Text = T("game_found") end)
	local nameL = label({ Size = UDim2.new(1, -150, 0, 26), Position = UDim2.fromOffset(124, 46), Text = "Roblox", TextSize = 21, Font = F_BOLD, Parent = hero })
	local chips = new("Frame", { Size = UDim2.new(1, -150, 0, 22), Position = UDim2.fromOffset(124, 82), BackgroundTransparency = 1, Parent = hero }, {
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
	if uni ~= 0 then
		ensureImage(thumb, thumbApi(uni), "nyxel_thumb.png")
		ensureImage(icon, iconApi(uni), "nyxel_icon.png")
	end

	-- stat tiles
	local tiles = new("Frame", { Size = UDim2.new(1, 0, 0, 74), BackgroundTransparency = 1, LayoutOrder = 2, Parent = home })
	local function tile(idx, titleKey, glyph)
		local f, st = card({ Size = UDim2.new(1 / 3, -8, 1, 0), Position = UDim2.new((idx - 1) / 3, (idx - 1) * 4, 0, 0), Parent = tiles }, 12)
		hoverGlow(f, st)
		local gl = label({ Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -34, 0, 10), Text = glyph, TextSize = 15, Font = F_BOLD, TextColor3 = C.WHITE, TextXAlignment = CENTER, Parent = f })
		gradient(90, GRAD_TXT).Parent = gl
		local t = label({ Size = UDim2.new(1, -52, 0, 12), Position = UDim2.fromOffset(14, 14), TextSize = 9, Font = F_BOLD, TextColor3 = C.MUTED, Parent = f })
		i18n(function() t.Text = T(titleKey) end)
		return f, label({ Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(14, 32), TextSize = 16, Font = F_BOLD, Parent = f })
	end
	local keyTile, keyV = tile(1, CFG.KEY_SYSTEM and "t_key" or "t_session", "◆")
	local keyBar = CFG.KEY_SYSTEM and progress(keyTile, UDim2.new(0, 14, 1, -12), UDim2.new(1, -28, 0, 3)) or nil
	local _, execV = tile(2, "t_exec", "▦")
	local _, perfV = tile(3, "t_perf", "◉")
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

	-- offer: shown when no script matches this game. The player decides, nothing starts by itself.
	local offer = card({
		Name = "Offer", Size = UDim2.new(1, 0, 0, 76), BackgroundColor3 = C.ACCENT, BackgroundTransparency = 0.8,
		LayoutOrder = 3, Visible = false, Parent = home,
	}, 14)
	local oTile = new("Frame", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(16, 16), BackgroundColor3 = C.WHITE, Parent = offer }, { corner(12), gradient(60) })
	logo(oTile, 44)
	local oTitle = label({ Size = UDim2.new(1, -250, 0, 18), Position = UDim2.fromOffset(74, 19), Font = F_BOLD, TextSize = 14, Parent = offer })
	local oSub = label({ Size = UDim2.new(1, -250, 0, 16), Position = UDim2.fromOffset(74, 40), TextSize = 11, TextColor3 = C.MUTED, Parent = offer })
	local oBtn = Btn({ Name = "OfferUniversal", Size = UDim2.fromOffset(150, 36), Position = UDim2.new(1, -166, 0.5, -18), TextSize = 12, Parent = offer })
	i18n(function()
		oTitle.Text, oSub.Text = T("offer_title"), T("offer_sub")
		oBtn:SetText(T("offer_btn"))
	end)
	oBtn:OnClick(function()
		if hub.offerCard and hub.run then hub.run(hub.offerCard) end
	end)
	hub.offer = offer

	-- features (filled by the script API)
	local head = label({ Size = UDim2.new(1, 0, 0, 18), Text = "", TextSize = 10, Font = F_BOLD, TextColor3 = C.MUTED, LayoutOrder = 4, Parent = home })
	i18n(function() head.Text = "  " .. T("features") end)
	hub.empty = card({ Size = UDim2.new(1, 0, 0, 54), LayoutOrder = 5, Parent = home })
	label({ Size = UDim2.fromOffset(20, 54), Position = UDim2.fromOffset(16, 0), Text = "ⓘ", TextSize = 15, Font = F_BOLD, TextColor3 = C.CYAN, Parent = hub.empty })
	local emptyL = label({ Size = UDim2.new(1, -58, 1, 0), Position = UDim2.fromOffset(44, 0), TextSize = 12, TextColor3 = C.MUTED, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = hub.empty })
	i18n(function() emptyL.Text = T("no_features") end)
end

-- ================= Hub: scripts page =================
local function hubScripts(hub)
	local page = hub.addPage("scripts")

	-- search field
	local searchF, sStroke = card({ Size = UDim2.new(1, -9, 0, 40), Parent = page }, 12)
	local lens = new("Frame", { Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(15, 13), BackgroundTransparency = 1, Parent = searchF }, { round() })
	stroke(C.MUTED, 0, 1.6).Parent = lens
	new("Frame", { Size = UDim2.fromOffset(6, 2), Position = UDim2.fromOffset(24, 26), Rotation = 45, BackgroundColor3 = C.MUTED, Parent = searchF }, { round() })
	local searchBox = new("TextBox", {
		Name = "Search", Size = UDim2.new(1, -56, 1, 0), Position = UDim2.fromOffset(42, 0), BackgroundTransparency = 1, Text = "",
		TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED, ClearTextOnFocus = false, Font = F_REG, TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left, Parent = searchF,
	})
	searchBox.Focused:Connect(function() tween(sStroke, 0.2, { Color = C.CYAN, Transparency = 0.2 }) end)
	searchBox.FocusLost:Connect(function() tween(sStroke, 0.3, { Color = C.LILAC, Transparency = 0.72 }) end)
	i18n(function() searchBox.PlaceholderText = T("search") end)

	-- filter pills
	local pills = new("Frame", { Size = UDim2.new(1, -9, 0, 28), Position = UDim2.fromOffset(0, 50), BackgroundTransparency = 1, Parent = page }, {
		new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	local FILTERS = { { "all", "f_all" }, { "this", "tag_this" }, { "uni", "tag_uni" }, { "other", "tag_other" } }
	local pillOf = {}

	local list = scroller(page, UDim2.fromOffset(0, 88), UDim2.new(1, 0, 1, -88), 10, hub.getScale, 148)
	local none = label({
		Size = UDim2.new(1, -9, 0, 40), Position = UDim2.fromOffset(0, 110), TextColor3 = C.MUTED, TextXAlignment = CENTER,
		Visible = false, Parent = page,
	})
	i18n(function() none.Text = T("no_match") end)

	local function stateOf(s)
		if s.demo or (#s.places == 0 and not s.universe) then return "uni" end
		if s.universe and s.universe == game.GameId then return "this" end
		for _, id in ipairs(s.places) do
			if id == game.PlaceId or id == game.GameId then return "this" end
		end
		return "other"
	end

	local entries = {}
	for _, s in ipairs(CFG.SCRIPTS) do
		if type(s.places) ~= "table" then s.places = {} end
		entries[#entries + 1] = s
	end
	if CFG.DEMO then entries[#entries + 1] = { demo = true, places = {} } end
	local RANK = { this = 1, uni = 2, other = 3 }
	local TAG_COL = { this = C.GOOD, uni = C.LILAC, other = C.MUTED }

	for idx, s in ipairs(entries) do
		local c = { s = s, state = stateOf(s), place = s.places[1] }
		if c.place == 0 then c.place = nil end
		if s.universe then c.universe = s.universe elseif c.state == "this" then c.universe = game.GameId end
		-- a script whose link is not filled in yet is shown as "Soon" and never started
		c.soon = not s.demo and not s.builtin and (type(s.url) ~= "string" or s.url == "" or s.url:find("FILL", 1, true) ~= nil)
		function c.name() return s.demo and T("demo_name") or s.name end

		local cell = new("Frame", { Name = "Card", BackgroundTransparency = 1, LayoutOrder = RANK[c.state] * 100 + idx, Parent = list })
		local f, fStroke = card({ Size = UDim2.fromScale(1, 1), Parent = cell }, 14)
		hoverGlow(f, fStroke)
		f.MouseEnter:Connect(function() tween(f, 0.25, { Position = UDim2.fromOffset(0, -3) }) end)
		f.MouseLeave:Connect(function() tween(f, 0.3, { Position = UDim2.new() }) end)

		local glyph = s.builtin and "✦" or "◆"
		local banner = new("Frame", {
			Size = UDim2.new(1, -16, 0, 72), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = C.WHITE, ClipsDescendants = true, Parent = f,
		}, { corner(10), gradient(35) })
		if not s.builtin then
			label({ Size = UDim2.fromScale(1, 1), Text = glyph, TextSize = 28, Font = F_BOLD, TextColor3 = C.WHITE, TextTransparency = 0.25, TextXAlignment = CENTER, Parent = banner })
		end
		local bannerImg = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, Parent = banner }, { corner(10) })
		local bShade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.BG0, Parent = banner }, { corner(10) })
		new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.85, 0.25), Parent = bShade })
		if s.builtin then moonArt(banner, 46) end -- the built-in script has its own picture
		local tag = chip(banner)
		tag.frame.Position = UDim2.fromOffset(8, 8)

		local tileF = new("Frame", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(10, 94), BackgroundColor3 = C.WHITE, Parent = f }, { corner(10), gradient(60) })
		if s.builtin then
			logo(tileF, 40)
		else
			label({ Size = UDim2.fromScale(1, 1), Text = glyph, TextSize = 17, Font = F_BOLD, TextColor3 = C.WHITE, TextXAlignment = CENTER, Parent = tileF })
		end
		local img = new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = tileF }, { corner(10) })
		function c.setArt()
			if c.universe and c.universe ~= 0 then
				img.Image = "rbxthumb://type=GameIcon&id=" .. num(c.universe) .. "&w=150&h=150"
				bannerImg.Image = "rbxthumb://type=GameThumbnail&id=" .. num(c.universe) .. "&w=768&h=432"
				if not c.artAsked then
					c.artAsked = true
					ensureImage(img, iconApi(c.universe), "nyxel_icon_" .. num(c.universe) .. ".png")
					ensureImage(bannerImg, thumbApi(c.universe), "nyxel_thumb_" .. num(c.universe) .. ".png")
				end
			elseif c.place then
				img.Image = "rbxthumb://type=Asset&id=" .. num(c.place) .. "&w=150&h=150"
			end
		end
		c.setArt()

		local nameL = label({ Size = UDim2.new(1, -160, 0, 18), Position = UDim2.fromOffset(60, 95), Font = F_BOLD, TextSize = 14, Parent = f })
		local liveL = label({ Size = UDim2.new(1, -160, 0, 16), Position = UDim2.fromOffset(60, 116), TextSize = 11, TextColor3 = C.MUTED, Parent = f })
		local action = Btn({
			Name = "Action", Size = UDim2.fromOffset(84, 32), Position = UDim2.new(1, -94, 0, 98), TextSize = 12,
			style = (c.state == "other" or c.soon) and "ghost" or "primary", Parent = f,
		})

		function c.refresh()
			nameL.Text = c.name()
			tag:Set(T("tag_" .. c.state), TAG_COL[c.state], c.state == "this")
			tag.frame.BackgroundColor3 = C.BG0
			tag.frame.BackgroundTransparency = 0.25
			local info = c.universe and Live.info[c.universe]
			if info then
				liveL.Text = string.format(T("playing"), fmtCount(info.playing))
			elseif s.builtin then
				liveL.Text = CFG.NAME .. " " .. CFG.VERSION
			else
				liveL.Text = ""
			end
			if c.soon then
				action:SetText(T("soon"))
				action:SetEnabled(false)
			elseif c.state == "other" then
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
			if c.soon then return end
			if c.state == "other" then
				notify(string.format(T("joining"), c.name()))
				pcall(function() if writefile then writefile(CFG.PICK_SAVE, c.s.name) end end)
				pcall(function()
					local queue = queue_on_teleport or (syn and syn.queue_on_teleport) or queueonteleport
					if queue then queue('loadstring(game:HttpGet("' .. CFG.SELF_URL .. '"))()') end
				end)
				pcall(function() game:GetService("TeleportService"):Teleport(c.place, LP) end)
			else
				hub.run(c)
				hub.show("home")
			end
		end)

		c.cell, c.frame = cell, f
		hub.cards[#hub.cards + 1] = c
	end

	local function applyFilter()
		local q = string.lower(searchBox.Text)
		local shown = 0
		for _, c in ipairs(hub.cards) do
			local ok = (hub.filter == "all" or c.state == hub.filter)
				and (q == "" or string.find(string.lower(c.name()), q, 1, true) ~= nil)
			c.cell.Visible = ok
			if ok then shown = shown + 1 end
		end
		none.Visible = shown == 0
	end
	searchBox:GetPropertyChangedSignal("Text"):Connect(applyFilter)

	local function renderPills()
		for id, p in pairs(pillOf) do
			local on = hub.filter == id
			tween(p.fill, 0.2, { BackgroundTransparency = on and 0 or 1 })
			tween(p.btn, 0.2, { TextColor3 = on and C.WHITE or C.MUTED })
		end
	end
	for i, def in ipairs(FILTERS) do
		local id, key = def[1], def[2]
		local holder = new("Frame", { Size = UDim2.fromOffset(60, 28), BackgroundColor3 = C.PANEL, BackgroundTransparency = 0.3, LayoutOrder = i, Parent = pills }, { round() })
		stroke(C.LINE, 0.2).Parent = holder
		local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = C.WHITE, BackgroundTransparency = 1, Parent = holder }, { round(), gradient(15, GRAD_BTN) })
		local b = new("TextButton", {
			Name = "filter_" .. id, Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false, Text = "",
			Font = F_MED, TextSize = 12, TextColor3 = C.MUTED, Parent = holder,
		})
		pillOf[id] = { fill = fill, btn = b }
		i18n(function()
			b.Text = T(key)
			holder.Size = UDim2.fromOffset(textWidth(T(key), 12, F_MED) + 28, 28)
		end)
		b.MouseEnter:Connect(function() sfx("hover") end)
		b.MouseButton1Click:Connect(function()
			sfx("click")
			hub.filter = id
			renderPills()
			applyFilter()
		end)
	end
	renderPills()

	-- cards rise one after the other each time the page opens
	hub.anim.scripts = function()
		local n = 0
		for _, c in ipairs(hub.cards) do
			if c.cell.Visible then
				n = n + 1
				c.frame.Position = UDim2.fromOffset(0, 30)
				tween(c.frame, 0.5, { Position = UDim2.new() }, ES.Quint, ED.Out, n * 0.06)
			end
		end
	end

	function hub.run(c)
		if hub.loaded[c] or c.soon then return end
		hub.loaded[c] = true
		hub.setStatus("loading")
		c.refresh()
		task.spawn(function()
			local ok, err = pcall(function()
				if c.s.demo then
					hub.api:Section(c.name())
					demoScript(hub.api)
				elseif c.s.builtin == "universal" then
					universalScript(hub.api, hub)
				else
					if not loadstring then error("loadstring not supported by this executor") end
					local src, e = fetch(c.s.url)
					if not src then error(e) end
					local fn, ce = loadstring(src)
					if not fn then error(ce) end
					hub.api:Section(c.name())
					fn()
				end
			end)
			if not hub.alive then return end
			if ok then
				hub.setStatus("loaded", c.name())
				notify(string.format(T("n_loaded"), c.name()), "good")
				if c.s.ownWindow and hub.setShown then hub.setShown(false) end
			else
				hub.loaded[c] = nil
				hub.setStatus("error")
				notify(string.format(T("n_error"), c.name()), "bad")
				warn("[NYXEL] " .. tostring(err))
			end
			c.refresh()
		end)
	end

	-- live data: resolve each game, switch to its real pictures, then fetch names and player counts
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
				if c.universe and c.frame.Parent then c.setArt() end
			end
		end
		if hub.alive then hub.refreshLive() end
	end)
end

-- ================= Hub: account page =================
local function hubAccount(hub)
	local page = hub.addPage("account")
	local key = hub.key
	local parts = {}

	local prof = card({ Size = UDim2.new(1, -9, 0, 100), Parent = page }, 14)
	parts[#parts + 1] = prof
	halo(prof, UDim2.fromOffset(52, 50), 150, C.ACCENT, 0.03)
	local av = new("ImageLabel", {
		Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(20, 18), BackgroundColor3 = C.BG0,
		Image = "rbxthumb://type=AvatarHeadShot&id=" .. num(LP.UserId) .. "&w=150&h=150", Parent = prof,
	}, { round() })
	glowStroke(av, 0.05, 2)
	ensureImage(av, avatarApi(LP.UserId), "nyxel_avatar.png")
	label({ Size = UDim2.new(1, -250, 0, 24), Position = UDim2.fromOffset(102, 26), Text = LP.DisplayName, Font = F_BOLD, TextSize = 19, Parent = prof })
	label({ Size = UDim2.new(1, -250, 0, 16), Position = UDim2.fromOffset(102, 54), Text = "@" .. LP.Name, TextSize = 12, TextColor3 = C.MUTED, Parent = prof })
	local plan = chip(prof)
	plan.frame.AnchorPoint = Vector2.new(1, 0)
	plan.frame.Position = UDim2.new(1, -18, 0, 18)
	local pfx0 = CFG.PREMIUM_PREFIX or ""
	local premKey = CFG.KEY_SYSTEM and pfx0 ~= "" and type(key) == "string" and key:sub(1, #pfx0) == pfx0
	i18n(function()
		if premKey then plan:Set(T("premium_key"), C.GOOD, true)
		else plan:Set(T(CFG.KEY_SYSTEM and "free_key" or "free_access"), C.CYAN, true) end
	end)

	local y = 112
	local buttons = {}
	if CFG.KEY_SYSTEM and key then
		local kc = card({ Size = UDim2.new(1, -9, 0, 170), Position = UDim2.fromOffset(0, y), Parent = page }, 14)
		parts[#parts + 1] = kc
		-- round gauge: time left on the key
		local gauge = ring(kc, UDim2.fromOffset(22, 22), 126, 7)
		local gV = label({ Size = UDim2.fromOffset(126, 22), Position = UDim2.fromOffset(22, 66), Font = F_BOLD, TextSize = 16, TextXAlignment = CENTER, Parent = kc })
		local gS = label({ Size = UDim2.fromOffset(126, 14), Position = UDim2.fromOffset(22, 90), TextSize = 10, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = kc })

		local function line(ly, labelKey)
			local l = label({ Size = UDim2.new(1, -290, 0, 12), Position = UDim2.fromOffset(176, ly), TextSize = 9, Font = F_BOLD, TextColor3 = C.MUTED, Parent = kc })
			i18n(function() l.Text = T(labelKey) end)
			return label({ Size = UDim2.new(1, -290, 0, 20), Position = UDim2.fromOffset(176, ly + 15), Font = F_MED, TextSize = 14, Parent = kc })
		end
		local keyV = line(22, "acc_key")
		keyV.Text = (#key > 12) and (key:sub(1, 6) .. "••••" .. key:sub(-4)) or key
		local copyB = Btn({ Name = "CopyKey", Size = UDim2.fromOffset(78, 30), Position = UDim2.new(1, -96, 0, 26), TextSize = 11, style = "ghost", radius = 8, Parent = kc })
		i18n(function() copyB:SetText(T("copy")) end)
		copyB:OnClick(function() if fClipboard then fClipboard(key); notify(T("key_copied"), "good") end end)
		local timeV = line(70, "acc_time")
		line(118, "acc_system").Text = "Platoboost"

		hub.tickFns[#hub.tickFns + 1] = function(left, frac)
			local txt = fmtLeft(left)
			timeV.Text = txt
			timeV.TextColor3 = left > 0 and C.TEXT or C.BAD
			gV.Text = txt
			gV.TextColor3 = left > 0 and C.TEXT or C.BAD
			gS.Text = (left == math.huge or left <= 0) and "" or T("left")
			gauge:Set(frac)
		end
		y = y + 182
		buttons[#buttons + 1] = { name = "ChangeKey", style = "ghost", text = function() return T("change_key") end, click = function()
			clearSaved()
			hub.teardown()
			showKey()
		end }
	else
		local ac = card({ Size = UDim2.new(1, -9, 0, 56), Position = UDim2.fromOffset(0, y), Parent = page }, 14)
		parts[#parts + 1] = ac
		local l = label({ Size = UDim2.new(0.5, -18, 1, 0), Position = UDim2.fromOffset(18, 0), TextColor3 = C.MUTED, Parent = ac })
		local v = label({ Size = UDim2.new(0.5, -18, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), Font = F_BOLD, TextColor3 = C.GOOD, TextXAlignment = RIGHT, Parent = ac })
		i18n(function() l.Text = T("acc_access"); v.Text = T("free") end)
		y = y + 68
	end

	-- community links: the link is copied, the player opens it in a browser
	for _, lk in ipairs({ { "Discord", CFG.DISCORD }, { "YouTube", CFG.YOUTUBE } }) do
		if lk[2] ~= "" then
			buttons[#buttons + 1] = { name = lk[1], style = "outline", text = function() return lk[1] end, click = function()
				if fClipboard then fClipboard(lk[2]); notify(string.format(T("link_copied"), lk[1]), "good") end
			end }
		end
	end
	local n, gap = #buttons, 10
	for i, def in ipairs(buttons) do
		local wOff = -(9 + gap * (n - 1)) / n
		local b = Btn({
			Name = def.name, Size = UDim2.new(1 / n, wOff, 0, 40), Position = UDim2.new((i - 1) / n, (i - 1) * (wOff + gap), 0, y),
			style = def.style, Parent = page,
		})
		i18n(function() b:SetText(def.text()) end)
		b:OnClick(def.click)
		parts[#parts + 1] = b.frame
	end
	hub.stagger.account = parts
end

-- ================= Hub: settings page =================
local function hubSettings(hub)
	local page = hub.addPage("settings")
	local parts = {}
	local function setting(y, titleKey, subKey)
		local f, st = card({ Size = UDim2.new(1, -9, 0, 62), Position = UDim2.fromOffset(0, y), Parent = page }, 14)
		hoverGlow(f, st)
		local t = label({ Size = UDim2.new(0.6, -18, 0, 18), Position = UDim2.fromOffset(18, 13), Font = F_BOLD, TextSize = 14, Parent = f })
		local s = label({ Size = UDim2.new(0.6, -18, 0, 14), Position = UDim2.fromOffset(18, 34), TextSize = 11, TextColor3 = C.MUTED, Parent = f })
		i18n(function() t.Text = T(titleKey); s.Text = T(subKey) end)
		parts[#parts + 1] = f
		return f
	end

	-- language: segmented control
	local langF = setting(0, "set_lang", "set_lang_sub")
	local seg = new("Frame", { Size = UDim2.fromOffset(116, 32), Position = UDim2.new(1, -134, 0.5, -16), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.2, Parent = langF }, { corner(9) })
	local pill = new("Frame", { Size = UDim2.fromOffset(54, 26), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.WHITE, Parent = seg }, { corner(7), gradient(15, GRAD_BTN) })
	local segBtns = {}
	for i, code in ipairs({ "en", "fr" }) do
		local b = new("TextButton", {
			Name = "lang_" .. code, Size = UDim2.fromOffset(54, 26), Position = UDim2.fromOffset(3 + (i - 1) * 56, 3),
			BackgroundTransparency = 1, AutoButtonColor = false, Text = string.upper(code), Font = F_BOLD, TextSize = 11,
			TextColor3 = C.MUTED, Parent = seg,
		})
		segBtns[code] = b
		b.MouseButton1Click:Connect(function()
			if LANG ~= code then sfx("click"); setLang(code) end
		end)
	end
	i18n(function()
		tween(pill, 0.3, { Position = UDim2.fromOffset(LANG == "fr" and 59 or 3, 3) }, ES.Back)
		for code, b in pairs(segBtns) do b.TextColor3 = (code == LANG) and C.WHITE or C.MUTED end
	end)

	-- interface sounds
	local sfxF = setting(72, "set_sfx", "set_sfx_sub")
	local sw = switch(sfxF, UDim2.new(1, -60, 0.5, -12), SFX_ON)
	local swHit = new("TextButton", { Name = "Sounds", Size = UDim2.fromOffset(62, 40), Position = UDim2.new(1, -70, 0.5, -20), BackgroundTransparency = 1, Text = "", Parent = sfxF })
	swHit.MouseButton1Click:Connect(function()
		SFX_ON = not SFX_ON
		sw.state = SFX_ON
		sw:Render(0.22)
		if writefile then pcall(writefile, CFG.SFX_SAVE, SFX_ON and "1" or "0") end
		sfx("on")
	end)

	-- toggle key
	local bindF = setting(144, "set_bind", "set_bind_sub")
	local bindB = Btn({ Name = "Bind", Size = UDim2.fromOffset(116, 32), Position = UDim2.new(1, -134, 0.5, -16), TextSize = 12, style = "ghost", radius = 9, Parent = bindF })
	i18n(function() bindB:SetText(hub.listening and T("press_key") or BIND.Name) end)
	bindB:OnClick(function()
		hub.listening = true
		bindB:SetText(T("press_key"))
	end)

	local unloadB = Btn({ Name = "Unload", Size = UDim2.new(1, -9, 0, 42), Position = UDim2.fromOffset(0, 220), style = "danger", Parent = page })
	i18n(function() unloadB:SetText(T("unload")) end)
	unloadB:OnClick(function() if genv.__NYXEL_UNLOAD then genv.__NYXEL_UNLOAD() end end)
	parts[#parts + 1] = unloadB.frame

	label({
		Size = UDim2.new(1, -9, 0, 14), Position = UDim2.fromOffset(0, 274), Text = CFG.NAME .. " " .. CFG.VERSION .. "  ·  discord.gg/qjVAc8Ms6n",
		TextSize = 10, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = page,
	})
	hub.stagger.settings = parts
end

-- ================= Hub =================
local function openHub(key, keyAt)
	Backdrop.hide()
	local m = mark()
	local W, HH, SB = 860, 520, 208
	local win = window(W, HH)
	local body = win.body
	local hub = {
		win = win, body = body, W = W, H = HH, SB = SB, key = key, keyAt = keyAt, alive = true, shown = true,
		pages = {}, nav = {}, cards = {}, loaded = {}, liveFns = {}, tickFns = {}, cleanups = {}, anim = {}, stagger = {},
		order = 100, listening = false, filter = "all",
	}
	function hub.getScale() return win.scale.Scale end

	-- content area
	local content = new("Frame", { Name = "Content", Size = UDim2.new(1, -SB, 1, 0), Position = UDim2.fromOffset(SB, 0), BackgroundTransparency = 1, Parent = body })
	local title = label({ Size = UDim2.new(1, -240, 0, 28), Position = UDim2.fromOffset(24, 20), Font = F_BOLD, TextSize = 23, Parent = content })
	local subtitle = label({ Size = UDim2.new(1, -240, 0, 14), Position = UDim2.fromOffset(24, 50), TextSize = 11, TextColor3 = C.MUTED, Parent = content })
	draggable(dragHandle(content, UDim2.new(1, 0, 0, 72)), win.root) -- drag zone, under the buttons created after it

	local minB = Btn({ Name = "Minimize", Size = UDim2.fromOffset(32, 32), Position = UDim2.new(1, -56, 0, 22), Text = "–", TextSize = 16, style = "ghost", radius = 9, Parent = content })
	local badge = chip(content)
	badge.frame.AnchorPoint = Vector2.new(1, 0)
	badge.frame.Position = UDim2.new(1, -98, 0, 27)

	local holder = new("Frame", {
		Name = "Pages", Size = UDim2.new(1, -39, 1, -98), Position = UDim2.fromOffset(24, 82), BackgroundTransparency = 1,
		ClipsDescendants = true, Parent = content,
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
		local first = hub.current == nil
		hub.current = id
		for pid, p in pairs(hub.pages) do p.Visible = (pid == id) end
		-- the page rises, its blocks follow one by one
		local pg = hub.pages[id]
		pg.Position = UDim2.fromOffset(0, 26)
		tween(pg, 0.45, { Position = UDim2.new() })
		local parts = hub.stagger[id]
		if parts then
			for i, f in ipairs(parts) do
				local target = hub.targets[f]
				if not target then target = f.Position; hub.targets[f] = target end
				f.Position = UDim2.new(target.X.Scale, target.X.Offset, target.Y.Scale, target.Y.Offset + 24)
				tween(f, 0.5, { Position = target }, ES.Quint, ED.Out, (i - 1) * 0.06)
			end
		end
		if hub.anim[id] then pcall(hub.anim[id]) end
		-- title slides in
		retitle()
		title.Position = UDim2.fromOffset(40, 20)
		title.TextTransparency = 1
		tween(title, 0.4, { Position = UDim2.fromOffset(24, 20), TextTransparency = 0 })
		subtitle.TextTransparency = 1
		tween(subtitle, 0.5, { TextTransparency = 0 }, ES.Quad, ED.Out, 0.08)
		-- sidebar
		for nid, n in pairs(hub.nav) do
			local on = nid == id
			tween(n.ic, 0.25, { TextColor3 = on and C.CYAN or C.MUTED })
			tween(n.tx, 0.25, { TextColor3 = on and C.WHITE or C.MUTED })
			if on then tween(n.item, 0.2, { BackgroundTransparency = 1 }) end
		end
		if hub.nav[id] and hub.pill then
			tween(hub.pill, 0.45, { Position = UDim2.fromOffset(14, hub.nav[id].y) }, ES.Back)
		end
		if not first then sfx("nav") end
	end
	hub.targets = {}

	-- floating bubble shown while the hub is minimised
	local bubble = new("Frame", {
		Name = "Bubble", Size = UDim2.fromOffset(56, 56), Position = UDim2.new(0, 22, 0.5, -28), BackgroundColor3 = C.BG,
		Visible = false, ZIndex = 5, Parent = gui,
	}, { corner(18) })
	local bubbleScale = new("UIScale", { Parent = bubble })
	loopTween(glowStroke(bubble, 0.05, 1.6), 1.6, { Transparency = 0.6 })
	logo(bubble, 44, UDim2.fromOffset(6, 6))
	local bubbleHit = new("TextButton", { Name = "BubbleHit", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = bubble })
	local bubbleDrag = draggable(bubbleHit, bubble)

	local function setShown(v)
		if hub.shown == v then return end
		hub.shown = v
		if v then
			bubble.Visible = false
			win.root.Visible = true
			win.scale.Scale = fit(W, HH) * 0.88
			tween(win.scale, 0.45, { Scale = fit(W, HH) }, ES.Back)
			sfx("open")
		else
			sfx("nav")
			tween(win.scale, 0.16, { Scale = fit(W, HH) * 0.9 }, ES.Quad, ED.In)
			task.delay(0.16, function()
				if hub.shown or not hub.alive then return end
				win.root.Visible = false
				bubble.Visible = true
				bubbleScale.Scale = 0.4
				tween(bubbleScale, 0.4, { Scale = 1 }, ES.Back)
			end)
		end
	end
	hub.setShown = setShown
	minB:OnClick(function() setShown(false) end)
	bubbleHit.MouseButton1Click:Connect(function() if not bubbleDrag.moved then setShown(true) end end)

	function hub.teardown()
		if not hub.alive then return end
		hub.alive = false
		if activeHub == hub then activeHub = nil end
		for i = 1, #hub.cleanups do pcall(hub.cleanups[i]) end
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
			sfx("on")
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
	chime("welcome")
	task.delay(0.3, function()
		if hub.alive then burst(win.root, UDim2.fromScale(0.5, 0.5), 26) end
	end)

	-- the player picks the game in Scripts. A game picked with Join from another game starts by itself here.
	local picked = nil
	pcall(function()
		if isfile and readfile and isfile(CFG.PICK_SAVE) then
			picked = readfile(CFG.PICK_SAVE)
			if delfile then delfile(CFG.PICK_SAVE) elseif writefile then writefile(CFG.PICK_SAVE, "") end
		end
	end)
	local mine, universal = nil, nil
	for _, c in ipairs(hub.cards) do
		if c.state == "this" and not c.soon and not mine then mine = c end
		if c.s.builtin == "universal" and not universal then universal = c end
	end
	if universal and hub.offer and not mine then
		hub.offerCard = universal
		hub.offer.Visible = true
	end
	if mine and picked == mine.s.name and hub.run then
		hub.run(mine)
	else
		task.delay(0.9, function()
			if hub.alive and hub.show then hub.show("scripts") end
		end)
	end
	return hub
end

-- ================= Key screen =================
showKey = function(prefill, startKey)
	Backdrop.show()
	local m = mark()
	local W, HH = 780, 460
	local win = window(W, HH)
	local body = win.body
	draggable(dragHandle(body, UDim2.new(1, 0, 0, 56)), win.root)

	-- ---------- left: moon, name, the three steps ----------
	local AW = 290
	local art = new("Frame", {
		Name = "Art", Size = UDim2.fromOffset(AW, HH - 20), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.WHITE,
		BackgroundTransparency = 0.5, Parent = body,
	}, { corner(14), gradient(155, ColorSequence.new(C.ACCENT, C.BG0)) })
	local artStroke = stroke(C.LILAC, 0.7)
	new("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0, 0.8), Parent = artStroke })
	artStroke.Parent = art
	local moonAt = UDim2.fromOffset(AW / 2, 98)
	halo(art, moonAt, 230, C.CYAN, 0.02)
	pulseRings(art, moonAt, 86, C.CYAN)
	local moon = logo(art, 86, moonAt, MID)
	glowStroke(moon, 0.25, 1.5)
	loopTween(moon, 2.8, { Position = UDim2.fromOffset(AW / 2, 92) })
	local mark1 = wordmark(art, UDim2.fromOffset(AW / 2, 160), 24, 27)
	mark1:Reveal(0.15)
	local tagline = label({ Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 196), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = CENTER, Parent = art })

	local steps = {}
	for i = 1, 3 do
		local y = 238 + (i - 1) * 62
		if i < 3 then
			local rail = new("Frame", { Size = UDim2.fromOffset(2, 34), Position = UDim2.fromOffset(36, y + 28), BackgroundColor3 = C.LINE, Parent = art }, { round() })
			steps[i] = { railFill = new("Frame", { Size = UDim2.fromScale(1, 0), BackgroundColor3 = C.CYAN, Parent = rail }, { round() }) }
		else
			steps[i] = {}
		end
		local dotF = new("Frame", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(24, y), BackgroundColor3 = C.PANEL, Parent = art }, { round() })
		local st = stroke(C.LINE)
		st.Parent = dotF
		local numL = label({ Size = UDim2.fromScale(1, 1), Text = tostring(i), TextSize = 11, Font = F_BOLD, TextXAlignment = CENTER, TextColor3 = C.MUTED, Parent = dotF })
		local txt = label({ Size = UDim2.fromOffset(AW - 78, 16), Position = UDim2.fromOffset(62, y - 2), TextSize = 13, Font = F_BOLD, TextColor3 = C.MUTED, Parent = art })
		local desc = label({ Size = UDim2.fromOffset(AW - 78, 14), Position = UDim2.fromOffset(62, y + 15), TextSize = 10, TextColor3 = C.MUTED, Parent = art })
		i18n(function() txt.Text = T("step" .. i); desc.Text = T("step" .. i .. "_d") end)
		local s = steps[i]
		s.dot, s.st, s.num, s.txt, s.n = dotF, st, numL, txt, i
	end
	local stepNow = 0
	local function setStep(n)
		if n == stepNow then return end
		stepNow = n
		for i, s in ipairs(steps) do
			local done, active = i < n, i == n
			tween(s.dot, 0.3, { BackgroundColor3 = active and C.ACCENT or (done and C.CYAN or C.PANEL) })
			tween(s.dot, 0.3, { Size = UDim2.fromOffset(active and 30 or 26, active and 30 or 26), Position = UDim2.fromOffset(active and 22 or 24, 238 + (i - 1) * 62 - (active and 2 or 0)) }, ES.Back)
			s.st.Transparency = (active or done) and 1 or 0
			s.num.Text = done and "✓" or tostring(i)
			s.num.TextColor3 = active and C.WHITE or (done and C.BG0 or C.MUTED)
			tween(s.txt, 0.3, { TextColor3 = (active or done) and C.TEXT or C.MUTED })
			if s.railFill then tween(s.railFill, 0.4, { Size = UDim2.fromScale(1, done and 1 or 0) }) end
		end
	end

	-- ---------- right: the form ----------
	local X, FW = AW + 46, W - AW - 76
	local closeB = Btn({ Name = "Close", Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(W - 54, 20), Text = "×", TextSize = 17, style = "ghost", radius = 9, Parent = body })
	local seg = new("Frame", { Size = UDim2.fromOffset(92, 32), Position = UDim2.fromOffset(W - 154, 20), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.2, Parent = body }, { corner(9) })
	stroke(C.LINE, 0.2).Parent = seg
	local segPill = new("Frame", { Size = UDim2.fromOffset(42, 26), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.WHITE, Parent = seg }, { corner(7), gradient(15, GRAD_BTN) })
	local segBtns = {}
	for i, code in ipairs({ "en", "fr" }) do
		local b = new("TextButton", {
			Name = "lang_" .. code, Size = UDim2.fromOffset(42, 26), Position = UDim2.fromOffset(3 + (i - 1) * 44, 3),
			BackgroundTransparency = 1, AutoButtonColor = false, Text = string.upper(code), Font = F_BOLD, TextSize = 11,
			TextColor3 = C.MUTED, Parent = seg,
		})
		segBtns[code] = b
		b.MouseButton1Click:Connect(function()
			if LANG ~= code then sfx("click"); setLang(code) end
		end)
	end

	local title = label({ Size = UDim2.fromOffset(FW, 32), Position = UDim2.fromOffset(X, 66), Font = F_BOLD, TextSize = 27, TextColor3 = C.WHITE, Parent = body })
	gradient(0, ColorSequence.new(C.WHITE, C.LILAC)).Parent = title
	local sub = label({ Size = UDim2.fromOffset(FW, 16), Position = UDim2.fromOffset(X, 102), TextSize = 12, TextColor3 = C.MUTED, Parent = body })
	local kl = label({ Size = UDim2.fromOffset(FW, 12), Position = UDim2.fromOffset(X, 140), TextSize = 9, Font = F_BOLD, TextColor3 = C.MUTED, Parent = body })

	local boxF, boxStroke = card({ Size = UDim2.fromOffset(FW, 48), Position = UDim2.fromOffset(X, 158), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.3 }, 12)
	boxF.Parent = body
	label({ Size = UDim2.fromOffset(20, 48), Position = UDim2.fromOffset(14, 0), Text = "◆", TextSize = 12, Font = F_BOLD, TextColor3 = C.CYAN, TextXAlignment = CENTER, Parent = boxF })
	local box = new("TextBox", {
		Name = "KeyBox", Size = UDim2.new(1, -56, 1, 0), Position = UDim2.fromOffset(42, 0), BackgroundTransparency = 1,
		Text = prefill or "", TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED, ClearTextOnFocus = false, Font = F_MED,
		TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClipsDescendants = true, Parent = boxF,
	})
	box.Focused:Connect(function() tween(boxStroke, 0.2, { Color = C.CYAN, Transparency = 0.15 }) end)

	-- loading line under the field
	local loadTrack = new("Frame", { Size = UDim2.fromOffset(FW - 24, 2), Position = UDim2.fromOffset(X + 12, 209), BackgroundTransparency = 1, ClipsDescendants = true, Parent = body })
	local loadSeg = new("Frame", { Size = UDim2.new(0.35, 0, 1, 0), Position = UDim2.fromScale(-0.4, 0), BackgroundColor3 = C.WHITE, Visible = false, Parent = loadTrack }, { round(), gradient(0) })

	local bw = (FW - 10) / 2
	local getB = Btn({ Name = "GetKey", Size = UDim2.fromOffset(bw, 44), Position = UDim2.fromOffset(X, 220), radius = 12, TextSize = 14, Parent = body })
	local goB = Btn({ Name = "Validate", Size = UDim2.fromOffset(bw, 44), Position = UDim2.fromOffset(X + bw + 10, 220), radius = 12, TextSize = 14, style = "outline", Parent = body })

	local info = card({ Size = UDim2.fromOffset(FW, 42), Position = UDim2.fromOffset(X, 276), BackgroundColor3 = C.BG0, BackgroundTransparency = 0.4 }, 12)
	info.Parent = body
	local infoIcon = label({ Size = UDim2.fromOffset(20, 42), Position = UDim2.fromOffset(14, 0), Text = "ⓘ", TextSize = 14, Font = F_BOLD, TextColor3 = C.CYAN, Parent = info })
	local infoText = label({
		Size = UDim2.new(1, -54, 1, 0), Position = UDim2.fromOffset(40, 0), TextSize = 11, TextColor3 = C.MUTED,
		TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = info,
	})

	-- premium teaser: copies the Discord invite (premium keys are given there)
	local hasDiscord = CFG.DISCORD ~= ""
	local prem, premStroke = card({ Size = UDim2.fromOffset(FW, 58), Position = UDim2.fromOffset(X, 330), BackgroundColor3 = C.ACCENT, BackgroundTransparency = 0.8, Visible = hasDiscord }, 12)
	prem.Parent = body
	label({ Size = UDim2.fromOffset(30, 58), Position = UDim2.fromOffset(12, 0), Text = "💎", TextSize = 18, TextXAlignment = CENTER, Parent = prem })
	local premT = label({ Size = UDim2.new(1, -150, 0, 18), Position = UDim2.fromOffset(48, 11), Font = F_BOLD, TextSize = 13, Parent = prem })
	local premS = label({ Size = UDim2.new(1, -150, 0, 14), Position = UDim2.fromOffset(48, 31), TextSize = 10, TextColor3 = C.MUTED, Parent = prem })
	local premGo = label({ Size = UDim2.fromOffset(90, 58), Position = UDim2.new(1, -104, 0, 0), Text = "Discord  ›", Font = F_BOLD, TextSize = 12, TextColor3 = C.CYAN, TextXAlignment = RIGHT, Parent = prem })
	local premB = new("TextButton", { Name = "PremiumLink", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false, Text = "", Parent = prem })
	premB.MouseEnter:Connect(function()
		sfx("hover")
		tween(prem, 0.2, { BackgroundTransparency = 0.65 })
		tween(premStroke, 0.2, { Color = C.CYAN, Transparency = 0.3 })
		tween(premGo, 0.25, { Position = UDim2.new(1, -98, 0, 0) })
	end)
	premB.MouseLeave:Connect(function()
		tween(prem, 0.25, { BackgroundTransparency = 0.8 })
		tween(premStroke, 0.3, { Color = C.LILAC, Transparency = 0.72 })
		tween(premGo, 0.25, { Position = UDim2.new(1, -104, 0, 0) })
	end)

	local dcB = new("TextButton", {
		Name = "DiscordLink", Size = UDim2.fromOffset(140, 18), Position = UDim2.fromOffset(X, 408), BackgroundTransparency = 1,
		AutoButtonColor = false, Font = F_MED, TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left,
		Text = "discord.gg/qjVAc8Ms6n", Visible = hasDiscord, Parent = body,
	})
	dcB.MouseEnter:Connect(function() tween(dcB, 0.15, { TextColor3 = C.CYAN }) end)
	dcB.MouseLeave:Connect(function() tween(dcB, 0.25, { TextColor3 = C.MUTED }) end)
	local dur = label({ Size = UDim2.fromOffset(200, 18), Position = UDim2.fromOffset(X + FW - 200, 408), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = RIGHT, Parent = body })

	local function shake(f, x, y)
		task.spawn(function()
			for _, dx in ipairs({ -9, 8, -6, 5, -3, 0 }) do
				tween(f, 0.05, { Position = UDim2.fromOffset(x + dx, y) }, ES.Quad)
				task.wait(0.05)
			end
		end)
	end

	local infoKey, infoRaw, infoKind = "hint_start", nil, "info"
	local function say(key, raw, kind)
		local was = infoKind
		infoKey, infoRaw, infoKind = key, raw, kind or "info"
		local col = (infoKind == "bad" and C.BAD) or (infoKind == "good" and C.GOOD) or C.CYAN
		infoIcon.TextColor3 = col
		infoText.TextColor3 = (infoKind == "info") and C.MUTED or col
		infoText.Text = (infoKey and T(infoKey) or "") .. (infoRaw or "")
		if infoKind == "bad" then
			tween(boxStroke, 0.2, { Color = C.BAD, Transparency = 0.2 })
			if was ~= "refresh" then
				sfx("error")
				shake(boxF, X, 158)
			end
		end
	end

	i18n(function()
		tagline.Text = T("tagline")
		title.Text = T("key_title")
		sub.Text = T("key_sub")
		kl.Text = T("key_label")
		box.PlaceholderText = T("key_hint")
		getB:SetText(T("get_key"))
		goB:SetText(T("validate"))
		dur.Text = string.format(T("key_valid"), CFG.KEY_HOURS)
		premT.Text, premS.Text = T("premium"), T("premium_sub")
		tween(segPill, 0.3, { Position = UDim2.fromOffset(LANG == "fr" and 47 or 3, 3) }, ES.Back)
		for code, b in pairs(segBtns) do b.TextColor3 = (code == LANG) and C.WHITE or C.MUTED end
		-- same message in the new language, without replaying the error effects
		local key, raw, kind = infoKey, infoRaw, infoKind
		infoKind = "refresh"
		say(key, raw, kind)
	end)
	setStep((prefill and prefill ~= "") and 3 or 1)

	onMessage = function(msg) say(nil, tostring(msg), "bad") end
	if not fRequest then say("no_request", nil, "bad") end

	local closed = false
	local function close(toHub)
		if closed then return end
		closed = true
		onMessage = function(_) end
		release(m)
		win:Close()
		if not toHub then Backdrop.hide() end
	end

	closeB:OnClick(function() close(false) end)
	dcB.MouseButton1Click:Connect(function()
		sfx("click")
		if fClipboard then fClipboard(CFG.DISCORD); say("discord_copy") else say(nil, CFG.DISCORD) end
	end)
	premB.MouseButton1Click:Connect(function()
		sfx("click")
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
					tween(loadSeg, 0.9, { Position = UDim2.fromScale(1.05, 0) }, ES.Sine, ED.InOut)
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
				tween(boxStroke, 0.2, { Color = C.GOOD, Transparency = 0.1 })
				goB:SetText("✓")
				chime("success")
				burst(win.root, UDim2.fromOffset(10 + AW / 2, 10 + 98), 30)
				burst(win.root, UDim2.fromOffset(X + FW - bw / 2, 242), 16)
				getB:SetEnabled(false)
				goB:SetEnabled(false)
				task.wait(0.95)
				close(true)
				task.wait(0.22)
				openHub(key, at)
			else
				if kind == "invalid" and keyAt then clearSaved() end
				if infoKey == "checking" then say(kind == "invalid" and "invalid" or "net_error", nil, "bad") end
			end
		end)
	end
	goB:OnClick(function() submit(box.Text) end)
	box.FocusLost:Connect(function(enter)
		if infoKind ~= "bad" then tween(boxStroke, 0.3, { Color = C.LILAC, Transparency = 0.72 }) end
		if enter then submit(box.Text) end
	end)

	task.spawn(cacheLink, true) -- warm the link so "Get key" answers instantly
	if startKey then say(startKey, nil, "bad") end
end

-- ================= Splash =================
local function splash()
	Backdrop.show()
	local root = new("Frame", {
		Name = "Splash", AnchorPoint = MID, Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(360, 340),
		BackgroundTransparency = 1, ZIndex = 2, Parent = gui,
	})
	local sc = new("UIScale", { Scale = fit(360, 340) * 0.7, Parent = root })
	tween(sc, 0.7, { Scale = fit(360, 340) }, ES.Back)
	local moonAt = UDim2.fromOffset(180, 118)
	halo(root, moonAt, 330, C.ACCENT, 0.045)
	halo(root, moonAt, 200, C.CYAN, 0.02)
	pulseRings(root, moonAt, 108, C.CYAN)
	local moon = logo(root, 108, moonAt, MID)
	glowStroke(moon, 0.1, 2)
	loopTween(moon, 2.6, { Position = UDim2.fromOffset(180, 111) })
	local name = wordmark(root, UDim2.fromOffset(180, 198), 30, 34)
	name:Reveal(0.2)
	local tagline = label({ Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 242), Text = T("tagline"), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = CENTER, TextTransparency = 1, Parent = root })
	tween(tagline, 0.6, { TextTransparency = 0 }, ES.Quad, ED.Out, 0.7)
	local status = label({ Size = UDim2.new(1, 0, 0, 14), Position = UDim2.fromOffset(0, 282), TextSize = 11, Font = F_MED, TextColor3 = C.TEXT, TextXAlignment = CENTER, Parent = root })
	local bar = progress(root, UDim2.new(0.5, -90, 0, 306), UDim2.fromOffset(180, 4))
	sfx("open")
	local o = {}
	function o:Set(frac, key)
		status.Text = T(key)
		bar:Set(frac, true)
	end
	function o:Close()
		burst(root, moonAt, 16)
		tween(sc, 0.25, { Scale = sc.Scale * 0.8 }, ES.Back, ED.In)
		task.delay(0.25, function() root:Destroy() end)
	end
	return o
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
		task.wait(1.2)
		sp:Set(1, "sp_ready")
		task.wait(0.6)
		sp:Close()
		task.wait(0.28)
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
	task.wait(0.9) -- lets the splash animation be seen even when the servers answer at once
	sp:Set(1, "sp_ready")
	task.wait(0.6)
	sp:Close()
	task.wait(0.28)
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

boot()
