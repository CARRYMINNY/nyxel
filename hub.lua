--[[
	NYXEL hub v1.0
	Language picker -> Platoboost key screen -> hub (Home / Scripts / Account / Settings).
	Obfuscate this file before giving the link to players (it contains the HMAC secret).

	Game scripts plug their features into the Home page through the NYXEL API:

		local N = getgenv().NYXEL
		N:Toggle("Auto farm", false, function(on) ... end)
		N:Slider("Speed", 16, 100, 16, function(v) ... end)
		N:Button("Teleport", function() ... end)
		N:Notify("Hello")
]]

local CFG = {
	NAME      = "Nyxel",
	VERSION   = "v1.0",
	SERVICE   = 38569,
	SECRET    = "f32228e4-0ccc-4d59-b0a2-5a4b09eb1878",
	USE_NONCE = true,
	KEY_HOURS = 24,           -- must match "Key duration" in Platoboost settings
	DISCORD   = "",           -- FILL (optional): discord invite link
	LOGO      = "",           -- FILL (optional): "rbxassetid://ID" of the moon logo; empty = drawn logo
	TOGGLE_KEY = Enum.KeyCode.RightShift,

	SAVE      = "nyxel_key.txt",
	LANG_SAVE = "nyxel_lang.txt",
	BIND_SAVE = "nyxel_bind.txt",

	-- places = {} -> universal (Scripts tab only). Otherwise auto-loads in those games.
	SCRIPTS = {
		{ name = "Bedwars", places = { 0 --[[FILL: PlaceIds]] }, url = "https://FILL/bedwars.lua" },
		-- { name = "Universal ESP", places = {}, url = "https://FILL/esp.lua" },
	},

	-- Sidebar icons: text glyphs by default; put "rbxassetid://ID" to use images instead.
	ICONS = { home = "⌂", scripts = "▦", account = "◉", settings = "⚙" },
}

-- ================= Services =================
local Players      = game:GetService("Players")
local HttpService  = game:GetService("HttpService")
local UIS          = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local LP           = Players.LocalPlayer

local fRequest   = request or http_request or (syn and syn.request) or (http and http.request)
local fClipboard = setclipboard or toclipboard
local fHwid      = gethwid or function() return LP.UserId end
local genv       = (getgenv and getgenv()) or _G
local unpack     = table.unpack or unpack

if not game:IsLoaded() then game.Loaded:Wait() end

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

-- ================= Platoboost =================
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

local host = "https://api.platoboost.com"
do
	local r = http({ Url = host .. "/public/connectivity", Method = "GET" })
	if not r or (r.StatusCode ~= 200 and r.StatusCode ~= 429) then
		host = "https://api.platoboost.net"
	end
end

local identifier = sha256(tostring(fHwid()))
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

local function cacheLink()
	if cachedTime + 600 >= os.time() and cachedLink ~= "" then return true, cachedLink end
	local r = http({
		Url = host .. "/public/start", Method = "POST",
		Body = HttpService:JSONEncode({ service = CFG.SERVICE, identifier = identifier }),
		Headers = { ["Content-Type"] = "application/json" },
	})
	if r and r.StatusCode == 200 then
		local d = decode(r.Body)
		if d and d.success == true then
			cachedLink, cachedTime = d.data.url, os.time()
			return true, cachedLink
		end
		onMessage((d and d.message) or "Failed to get link."); return false
	elseif r and r.StatusCode == 429 then
		onMessage("rate limited, wait 20 seconds and try again."); return false
	end
	onMessage("Failed to get link."); return false
end

local function redeemKey(key)
	local n = nonce()
	local body = { identifier = identifier, key = key }
	if CFG.USE_NONCE then body.nonce = n end
	local r = http({
		Url = host .. "/public/redeem/" .. tostring(CFG.SERVICE), Method = "POST",
		Body = HttpService:JSONEncode(body), Headers = { ["Content-Type"] = "application/json" },
	})
	if not r then onMessage("no response from server."); return false end
	if r.StatusCode == 429 then onMessage("rate limited, wait 20 seconds and try again."); return false end
	if r.StatusCode ~= 200 then onMessage("server error, try again later."); return false end
	local d = decode(r.Body)
	if not d then onMessage("bad server response."); return false end
	if d.success == true then
		if d.data and d.data.valid == true then return checkHash(d.data, n) end
		onMessage("key is invalid."); return false
	end
	if type(d.message) == "string" and d.message:sub(1, 27) == "unique constraint violation" then
		onMessage("you already have an active key, wait for it to expire.")
	else
		onMessage(d.message or "key is invalid.")
	end
	return false
end

local function verifyKey(key)
	if requestSending then onMessage("a request is already being sent, slow down."); return false end
	requestSending = true
	local n = nonce()
	local url = host .. "/public/whitelist/" .. tostring(CFG.SERVICE)
		.. "?identifier=" .. identifier .. "&key=" .. HttpService:UrlEncode(key)
	if CFG.USE_NONCE then url = url .. "&nonce=" .. n end
	local r = http({ Url = url, Method = "GET" })
	requestSending = false

	if not r then onMessage("no response from server."); return false end
	if r.StatusCode == 429 then onMessage("rate limited, wait 20 seconds and try again."); return false end
	if r.StatusCode ~= 200 then onMessage("server error, try again later."); return false end
	local d = decode(r.Body)
	if not d then onMessage("bad server response."); return false end
	if d.success ~= true then onMessage(d.message or "key is invalid."); return false end
	if d.data and d.data.valid == true then return checkHash(d.data, n) end
	if key:sub(1, 4) == "KEY_" then return redeemKey(key) end
	onMessage("key is invalid."); return false
end

-- ================= Strings =================
local STR = {
	en = {
		pick_title   = "Choose your language",
		key_sub      = "Key verification",
		key_label    = "Access key",
		key_hint     = "Paste your key here",
		get_key      = "Get key",
		validate     = "Validate",
		hint_start   = "Click Get key to start.",
		copied       = "Link copied. Complete the steps, then paste the key.",
		link_is      = "Link: ",
		checking     = "Checking...",
		valid        = "Key valid!",
		invalid      = "Invalid key.",
		no_request   = "Your executor does not support HTTP requests.",
		key_valid    = "Key valid %d h",
		discord      = "Discord",
		discord_copy = "Discord link copied.",
		home         = "Home",
		scripts      = "Scripts",
		account      = "Account",
		settings     = "Settings",
		key_badge    = "Key · %s",
		expired      = "expired",
		game_found   = "Game detected",
		loading      = "loading...",
		loaded       = "script loaded",
		no_script    = "no script for this game",
		load_error   = "loading error",
		no_features  = "Features of the loaded script will appear here.",
		this_game    = "This game",
		universal    = "Universal",
		launch       = "Launch",
		launched     = "Launched",
		no_list      = "No scripts available for this game.",
		acc_key      = "Key",
		acc_time     = "Time left",
		acc_system   = "Key system",
		change_key   = "Change key",
		copy_discord = "Copy Discord",
		set_lang     = "Language",
		set_bind     = "Show / hide key",
		press_key    = "Press a key...",
		unload       = "Close the hub",
		bind_footer  = "Key: %s",
		n_loaded     = "%s loaded",
	},
	fr = {
		pick_title   = "Choisis ta langue",
		key_sub      = "Vérification de la clé",
		key_label    = "Clé d'accès",
		key_hint     = "Colle ta clé ici",
		get_key      = "Obtenir la clé",
		validate     = "Valider",
		hint_start   = "Clique sur « Obtenir la clé » pour commencer.",
		copied       = "Lien copié. Termine les étapes, puis colle la clé.",
		link_is      = "Lien : ",
		checking     = "Vérification...",
		valid        = "Clé valide !",
		invalid      = "Clé invalide.",
		no_request   = "Ton executor ne supporte pas les requêtes HTTP.",
		key_valid    = "Clé valable %d h",
		discord      = "Discord",
		discord_copy = "Lien Discord copié.",
		home         = "Accueil",
		scripts      = "Scripts",
		account      = "Compte",
		settings     = "Paramètres",
		key_badge    = "Clé · %s",
		expired      = "expirée",
		game_found   = "Jeu détecté",
		loading      = "chargement...",
		loaded       = "script chargé",
		no_script    = "aucun script pour ce jeu",
		load_error   = "erreur de chargement",
		no_features  = "Les fonctions du script chargé apparaîtront ici.",
		this_game    = "Ce jeu",
		universal    = "Universel",
		launch       = "Lancer",
		launched     = "Lancé",
		no_list      = "Aucun script disponible pour ce jeu.",
		acc_key      = "Clé",
		acc_time     = "Temps restant",
		acc_system   = "Système de clé",
		change_key   = "Changer de clé",
		copy_discord = "Copier le Discord",
		set_lang     = "Langue",
		set_bind     = "Touche afficher / masquer",
		press_key    = "Appuie sur une touche...",
		unload       = "Fermer le hub",
		bind_footer  = "Touche : %s",
		n_loaded     = "%s chargé",
	},
}

local LANG = nil
local function T(k) return STR[LANG or "en"][k] or k end

-- i18n: every piece of translated text registers a refresh function
local i18nFns = {}
local function i18n(fn) table.insert(i18nFns, fn); fn() end
local function setLang(code)
	LANG = code
	if writefile then pcall(writefile, CFG.LANG_SAVE, code) end
	for _, fn in ipairs(i18nFns) do pcall(fn) end
end

if isfile and readfile and isfile(CFG.LANG_SAVE) then
	local saved = readfile(CFG.LANG_SAVE):gsub("%s", "")
	if STR[saved] then LANG = saved end
end

local BIND = CFG.TOGGLE_KEY
if isfile and readfile and isfile(CFG.BIND_SAVE) then
	local ok, kc = pcall(function() return Enum.KeyCode[readfile(CFG.BIND_SAVE):gsub("%s", "")] end)
	if ok and kc then BIND = kc end
end

-- ================= Theme / UI helpers =================
local C = {
	BG     = Color3.fromRGB(15, 13, 36),
	SIDE   = Color3.fromRGB(11, 10, 26),
	PANEL  = Color3.fromRGB(23, 20, 54),
	LINE   = Color3.fromRGB(42, 38, 80),
	TEXT   = Color3.fromRGB(232, 230, 255),
	MUTED  = Color3.fromRGB(139, 134, 184),
	ACCENT = Color3.fromRGB(108, 76, 247),
	CYAN   = Color3.fromRGB(34, 211, 238),
	GOOD   = Color3.fromRGB(74, 222, 128),
	BAD    = Color3.fromRGB(248, 113, 113),
	WHITE  = Color3.new(1, 1, 1),
}

local conns = {}
local function bind(signal, fn) local c = signal:Connect(fn); table.insert(conns, c); return c end

local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn, gui.ZIndexBehavior, gui.IgnoreGuiInset = "NYXEL", false, Enum.ZIndexBehavior.Sibling, true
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

local function corner(r) return new("UICorner", { CornerRadius = (typeof(r) == "UDim") and r or UDim.new(0, r or 8) }) end
local function circle() return corner(UDim.new(1, 0)) end
local function stroke(col) return new("UIStroke", { Color = col or C.LINE, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }) end
local function tween(o, t, props) TweenService:Create(o, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play() end

local function text(props)
	props.BackgroundTransparency = props.BackgroundTransparency or 1
	props.Font = props.Font or Enum.Font.Gotham
	props.TextColor3 = props.TextColor3 or C.TEXT
	props.TextSize = props.TextSize or 13
	props.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	props.TextTruncate = props.TextTruncate or Enum.TextTruncate.AtEnd
	return new("TextLabel", props)
end

-- style: "fill" (violet), "outline" (cyan border), "ghost" (panel), "danger" (red border)
local function button(props, style)
	props.AutoButtonColor = false
	props.Font = props.Font or Enum.Font.GothamMedium
	props.TextSize = props.TextSize or 13
	props.Text = props.Text or ""
	local b = new("TextButton", props, { corner(8) })
	local base, hover, baseT, hoverT
	if style == "outline" then
		b.BackgroundColor3, b.TextColor3 = C.CYAN, C.CYAN
		base, hover, baseT, hoverT = C.CYAN, C.CYAN, 1, 0.88
		stroke(C.CYAN).Parent = b
	elseif style == "danger" then
		b.BackgroundColor3, b.TextColor3 = C.BAD, C.BAD
		base, hover, baseT, hoverT = C.BAD, C.BAD, 1, 0.88
		stroke(C.BAD).Parent = b
	elseif style == "ghost" then
		b.BackgroundColor3, b.TextColor3 = C.PANEL, C.TEXT
		base, hover, baseT, hoverT = C.PANEL, C.LINE, 0, 0
		stroke(C.LINE).Parent = b
	else
		b.BackgroundColor3, b.TextColor3 = C.ACCENT, C.WHITE
		base, hover, baseT, hoverT = C.ACCENT, C.ACCENT:Lerp(C.WHITE, 0.12), 0, 0
	end
	b.BackgroundTransparency = baseT
	b.MouseEnter:Connect(function() tween(b, 0.12, { BackgroundColor3 = hover, BackgroundTransparency = hoverT }) end)
	b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundColor3 = base, BackgroundTransparency = baseT }) end)
	return b
end

-- drag a frame by a handle; returns a state table whose .moved tells a click from a drag
local function draggable(handle, frame)
	local st = { moved = false }
	local dragging, startInput, startPos
	bind(handle.InputBegan, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			dragging, startInput, startPos, st.moved = true, i.Position, frame.Position, false
		end
	end)
	bind(UIS.InputChanged, function(i)
		if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			local d = i.Position - startInput
			if math.abs(d.X) + math.abs(d.Y) > 4 then st.moved = true end
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
		end
	end)
	bind(UIS.InputEnded, function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end)
	return st
end

-- moon + star logo (or the uploaded image if CFG.LOGO is set)
local function logo(parent, size, pos)
	local box = new("Frame", {
		Size = UDim2.fromOffset(size, size), Position = pos or UDim2.new(), BackgroundColor3 = C.PANEL,
		ClipsDescendants = true, Parent = parent,
	}, { corner(8) })
	if CFG.LOGO ~= "" then
		new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = CFG.LOGO, Parent = box }, { corner(8) })
		return box
	end
	local s = math.floor(size * 0.62)
	new("Frame", {
		Size = UDim2.fromOffset(s, s), Position = UDim2.new(0.5, -s / 2 - 2, 0.5, -s / 2), BackgroundColor3 = C.WHITE, Parent = box,
	}, { circle(), new("UIGradient", { Rotation = 60, Color = ColorSequence.new(C.ACCENT, C.CYAN) }) })
	local cut = math.floor(s * 0.78)
	new("Frame", {
		Size = UDim2.fromOffset(cut, cut), Position = UDim2.new(0.5, -cut / 2 + s * 0.24, 0.5, -cut / 2 - s * 0.14),
		BackgroundColor3 = C.PANEL, Parent = box,
	}, { circle() })
	text({
		Size = UDim2.fromOffset(s, s), Position = UDim2.new(0.5, -s / 2 + s * 0.3, 0.5, -s / 2 - s * 0.05),
		Text = "✦", TextSize = math.floor(size * 0.32), TextColor3 = C.WHITE, TextXAlignment = Enum.TextXAlignment.Center,
		Font = Enum.Font.GothamBold, Parent = box,
	})
	return box
end

-- ================= Toasts =================
local toastHolder = new("Frame", {
	Size = UDim2.fromOffset(260, 300), Position = UDim2.new(1, -276, 1, -316), BackgroundTransparency = 1, Parent = gui,
}, { new("UIListLayout", { VerticalAlignment = Enum.VerticalAlignment.Bottom, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }) })

local function notify(msg, kind)
	local col = (kind == "bad" and C.BAD) or (kind == "good" and C.GOOD) or C.CYAN
	local t = new("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundColor3 = C.BG, BackgroundTransparency = 1, Parent = toastHolder }, { corner(8) })
	local st = stroke(C.LINE); st.Transparency = 1; st.Parent = t
	local bar = new("Frame", { Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = col, BackgroundTransparency = 1, Parent = t }, { corner(2) })
	local l = text({ Size = UDim2.new(1, -28, 1, 0), Position = UDim2.fromOffset(20, 0), Text = tostring(msg), TextSize = 12, TextTransparency = 1, Parent = t })
	tween(t, 0.2, { BackgroundTransparency = 0 }); tween(st, 0.2, { Transparency = 0 })
	tween(bar, 0.2, { BackgroundTransparency = 0 }); tween(l, 0.2, { TextTransparency = 0 })
	task.delay(3.5, function()
		if not t.Parent then return end
		tween(t, 0.25, { BackgroundTransparency = 1 }); tween(st, 0.25, { Transparency = 1 })
		tween(bar, 0.25, { BackgroundTransparency = 1 }); tween(l, 0.25, { TextTransparency = 1 })
		task.wait(0.3); t:Destroy()
	end)
end

-- ================= Saved key =================
local function readSaved()
	if not (isfile and readfile and isfile(CFG.SAVE)) then return nil end
	local raw = readfile(CFG.SAVE)
	local key, at = raw:match("^%s*(%S+)%s*(%d*)")
	if not key or key == "" then return nil end
	return key, tonumber(at) or os.time()
end
local function writeSaved(key, at) if writefile then pcall(writefile, CFG.SAVE, key .. "\n" .. tostring(at)) end end
local function clearSaved() if delfile and isfile and isfile(CFG.SAVE) then pcall(delfile, CFG.SAVE) end end

local function fmtLeft(sec)
	if sec <= 0 then return T("expired") end
	local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
	if h > 0 then return string.format("%d h %02d", h, m) end
	return string.format("%d min", m)
end

local showKey -- forward declaration

-- ================= Hub =================
local function openHub(key, keyAt)
	local connStart = #conns + 1 -- everything bound from here is cleaned up on teardown
	local W, H, SB = 540, 340, 52
	local main = new("Frame", {
		Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2),
		BackgroundColor3 = C.BG, ClipsDescendants = true, Parent = gui,
	}, { corner(12), stroke(C.LINE) })

	-- sidebar
	local side = new("Frame", { Size = UDim2.new(0, SB, 1, 0), BackgroundColor3 = C.SIDE, Parent = main })
	new("Frame", { Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0), BackgroundColor3 = C.LINE, Parent = side })
	logo(side, 30, UDim2.fromOffset(11, 12))
	draggable(side, main)

	-- content
	local content = new("Frame", { Size = UDim2.new(1, -SB, 1, 0), Position = UDim2.fromOffset(SB, 0), BackgroundTransparency = 1, Parent = main })
	local header = new("Frame", { Size = UDim2.new(1, -28, 0, 26), Position = UDim2.fromOffset(14, 12), BackgroundTransparency = 1, Parent = content })
	draggable(header, main)
	local title = text({ Size = UDim2.new(0.5, 0, 1, 0), Font = Enum.Font.GothamBold, TextSize = 15, Parent = header })

	local minBtn = button({ Size = UDim2.fromOffset(24, 24), Position = UDim2.new(1, -24, 0.5, -12), Text = "–", TextSize = 16, Parent = header }, "ghost")
	local badge = text({
		Size = UDim2.fromOffset(0, 22), AutomaticSize = Enum.AutomaticSize.X, AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -32, 0.5, 0), BackgroundTransparency = 0, BackgroundColor3 = C.PANEL,
		TextColor3 = C.CYAN, TextSize = 11, TextTruncate = Enum.TextTruncate.None, Parent = header,
	}, nil)
	corner(8).Parent = badge
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = badge })

	local pages = new("Frame", { Size = UDim2.new(1, -28, 1, -78), Position = UDim2.fromOffset(14, 46), BackgroundTransparency = 1, Parent = content })
	local footL = text({ Size = UDim2.new(0.5, 0, 0, 14), Position = UDim2.new(0, 14, 1, -24), TextSize = 11, TextColor3 = C.MUTED, Parent = content })
	text({ Size = UDim2.new(0.5, -14, 0, 14), Position = UDim2.new(0.5, 0, 1, -24), Text = CFG.VERSION, TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Parent = content })
	i18n(function() footL.Text = string.format(T("bind_footer"), BIND.Name) end)

	-- page system
	local pageList, navBtns, current = {}, {}, nil
	local function makePage(id)
		local p = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Parent = pages })
		pageList[id] = p
		return p
	end
	local function showPage(id)
		current = id
		for pid, p in pairs(pageList) do p.Visible = (pid == id) end
		for pid, b in pairs(navBtns) do
			local on = pid == id
			local goal = { BackgroundTransparency = on and 0 or 1 }
			if b:IsA("ImageButton") then goal.ImageColor3 = on and C.WHITE or C.MUTED else goal.TextColor3 = on and C.WHITE or C.MUTED end
			tween(b, 0.15, goal)
		end
		title.Text = T(id)
	end
	i18n(function() if current then title.Text = T(current) end end)

	local order = { "home", "scripts", "account", "settings" }
	for i, id in ipairs(order) do
		local icon = CFG.ICONS[id] or "•"
		local isImg = icon:find("rbxassetid") ~= nil
		local b = new(isImg and "ImageButton" or "TextButton", {
			Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(9, 56 + (i - 1) * 44),
			BackgroundColor3 = C.ACCENT, BackgroundTransparency = 1, AutoButtonColor = false, Parent = side,
		}, { corner(8) })
		if isImg then
			b.Image, b.ImageColor3 = icon, C.MUTED
			new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = b })
		else
			b.Text, b.TextSize, b.Font, b.TextColor3 = icon, 18, Enum.Font.GothamBold, C.MUTED
		end
		navBtns[id] = b
		b.MouseButton1Click:Connect(function() showPage(id) end)
	end

	local function scroller(parent, pos, size)
		local s = new("ScrollingFrame", {
			Size = size or UDim2.fromScale(1, 1), Position = pos or UDim2.new(), BackgroundTransparency = 1,
			ScrollBarThickness = 3, ScrollBarImageColor3 = C.LINE, CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = parent,
		})
		new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, Parent = s })
		new("UIPadding", { PaddingRight = UDim.new(0, 6), Parent = s })
		return s
	end

	local function row(parent, h)
		local r = new("Frame", { Size = UDim2.new(1, 0, 0, h or 36), BackgroundTransparency = 1, Parent = parent })
		new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = C.LINE, Parent = r })
		return r
	end

	-- ---------- Home ----------
	local home = makePage("home")
	local card = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = C.PANEL, Parent = home }, { corner(8) })
	text({ Size = UDim2.fromOffset(28, 46), Position = UDim2.fromOffset(12, 0), Text = "◆", TextSize = 18, TextColor3 = C.ACCENT, Font = Enum.Font.GothamBold, Parent = card })
	local cardSub = text({ Size = UDim2.new(1, -56, 0, 14), Position = UDim2.fromOffset(44, 8), TextSize = 11, TextColor3 = C.MUTED, Parent = card })
	local cardMain = text({ Size = UDim2.new(1, -56, 0, 16), Position = UDim2.fromOffset(44, 23), Font = Enum.Font.GothamMedium, Parent = card })
	i18n(function() cardSub.Text = T("game_found") end)

	local gameName = "Roblox"
	local gameStatus = "no_script"
	local function renderCard() cardMain.Text = gameName .. " · " .. (gameStatus:find("^raw:") and gameStatus:sub(5) or T(gameStatus)) end
	i18n(renderCard)
	task.spawn(function()
		local ok, info = pcall(function() return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId) end)
		if ok and info and info.Name then gameName = info.Name; renderCard() end
	end)

	local feats = scroller(home, UDim2.fromOffset(0, 56), UDim2.new(1, 0, 1, -56))
	local empty = text({ Size = UDim2.new(1, 0, 0, 40), TextColor3 = C.MUTED, TextSize = 12, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = feats })
	i18n(function() empty.Text = T("no_features") end)
	local featOrder = 0
	local function nextOrder() featOrder += 1; empty.Visible = false; return featOrder end

	-- ---------- NYXEL API (used by game scripts) ----------
	local API = {}
	function API:Section(name)
		local l = text({ Size = UDim2.new(1, 0, 0, 22), Text = string.upper(tostring(name)), TextSize = 11, Font = Enum.Font.GothamBold, TextColor3 = C.CYAN, Parent = feats })
		l.LayoutOrder = nextOrder()
	end
	function API:Toggle(name, default, cb)
		local r = row(feats); r.LayoutOrder = nextOrder()
		text({ Size = UDim2.new(1, -44, 1, 0), Text = tostring(name), Parent = r })
		local track = new("Frame", { Size = UDim2.fromOffset(30, 16), Position = UDim2.new(1, -30, 0.5, -8), BackgroundColor3 = C.LINE, Parent = r }, { circle() })
		local knob = new("Frame", { Size = UDim2.fromOffset(12, 12), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = C.MUTED, Parent = track }, { circle() })
		local hit = new("TextButton", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = r })
		local state = default and true or false
		local function render(t)
			tween(track, t, { BackgroundColor3 = state and C.ACCENT or C.LINE })
			tween(knob, t, { Position = UDim2.fromOffset(state and 16 or 2, 2), BackgroundColor3 = state and C.WHITE or C.MUTED })
		end
		render(0)
		local obj = {}
		function obj:Set(v) state = v and true or false; render(0.15); if cb then task.spawn(pcall, cb, state) end end
		function obj:Get() return state end
		hit.MouseButton1Click:Connect(function() obj:Set(not state) end)
		if state and cb then task.spawn(pcall, cb, state) end
		return obj
	end
	function API:Button(name, cb)
		local b = button({ Size = UDim2.new(1, 0, 0, 32), Text = tostring(name), Parent = feats }, "ghost")
		b.LayoutOrder = nextOrder()
		b.MouseButton1Click:Connect(function() if cb then task.spawn(pcall, cb) end end)
		return b
	end
	function API:Slider(name, min, max, default, cb)
		local r = row(feats, 46); r.LayoutOrder = nextOrder()
		text({ Size = UDim2.new(1, -60, 0, 20), Position = UDim2.fromOffset(0, 4), Text = tostring(name), Parent = r })
		local valL = text({ Size = UDim2.fromOffset(60, 20), Position = UDim2.new(1, -60, 0, 4), TextColor3 = C.CYAN, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.new(0, 0, 0, 30), BackgroundColor3 = C.LINE, Parent = r }, { circle() })
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = C.ACCENT, Parent = bar }, { circle() })
		local value = math.clamp(default or min, min, max)
		local function set(v, fire)
			value = math.clamp(math.floor(v + 0.5), min, max)
			fill.Size = UDim2.fromScale((value - min) / math.max(max - min, 1), 1)
			valL.Text = tostring(value)
			if fire and cb then task.spawn(pcall, cb, value) end
		end
		set(value, false)
		local dragging = false
		local function fromX(x) set(min + (max - min) * math.clamp((x - bar.AbsolutePosition.X) / math.max(bar.AbsoluteSize.X, 1), 0, 1), true) end
		bind(bar.InputBegan, function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = true; fromX(i.Position.X) end
		end)
		bind(UIS.InputChanged, function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then fromX(i.Position.X) end
		end)
		bind(UIS.InputEnded, function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
		end)
		return { Set = function(_, v) set(v, true) end, Get = function() return value end }
	end
	function API:Notify(msg, kind) notify(msg, kind) end
	genv.NYXEL = API

	-- ---------- Scripts ----------
	local scriptsPage = makePage("scripts")
	local list = scroller(scriptsPage)
	local loaded = {}
	local launchBtns = {}

	local function runScript(s)
		if loaded[s] then return end
		loaded[s] = true
		gameStatus = "loading"; renderCard()
		task.spawn(function()
			API:Section(s.name)
			local ok, err = pcall(function() loadstring(game:HttpGet(s.url))() end)
			if ok then
				gameStatus = "raw:" .. s.name .. " · " .. T("loaded"); renderCard()
				notify(string.format(T("n_loaded"), s.name), "good")
				if launchBtns[s] then launchBtns[s].Text = T("launched") end
			else
				loaded[s] = nil
				gameStatus = "load_error"; renderCard()
				notify(s.name .. " : " .. T("load_error"), "bad")
				warn("[NYXEL] " .. tostring(err))
			end
		end)
	end

	local auto, count = nil, 0
	for _, s in ipairs(CFG.SCRIPTS) do
		local universal = #s.places == 0
		local match = universal
		for _, id in ipairs(s.places) do
			if id == game.PlaceId or id == game.GameId then match = true end
		end
		if match then
			count += 1
			if not universal and not auto then auto = s end
			local c = new("Frame", { Size = UDim2.new(1, 0, 0, 46), BackgroundColor3 = C.PANEL, Parent = list }, { corner(8) })
			text({ Size = UDim2.new(1, -110, 0, 16), Position = UDim2.fromOffset(12, 8), Text = s.name, Font = Enum.Font.GothamMedium, Parent = c })
			local sub = text({ Size = UDim2.new(1, -110, 0, 14), Position = UDim2.fromOffset(12, 25), TextSize = 11, TextColor3 = C.MUTED, Parent = c })
			local lb = button({ Size = UDim2.fromOffset(80, 28), Position = UDim2.new(1, -90, 0.5, -14), TextSize = 12, Parent = c })
			launchBtns[s] = lb
			i18n(function()
				sub.Text = universal and T("universal") or T("this_game")
				lb.Text = loaded[s] and T("launched") or T("launch")
			end)
			lb.MouseButton1Click:Connect(function() runScript(s); showPage("home") end)
		end
	end
	if count == 0 then
		local l = text({ Size = UDim2.new(1, 0, 0, 30), TextColor3 = C.MUTED, TextSize = 12, Parent = list })
		i18n(function() l.Text = T("no_list") end)
	end

	-- ---------- Account ----------
	local accPage = makePage("account")
	local accList = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = accPage },
		{ new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })
	local function infoRow(order, labelKey)
		local r = row(accList); r.LayoutOrder = order
		local l = text({ Size = UDim2.new(0.5, 0, 1, 0), TextColor3 = C.MUTED, Parent = r })
		local v = text({ Size = UDim2.new(0.5, 0, 1, 0), Position = UDim2.fromScale(0.5, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		i18n(function() l.Text = T(labelKey) end)
		return v
	end
	local masked = (#key > 12) and (key:sub(1, 6) .. "••••" .. key:sub(-4)) or key
	infoRow(1, "acc_key").Text = masked
	local timeV = infoRow(2, "acc_time")
	infoRow(3, "acc_system").Text = "Platoboost"

	local accBtns = new("Frame", { Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, LayoutOrder = 4, Parent = accList })
	local hasDiscord = CFG.DISCORD ~= ""
	local changeBtn = button({ Size = hasDiscord and UDim2.new(0.5, -4, 1, 0) or UDim2.fromScale(1, 1), Parent = accBtns }, "ghost")
	i18n(function() changeBtn.Text = T("change_key") end)
	if hasDiscord then
		local db = button({ Size = UDim2.new(0.5, -4, 1, 0), Position = UDim2.new(0.5, 4, 0, 0), Parent = accBtns }, "outline")
		i18n(function() db.Text = T("copy_discord") end)
		db.MouseButton1Click:Connect(function() if fClipboard then fClipboard(CFG.DISCORD); notify(T("discord_copy")) end end)
	end

	-- ---------- Settings ----------
	local setPage = makePage("settings")
	local setList = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = setPage },
		{ new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }) })

	local langRow = row(setList, 40); langRow.LayoutOrder = 1
	local langL = text({ Size = UDim2.new(0.5, 0, 1, 0), TextColor3 = C.MUTED, Parent = langRow })
	local enB = button({ Size = UDim2.fromOffset(52, 26), Position = UDim2.new(1, -110, 0.5, -13), Text = "EN", TextSize = 12, Parent = langRow }, "ghost")
	local frB = button({ Size = UDim2.fromOffset(52, 26), Position = UDim2.new(1, -52, 0.5, -13), Text = "FR", TextSize = 12, Parent = langRow }, "ghost")
	local function paintLang()
		enB.TextColor3 = (LANG ~= "fr") and C.CYAN or C.MUTED
		frB.TextColor3 = (LANG == "fr") and C.CYAN or C.MUTED
	end
	i18n(function() langL.Text = T("set_lang"); paintLang() end)
	enB.MouseButton1Click:Connect(function() setLang("en") end)
	frB.MouseButton1Click:Connect(function() setLang("fr") end)

	local bindRow = row(setList, 40); bindRow.LayoutOrder = 2
	local bindL = text({ Size = UDim2.new(0.5, 0, 1, 0), TextColor3 = C.MUTED, Parent = bindRow })
	local bindB = button({ Size = UDim2.fromOffset(110, 26), Position = UDim2.new(1, -110, 0.5, -13), TextSize = 12, Parent = bindRow }, "ghost")
	local listening = false
	i18n(function() bindL.Text = T("set_bind"); bindB.Text = listening and T("press_key") or BIND.Name end)
	bindB.MouseButton1Click:Connect(function() listening = true; bindB.Text = T("press_key") end)

	local unloadB = button({ Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 3, Parent = setList }, "danger")
	i18n(function() unloadB.Text = T("unload") end)

	-- ---------- Minimize / floating button / keybind ----------
	local float = new("TextButton", {
		Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 20, 0.5, -22), BackgroundColor3 = C.BG,
		Text = "", AutoButtonColor = false, Visible = false, Parent = gui,
	}, { corner(12), stroke(C.LINE) })
	logo(float, 32, UDim2.fromOffset(6, 6)).Active = false
	local floatDrag = draggable(float, float)

	local function setShown(v) main.Visible = v; float.Visible = not v end
	minBtn.MouseButton1Click:Connect(function() setShown(false) end)
	float.MouseButton1Click:Connect(function() if not floatDrag.moved then setShown(true) end end)

	bind(UIS.InputBegan, function(input, gp)
		if listening and input.UserInputType == Enum.UserInputType.Keyboard then
			listening = false
			BIND = input.KeyCode
			if writefile then pcall(writefile, CFG.BIND_SAVE, BIND.Name) end
			for _, fn in ipairs(i18nFns) do pcall(fn) end
			return
		end
		if not gp and input.KeyCode == BIND then setShown(not main.Visible) end
	end)

	-- ---------- Key timer ----------
	local alive = true
	local function tick()
		local left = keyAt + CFG.KEY_HOURS * 3600 - os.time()
		badge.Text = string.format(T("key_badge"), fmtLeft(left))
		timeV.Text = fmtLeft(left)
		badge.TextColor3 = left > 0 and C.CYAN or C.BAD
	end
	i18n(tick)
	task.spawn(function() while alive and main.Parent do tick(); task.wait(20) end end)

	-- ---------- Close / change key ----------
	local function teardown()
		alive = false
		for i = #conns, connStart, -1 do pcall(function() conns[i]:Disconnect() end); table.remove(conns, i) end
		main:Destroy(); float:Destroy()
		if genv.NYXEL == API then genv.NYXEL = nil end
	end
	unloadB.MouseButton1Click:Connect(function()
		teardown()
		for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
		gui:Destroy()
	end)
	changeBtn.MouseButton1Click:Connect(function()
		clearSaved()
		teardown()
		showKey()
	end)

	showPage("home")
	if auto then runScript(auto) end
end

-- ================= Key screen =================
showKey = function(prefill)
	local W, H = 320, 258
	local win = new("Frame", {
		Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2),
		BackgroundColor3 = C.BG, Parent = gui,
	}, { corner(12), stroke(C.LINE) })
	draggable(win, win)

	logo(win, 34, UDim2.fromOffset(18, 18))
	text({ Size = UDim2.fromOffset(150, 18), Position = UDim2.fromOffset(62, 18), Text = CFG.NAME, Font = Enum.Font.GothamBold, TextSize = 15, Parent = win })
	local sub = text({ Size = UDim2.fromOffset(150, 14), Position = UDim2.fromOffset(62, 37), TextSize = 11, TextColor3 = C.MUTED, Parent = win })

	local close = button({ Size = UDim2.fromOffset(24, 24), Position = UDim2.fromOffset(W - 42, 22), Text = "×", TextSize = 16, Parent = win }, "ghost")
	local langB = button({ Size = UDim2.fromOffset(32, 24), Position = UDim2.fromOffset(W - 80, 22), TextSize = 11, Parent = win }, "ghost")

	local kl = text({ Size = UDim2.fromOffset(W - 36, 14), Position = UDim2.fromOffset(18, 70), TextSize = 12, TextColor3 = C.MUTED, Parent = win })
	local box = new("TextBox", {
		Size = UDim2.fromOffset(W - 36, 34), Position = UDim2.fromOffset(18, 90), BackgroundColor3 = C.PANEL,
		Text = prefill or "", TextColor3 = C.TEXT, PlaceholderColor3 = C.MUTED, ClearTextOnFocus = false,
		Font = Enum.Font.Gotham, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, Parent = win,
	}, { corner(8), stroke(C.LINE), new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }) })

	local bw = (W - 36 - 8) / 2
	local getB = button({ Size = UDim2.fromOffset(bw, 34), Position = UDim2.fromOffset(18, 134), Parent = win })
	local goB  = button({ Size = UDim2.fromOffset(bw, 34), Position = UDim2.fromOffset(18 + bw + 8, 134), Parent = win }, "outline")

	local info = new("Frame", { Size = UDim2.fromOffset(W - 36, 34), Position = UDim2.fromOffset(18, 178), BackgroundColor3 = C.PANEL, Parent = win }, { corner(8) })
	local infoIcon = text({ Size = UDim2.fromOffset(20, 34), Position = UDim2.fromOffset(10, 0), Text = "ⓘ", TextSize = 14, TextColor3 = C.CYAN, Font = Enum.Font.GothamBold, Parent = info })
	local infoText = text({ Size = UDim2.new(1, -40, 1, 0), Position = UDim2.fromOffset(32, 0), TextSize = 11, TextColor3 = C.MUTED, TextWrapped = true, TextTruncate = Enum.TextTruncate.None, Parent = info })

	local hasDiscord = CFG.DISCORD ~= ""
	local dcB = new("TextButton", {
		Size = UDim2.fromOffset(120, 14), Position = UDim2.fromOffset(18, 226), BackgroundTransparency = 1, AutoButtonColor = false,
		Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Left,
		Visible = hasDiscord, Parent = win,
	})
	local dur = text({ Size = UDim2.fromOffset(160, 14), Position = UDim2.fromOffset(W - 178, 226), TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Parent = win })

	local infoKey, infoRaw, infoKind = "hint_start", nil, "info"
	local function say(keyOrNil, raw, kind)
		infoKey, infoRaw, infoKind = keyOrNil, raw, kind or "info"
		local col = (infoKind == "bad" and C.BAD) or (infoKind == "good" and C.GOOD) or C.CYAN
		infoIcon.TextColor3 = col
		infoText.TextColor3 = (infoKind == "info") and C.MUTED or col
		infoText.Text = (infoKey and T(infoKey) or "") .. (raw or "")
	end

	i18n(function()
		sub.Text = T("key_sub"); kl.Text = T("key_label"); box.PlaceholderText = T("key_hint")
		getB.Text = T("get_key"); goB.Text = T("validate")
		dcB.Text = "◈ " .. T("discord"); dur.Text = string.format(T("key_valid"), CFG.KEY_HOURS)
		langB.Text = (LANG == "fr") and "FR" or "EN"
		if win.Parent then say(infoKey, infoRaw, infoKind) end
	end)

	onMessage = function(m) say(nil, tostring(m), "bad") end
	if not fRequest then say("no_request", nil, "bad") end

	langB.MouseButton1Click:Connect(function() setLang((LANG == "fr") and "en" or "fr") end)
	close.MouseButton1Click:Connect(function() win:Destroy() end)
	dcB.MouseButton1Click:Connect(function() if fClipboard then fClipboard(CFG.DISCORD); say("discord_copy") end end)

	getB.MouseButton1Click:Connect(function()
		task.spawn(function()
			local ok, link = cacheLink()
			if not ok or not link then return end
			if fClipboard then fClipboard(link); say("copied")
			else box.Text = link; say("link_is", link) end
		end)
	end)

	local busy = false
	local function submit(key, keyAt)
		if busy then return end
		key = (key or ""):gsub("%s", "")
		if key == "" then say("invalid", nil, "bad"); return end
		busy = true
		say("checking")
		task.spawn(function()
			local ok = verifyKey(key)
			busy = false
			if ok then
				local at = keyAt or os.time()
				writeSaved(key, at)
				say("valid", nil, "good")
				task.wait(0.4)
				win:Destroy()
				openHub(key, at)
			else
				if keyAt then clearSaved() end
				if infoKey == "checking" then say("invalid", nil, "bad") end
			end
		end)
	end
	goB.MouseButton1Click:Connect(function() submit(box.Text) end)
	box.FocusLost:Connect(function(enter) if enter then submit(box.Text) end end)

	task.spawn(cacheLink)
	return submit
end

-- ================= Start =================
local function start()
	local key, at = readSaved()
	local submit = showKey(key)
	if key then submit(key, at) end -- saved key: check it automatically
end

local function pickLanguage()
	local W, H = 300, 170
	local win = new("Frame", {
		Size = UDim2.fromOffset(W, H), Position = UDim2.new(0.5, -W / 2, 0.5, -H / 2), BackgroundColor3 = C.BG, Parent = gui,
	}, { corner(12), stroke(C.LINE) })
	draggable(win, win)
	logo(win, 34, UDim2.fromOffset(18, 18))
	text({ Size = UDim2.fromOffset(200, 18), Position = UDim2.fromOffset(62, 18), Text = CFG.NAME, Font = Enum.Font.GothamBold, TextSize = 15, Parent = win })
	text({ Size = UDim2.fromOffset(220, 14), Position = UDim2.fromOffset(62, 37), Text = "Choose your language / Choisis ta langue", TextSize = 11, TextColor3 = C.MUTED, Parent = win })
	local bw = (W - 36 - 8) / 2
	local en = button({ Size = UDim2.fromOffset(bw, 40), Position = UDim2.fromOffset(18, 80), Text = "English", Parent = win })
	local fr = button({ Size = UDim2.fromOffset(bw, 40), Position = UDim2.fromOffset(18 + bw + 8, 80), Text = "Français", Parent = win }, "outline")
	text({ Size = UDim2.fromOffset(W - 36, 14), Position = UDim2.fromOffset(18, 134), Text = CFG.VERSION, TextSize = 11, TextColor3 = C.MUTED, TextXAlignment = Enum.TextXAlignment.Right, Parent = win })
	for code, b in pairs({ en = en, fr = fr }) do
		b.MouseButton1Click:Connect(function()
			LANG = code
			if writefile then pcall(writefile, CFG.LANG_SAVE, code) end
			win:Destroy()
			start()
		end)
	end
end

if LANG then start() else pickLanguage() end
