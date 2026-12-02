-- NYXEL hub: language picker -> Platoboost key screen -> per-game script list.
-- Key check = Platoboost (service 38569). Obfuscate this file before hosting (secret below).

local CFG = {
	NAME      = "NYXEL",
	SERVICE   = 38569,
	SECRET    = "f32228e4-0ccc-4d59-b0a2-5a4b09eb1878",
	USE_NONCE = true,
	SAVE      = "nyxel_key.txt",
	LANG_SAVE = "nyxel_lang.txt",
	DISCORD   = "", -- FILL (optional): discord invite, shown on the key screen if set

	-- places = {} -> shows in every game. url = raw link to the game script.
	SCRIPTS = {
		{ name = "Bedwars", places = { 0 --[[FILL: PlaceIds]] }, url = "https://FILL/bedwars.lua" },
		-- { name = "Another game", places = { 0 }, url = "https://FILL/other.lua" },
	},
}

-- ================= Services / executor functions =================
local Players     = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local fRequest    = request or http_request or (syn and syn.request) or (http and http.request)
local fClipboard  = setclipboard or toclipboard
local fHwid       = gethwid or function() return Players.LocalPlayer.UserId end
local unpack      = table.unpack or unpack

if not game:IsLoaded() then game.Loaded:Wait() end

-- ================= SHA-256 (lowercase hex, same output as Platoboost's lDigest) =================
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
local onMessage = function(_) end -- replaced by the key screen to show status text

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
	-- (fixed vs. the official sample: it used `or`, which always switched host)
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
		local m = (d and d.message) or "Failed to get link."
		onMessage(m); return false, m
	elseif r and r.StatusCode == 429 then
		local m = "rate limited, wait 20 seconds and try again."
		onMessage(m); return false, m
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
		key_title  = "Key",
		key_hint   = "Paste your key here",
		submit     = "Submit",
		get_key    = "Get Key",
		discord    = "Discord",
		copied     = "Link copied, open it in your browser.",
		no_clip    = "Link: ",
		checking   = "Checking...",
		valid      = "Key valid!",
		invalid    = "Invalid key.",
		no_request = "Your executor does not support HTTP requests.",
		launched   = "(launched)",
		error      = "(error)",
		no_scripts = "No scripts for this game.",
	},
	fr = {
		key_title  = "Clé",
		key_hint   = "Colle ta clé ici",
		submit     = "Valider",
		get_key    = "Obtenir une clé",
		discord    = "Discord",
		copied     = "Lien copié, ouvre-le dans ton navigateur.",
		no_clip    = "Lien : ",
		checking   = "Vérification...",
		valid      = "Clé valide !",
		invalid    = "Clé invalide.",
		no_request = "Ton executor ne supporte pas les requêtes HTTP.",
		launched   = "(lancé)",
		error      = "(erreur)",
		no_scripts = "Aucun script pour ce jeu.",
	},
}

local LANG = nil
local function T(k) return STR[LANG or "en"][k] end
local function saveLang() if writefile then pcall(writefile, CFG.LANG_SAVE, LANG) end end

if isfile and readfile and isfile(CFG.LANG_SAVE) then
	local saved = readfile(CFG.LANG_SAVE):gsub("%s", "")
	if STR[saved] then LANG = saved end
end

-- ================= UI helpers =================
local gui = Instance.new("ScreenGui")
gui.Name, gui.ResetOnSpawn = CFG.NAME, false
if syn and syn.protect_gui then syn.protect_gui(gui) end
gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")

local function new(class, props, par)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = par
	return o
end

local BG, PANEL, ACCENT, TEXT = Color3.fromRGB(15, 17, 23), Color3.fromRGB(24, 27, 36), Color3.fromRGB(75, 123, 255), Color3.fromRGB(230, 230, 230)
local GOOD, BAD = Color3.fromRGB(120, 220, 140), Color3.fromRGB(255, 120, 120)

local function window(w, h, title, rebuild)
	local f = new("Frame", {
		Size = UDim2.fromOffset(w, h), Position = UDim2.new(0.5, -w / 2, 0.5, -h / 2),
		BackgroundColor3 = BG, Active = true, Draggable = true, BorderSizePixel = 0,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, f)
	new("TextLabel", {
		Size = UDim2.new(1, -90, 0, 36), Position = UDim2.fromOffset(14, 0), BackgroundTransparency = 1,
		Text = title, TextColor3 = TEXT, Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
	}, f)
	local x = new("TextButton", {
		Size = UDim2.fromOffset(28, 28), Position = UDim2.new(1, -34, 0, 4), BackgroundColor3 = PANEL,
		Text = "X", TextColor3 = TEXT, Font = Enum.Font.GothamBold, TextSize = 14, BorderSizePixel = 0,
	}, f)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, x)
	x.MouseButton1Click:Connect(function() gui:Destroy() end)

	if rebuild then
		local l = new("TextButton", {
			Size = UDim2.fromOffset(36, 28), Position = UDim2.new(1, -74, 0, 4), BackgroundColor3 = PANEL,
			Text = (LANG == "fr") and "FR" or "EN", TextColor3 = TEXT, Font = Enum.Font.GothamBold, TextSize = 12, BorderSizePixel = 0,
		}, f)
		new("UICorner", { CornerRadius = UDim.new(0, 6) }, l)
		l.MouseButton1Click:Connect(function()
			LANG = (LANG == "fr") and "en" or "fr"
			saveLang()
			f:Destroy()
			rebuild()
		end)
	end
	return f
end

local function button(par, text, pos, size, color)
	local b = new("TextButton", {
		Text = text, Position = pos, Size = size, BackgroundColor3 = color or ACCENT, TextColor3 = Color3.new(1, 1, 1),
		Font = Enum.Font.GothamMedium, TextSize = 14, BorderSizePixel = 0,
	}, par)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
	return b
end

-- ================= Hub =================
local function openHub()
	local win = window(380, 380, CFG.NAME, openHub)
	local scroll = new("ScrollingFrame", {
		Size = UDim2.new(1, -28, 1, -56), Position = UDim2.fromOffset(14, 44), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 4, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
	}, win)
	new("UIListLayout", { Padding = UDim.new(0, 8) }, scroll)

	local shown = 0
	for _, s in ipairs(CFG.SCRIPTS) do
		local match = #s.places == 0
		for _, id in ipairs(s.places) do
			if id == game.PlaceId or id == game.GameId then match = true end
		end
		if match then
			shown += 1
			local b = button(scroll, s.name, UDim2.new(), UDim2.new(1, -6, 0, 38), PANEL)
			b.MouseButton1Click:Connect(function()
				b.Text = s.name .. "  " .. T("launched")
				task.spawn(function()
					local ok, err = pcall(function() loadstring(game:HttpGet(s.url))() end)
					if not ok then b.Text = s.name .. "  " .. T("error"); warn(err) end
				end)
			end)
		end
	end
	if shown == 0 then
		new("TextLabel", {
			Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Text = T("no_scripts"),
			TextColor3 = TEXT, Font = Enum.Font.Gotham, TextSize = 14,
		}, scroll)
	end
end

-- ================= Key screen =================
local function showKey()
	local hasDiscord = CFG.DISCORD ~= ""
	local win = window(360, 250, CFG.NAME .. " — " .. T("key_title"), showKey)
	local box = new("TextBox", {
		Size = UDim2.new(1, -28, 0, 38), Position = UDim2.fromOffset(14, 48), BackgroundColor3 = PANEL,
		PlaceholderText = T("key_hint"), Text = "", TextColor3 = TEXT, ClearTextOnFocus = false,
		Font = Enum.Font.Gotham, TextSize = 14, BorderSizePixel = 0,
	}, win)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, box)
	local status = new("TextLabel", {
		Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 92), BackgroundTransparency = 1, Text = "",
		TextColor3 = GOOD, Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, win)
	local function say(text, color) status.TextColor3 = color or GOOD; status.Text = text end
	onMessage = function(m) say(tostring(m), BAD) end

	if not fRequest then say(T("no_request"), BAD) end

	local go  = button(win, T("submit"), UDim2.fromOffset(14, 120), UDim2.new(1, -28, 0, 38))
	local get = button(win, T("get_key"), UDim2.fromOffset(14, 170),
		hasDiscord and UDim2.new(0.5, -18, 0, 36) or UDim2.new(1, -28, 0, 36), PANEL)

	get.MouseButton1Click:Connect(function()
		task.spawn(function()
			local ok, link = cacheLink()
			if not ok or not link then return end
			if fClipboard then fClipboard(link); say(T("copied"))
			else box.Text = link; say(T("no_clip") .. link) end
		end)
	end)

	if hasDiscord then
		local dc = button(win, T("discord"), UDim2.new(0.5, 4, 0, 170), UDim2.new(0.5, -18, 0, 36), PANEL)
		dc.MouseButton1Click:Connect(function()
			if fClipboard then fClipboard(CFG.DISCORD); say(T("copied")) else box.Text = CFG.DISCORD end
		end)
	end

	local busy = false
	go.MouseButton1Click:Connect(function()
		if busy then return end
		local key = box.Text:gsub("%s", "")
		if key == "" then say(T("invalid"), BAD); return end
		busy = true
		say(T("checking"), TEXT)
		task.spawn(function()
			local ok = verifyKey(key)
			busy = false
			if ok then
				if writefile then pcall(writefile, CFG.SAVE, key) end
				say(T("valid"))
				task.wait(0.4)
				win:Destroy()
				openHub()
			elseif status.Text == T("checking") then
				say(T("invalid"), BAD)
			end
		end)
	end)

	task.spawn(cacheLink) -- warm the link so "Get Key" responds instantly
end

-- Saved key still valid -> straight to the hub. Expired/invalid -> key screen.
local function start()
	if isfile and readfile and isfile(CFG.SAVE) then
		local saved = readfile(CFG.SAVE):gsub("%s", "")
		if saved ~= "" and verifyKey(saved) then return openHub() end
		if delfile then pcall(delfile, CFG.SAVE) end
	end
	showKey()
end

-- ================= Language picker (first launch only) =================
local function pickLanguage()
	local win = window(300, 150, CFG.NAME)
	new("TextLabel", {
		Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 42), BackgroundTransparency = 1,
		Text = "Choose your language / Choisis ta langue", TextColor3 = TEXT, Font = Enum.Font.Gotham, TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, win)
	local en = button(win, "English", UDim2.fromOffset(14, 78), UDim2.new(0.5, -18, 0, 44))
	local fr = button(win, "Français", UDim2.new(0.5, 4, 0, 78), UDim2.new(0.5, -18, 0, 44))
	for code, b in pairs({ en = en, fr = fr }) do
		b.MouseButton1Click:Connect(function()
			LANG = code
			saveLang()
			win:Destroy()
			start()
		end)
	end
end

if LANG then start() else pickLanguage() end
