--[[ ROB RUSH — RapWare Hub — Rayfield Gen2 ]]

getgenv().RAYFIELD_SECURE = true
local Rayfield = loadstring(game:HttpGet("https://sirius.menu/gen2"))()

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService        = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local UserInputService  = game:GetService("UserInputService")
local Lighting          = game:GetService("Lighting")

local LP = Players.LocalPlayer

local RS = ReplicatedStorage
local WeaponsRS   = RS:WaitForChild("RobRushWeapons", 30)
local CharacterRS = RS:WaitForChild("RobRushCharacter", 30)
local CarsRS      = RS:WaitForChild("RobRushCars", 30)
local CargoRS     = RS:WaitForChild("RobRushCargo", 30)
local BollardsRS  = RS:WaitForChild("RobRushBollards", 30)

local Combat         = WeaponsRS and WeaponsRS:WaitForChild("Combat", 30)
local UseItem        = WeaponsRS and WeaponsRS:WaitForChild("UseItem", 30)
local Inventory      = CharacterRS and CharacterRS:WaitForChild("Inventory", 30)
local FallEvent      = CharacterRS and CharacterRS:WaitForChild("FallEvent", 30)
local CharacterEvent = CharacterRS and CharacterRS:WaitForChild("CharacterEvent", 30)
local CarAction      = CarsRS and CarsRS:WaitForChild("CarAction", 30)
local CarExtra       = CarsRS and CarsRS:WaitForChild("CarExtra", 30)
local CargoEvent     = CargoRS and CargoRS:WaitForChild("CargoEvent", 30)

local Loot     = CharacterRS and require(CharacterRS:WaitForChild("Loot", 30))
local Config   = WeaponsRS and require(WeaponsRS:WaitForChild("Config", 30))
local GunFeel  = WeaponsRS and require(WeaponsRS:WaitForChild("GunFeel", 30))

local RARITY = (Loot and Loot.RARITY_COLORS) or {
	Color3.fromRGB(160,160,160), Color3.fromRGB(120,200,120), Color3.fromRGB(90,160,255),
	Color3.fromRGB(180,120,255), Color3.fromRGB(255,170,60), Color3.fromRGB(255,90,90),
}

-- ───────────────────────────── state ─────────────────────────────
local F = {
	silentAim = true, noFall = true, noRecoil = true, noShake = true,
	aimFov = 220, aimRange = 350, espTextSize = 14,
	espPlayerDist = 1500, espLootDist = 400, espMinPrice = 0, espMinRarity = 0,
	autoLootRange = 12, autoLootRarity = 0, gearDelay = 2.4, speedValue = 32,
	carBoostMult = 1.5, heliBoostMult = 1.5, autoShootRate = 20, autoShootVisible = true,
}local unloaded = false
local ToggleKey = Enum.KeyCode.RightControl

-- ───────────────────────────── helpers ─────────────────────────────
local function char() return LP.Character end

local function root()
	local c = LP.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function hum()
	local c = LP.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end

local function alive()
	local h = hum()
	return h ~= nil and h.Health > 0
end

local function seatPart()
	local h = hum()
	return h and h.SeatPart or nil
end

local function carModel()
	local seat = seatPart()
	local m = seat and seat:FindFirstAncestorWhichIsA("Model")
	while m do
		if m:GetAttribute("CarKey") or m:GetAttribute("RRHeliName") then return m end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

local function note(title, content, duration)
	if unloaded then return end
	pcall(function()
		Rayfield:Notify({ title = title, content = content, duration = duration or 4 })
	end)
end

local cam = function() return workspace.CurrentCamera end

local function toScreen(pos)
	local sp, on = cam():WorldToViewportPoint(pos)
	if sp.Z <= 0 then return nil end
	return Vector2.new(sp.X, sp.Y), on
end

local function decodeInv(attr)
	if not Loot then return {}, 0, {} end
	local raw = LP:GetAttribute(attr or "RRInv")
	if type(raw) ~= "string" or raw == "" then return {}, 0, {} end
	return Loot.decode(raw)
end

local function nodeValue(node)
	if not Loot then return 0 end
	local raw = node:GetAttribute("RRInv")
	if type(raw) ~= "string" or raw == "" then return 0 end
	local items, _, counts = Loot.decode(raw)
	local total = 0
	for i, id in items do
		local it = Loot.ITEMS[id]
		if it then
			total = total + (Loot.worth and Loot.worth(it, counts and counts[i]) or it.value or 0)
		end
	end
	return total
end

local function nodeBestRarity(node)
	if not Loot then return 0 end
	local raw = node:GetAttribute("RRInv")
	local best = 0
	if type(raw) == "string" and raw ~= "" then
		for _, id in Loot.decode(raw) do
			local it = Loot.ITEMS[id]
			if it and (it.rarity or 0) > best then best = it.rarity or 0 end
		end
	end
	return best
end

local function nodeName(node)
	if node:GetAttribute("RRDeathBag") then return "Death Bag" end
	local kind = node:GetAttribute("Node")
	local def = kind and Loot and Loot.NODES and Loot.NODES[kind]
	return (def and def.name) or kind or node.Name
end

local function nodeDef(node)
	local kind = node:GetAttribute("Node")
	return kind and Loot and Loot.NODES and Loot.NODES[kind] or nil
end

local function partOf(node)
	if node:IsA("BasePart") then return node end
	return node:FindFirstChildWhichIsA("BasePart", true)
end

-- ───────────────────────────── drawing ESP ─────────────────────────────
local Draw
do
	local ok = pcall(function() return Drawing.new("Square") end)
	if ok then
		Draw = { pool = {}, used = 0 }
		function Draw.reset() Draw.used = 0 end
		function Draw.get(kind)
			Draw.used = Draw.used + 1
			local obj = Draw.pool[Draw.used]
			if not obj then
				obj = Drawing.new(kind)
				obj.Visible = false
				Draw.pool[Draw.used] = obj
			end
			return obj
		end
		function Draw.flush()
			for i = Draw.used + 1, #Draw.pool do
				Draw.pool[i].Visible = false
			end
		end
	end
end

local function espText(pos, text, color, size, screenPos)
	if not Draw then return end
	local sp = screenPos or (pos and toScreen(pos))
	if not sp then return end
	local o = Draw.get("Text")
	o.Center = true
	o.Outline = true
	o.Font = 2
	o.Size = size or F.espTextSize
	o.Color = color
	o.Text = text
	o.Position = sp
	o.Visible = true
end

-- real 3D bounds projected to screen, not a guessed height ratio
local function projectBox(model)
	if not Draw or not model then return nil end
	local cf, size = model:GetBoundingBox()
	if size.X <= 0 or size.Y <= 0 or size.Z <= 0 then return nil end
	local minX, minY, maxX, maxY
	for xi = -1, 1, 2 do
		for yi = -1, 1, 2 do
			for zi = -1, 1, 2 do
				local wp = (cf * CFrame.new(size.X * 0.5 * xi, size.Y * 0.5 * yi, size.Z * 0.5 * zi)).Position
				local sp = toScreen(wp)
				if not sp then return nil end -- a corner behind the camera means the box is meaningless
				if not minX then
					minX, minY, maxX, maxY = sp.X, sp.Y, sp.X, sp.Y
				else
					minX, minY = math.min(minX, sp.X), math.min(minY, sp.Y)
					maxX, maxY = math.max(maxX, sp.X), math.max(maxY, sp.Y)
				end
			end
		end
	end
	if not minX then return nil end
	local w, h = maxX - minX, maxY - minY
	if w < 2 or h < 2 then return nil end
	return Vector2.new(minX, minY), Vector2.new(maxX, maxY), w, h
end

local function line2(a, b, color, thick)
	if not Draw then return end
	local o = Draw.get("Line")
	o.Thickness = thick or 1
	o.Color = color
	o.From = a
	o.To = b
	o.Visible = true
end

-- corner-bracket box: only the four corners are drawn, each two short arms
local function cornerBox(tl, br, color, thick)
	local w, h = br.X - tl.X, br.Y - tl.Y
	local len = math.min(w, h) * 0.3
	line2(tl, Vector2.new(tl.X + len, tl.Y), color, thick)
	line2(tl, Vector2.new(tl.X, tl.Y + len), color, thick)
	line2(Vector2.new(br.X, tl.Y), Vector2.new(br.X - len, tl.Y), color, thick)
	line2(Vector2.new(br.X, tl.Y), Vector2.new(br.X, tl.Y + len), color, thick)
	line2(Vector2.new(tl.X, br.Y), Vector2.new(tl.X + len, br.Y), color, thick)
	line2(Vector2.new(tl.X, br.Y), Vector2.new(tl.X, br.Y - len), color, thick)
	line2(br, Vector2.new(br.X - len, br.Y), color, thick)
	line2(br, Vector2.new(br.X, br.Y - len), color, thick)
end

local function fullBox(tl, br, color, thick)
	line2(tl, Vector2.new(br.X, tl.Y), color, thick)
	line2(Vector2.new(br.X, tl.Y), br, color, thick)
	line2(br, Vector2.new(tl.X, br.Y), color, thick)
	line2(Vector2.new(tl.X, br.Y), tl, color, thick)
end

local function filledBox(tl, br, color)
	if not Draw then return end
	local o = Draw.get("Square")
	o.Filled = true
	o.Thickness = 1
	o.Color = color
	o.Transparency = 0.85
	o.Size = Vector2.new(br.X - tl.X, br.Y - tl.Y)
	o.Position = tl
	o.Visible = true
end

-- vertical health bar sitting just outside the left edge of the box
local function espBar(tl, br, frac, color)
	if not Draw then return end
	local x = tl.X - 5
	local h = br.Y - tl.Y
	local bg = Draw.get("Square")
	bg.Filled = true
	bg.Thickness = 1
	bg.Color = Color3.new(0, 0, 0)
	bg.Size = Vector2.new(3, h)
	bg.Position = Vector2.new(x, tl.Y)
	bg.Visible = true

	local fh = h * math.clamp(frac, 0, 1)
	if fh < 1 then return end
	local fg = Draw.get("Square")
	fg.Filled = true
	fg.Thickness = 1
	fg.Color = color
	fg.Size = Vector2.new(3, fh)
	fg.Position = Vector2.new(x, br.Y - fh)
	fg.Visible = true
end

local function espLine(fromPos, toPos, color)
	if not Draw then return end
	local a, b = toScreen(fromPos), toScreen(toPos)
	if not a or not b then return end
	local o = Draw.get("Line")
	o.Thickness = 1
	o.Color = color
	o.From = a
	o.To = b
	o.Visible = true
end

-- ───────────────────────────── target selection ─────────────────────────────
local Target = nil

-- per-frame visibility cache so ESP and aiming share one raycast per player
local visCache, visStamp = {}, 0

local function visCheck(part, model)
	if not part or not model then return false end
	local key = model
	local cached = visCache[key]
	if cached and cached.stamp == visStamp then return cached.ok end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { char(), model }
	local ok = workspace:Raycast(cam().CFrame.Position, part.Position - cam().CFrame.Position, rp) == nil
	visCache[key] = { ok = ok, stamp = visStamp }
	return ok
end

local function bumpVis()
	visStamp = visStamp + 1
	if visStamp > 1e6 then
		visStamp, visCache = 1, {}
	end
end

local function pickTarget()
	local myRoot = root()
	if not myRoot then return nil end
	local center = Vector2.new(cam().ViewportSize.X / 2, cam().ViewportSize.Y / 2)
	local best, bestScore = nil, math.huge

	for _, plr in Players:GetPlayers() do
		if plr ~= LP then
			local c = plr.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local tr = c and (c:FindFirstChild("Head") or c:FindFirstChild("HumanoidRootPart"))
			if h and tr and h.Health > 0 and c:GetAttribute("RRState") ~= "Dead" then
				local sp = toScreen(tr.Position)
				if sp and (sp - center).Magnitude <= F.aimFov then
					local dist = (tr.Position - myRoot.Position).Magnitude
					if dist <= F.aimRange then
						if not F.visibleOnly or visCheck(tr, c) then
							local score = (sp - center).Magnitude + dist * 0.05
							if score < bestScore then best, bestScore = c, score end
						end
					end
				end
			end
		end
	end
	return best
end

-- ───────────────────────────── gun feel patches ─────────────────────────────
local orig = {}
if GunFeel then
	for _, k in { "recoilShot", "recoilStep", "kickShot", "kickStep", "fakeShot", "fakeSpread",
	              "spread", "spreadStep", "pointKick", "pointStep", "bodyKick" } do
		orig[k] = GunFeel[k]
	end
end

local function applyFeel()
	if not GunFeel then return end
	for k, fn in orig do GunFeel[k] = fn end
	if F.noRecoil then
		GunFeel.recoilStep = function() return Vector2.zero end
		GunFeel.recoilShot = function() end
		GunFeel.fakeShot  = function() end
	end
	if F.noShake then
		GunFeel.kickShot  = function() end
		GunFeel.kickStep  = function() end
		GunFeel.pointKick = function() end
		GunFeel.pointStep = function() end
		GunFeel.bodyKick  = function() end
	end
end

local origCompute
local function restoreFeel()
	if not GunFeel then return end
	for k, fn in orig do GunFeel[k] = fn end
	if origCompute then GunFeel.computeShot = origCompute end
end

-- zero spread: re-aim every pellet straight down the camera look vector
if GunFeel and GunFeel.computeShot then
	origCompute = GunFeel.computeShot
	GunFeel.computeShot = function(rr, origin, crouch, camCF, aimed, filter)
		local res = origCompute(rr, origin, crouch, camCF, aimed, filter)
		if F.noSpread and res then
			res.dir = camCF.LookVector
			for i = 1, #res.pellets do
				res.pellets[i] = camCF.LookVector
			end
		end
		return res
	end
end


-- Config-level gun tuning (client side fire rate / mode)
local cfgOrig = {}
local function applyConfig()
	if not Config then return end
	for name, def in Config do
		if type(def) == "table" and def.kind == "gun" then
			cfgOrig[name] = cfgOrig[name] or { rpm = def.rpm, mode = def.mode }
			def.rpm  = cfgOrig[name].rpm  * (F.rapidFire and F.rapidMult or 1)
			def.mode = F.fullAuto and "auto" or cfgOrig[name].mode
		end
	end
end


-- ───────────────────────────── remote hooks ─────────────────────────────
local oldNamecall
oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
	local method = getnamecallmethod()
	if not checkcaller() and method == "FireServer" then
		if self == FallEvent and F.noFall then
			return
		end
		if self == Combat then
			local args = { ... }
			if args[1] == "shoot" and F.silentAim and Target then
				local tr = Target:FindFirstChild("Head") or Target:FindFirstChild("HumanoidRootPart")
				local myRoot = root()
				if tr and myRoot and (tr.Position - myRoot.Position).Magnitude <= F.aimRange
					and (not F.silentWallCheck or visCheck(tr, Target)) then
					args[3] = { tr.Position }
					args[4] = { tr }
				end
			end
			return oldNamecall(self, table.unpack(args))
		end
	end
	return oldNamecall(self, ...)
end)

-- ───────────────────────────── combat loops ─────────────────────────────
local function sendShot()
	local tr = Target and (Target:FindFirstChild("Head") or Target:FindFirstChild("HumanoidRootPart"))
	local myRoot = root()
	if not tr or not myRoot then return false end
	if (tr.Position - myRoot.Position).Magnitude > F.aimRange then return false end
	if F.autoShootVisible and not visCheck(tr, Target) then return false end
	pcall(function()
		Combat:FireServer("shoot", nil, tr.Position, tr, nil)
	end)
	return true
end

task.spawn(function()
	while not unloaded do
		local interval = 1 / math.max(1, F.autoShootRate)
		task.wait(interval)
		if F.autoShoot and alive() and not seatPart() and Target then
			if F.fullAuto or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
				sendShot()
				if F.instantReload then
					pcall(function() Combat:FireServer("reload") end)
				end
			end
		end
	end
end)

task.spawn(function()
	while not unloaded do
		task.wait(F.instantReload and 0.35 or 0.2)
		if F.instantReload and alive() and not seatPart() and Combat then
			pcall(function() Combat:FireServer("reload") end)
		end
	end
end)

task.spawn(function()
	while not unloaded do
		task.wait(0.05)
		if F.aimbot and Target and alive() then
			local tr = Target:FindFirstChild("Head")
			if tr then
				local dir = (tr.Position - cam().CFrame.Position).Unit
				pcall(function()
					Combat:FireServer("aim", Target, dir, cam().CFrame.Position)
				end)
			end
		end
	end
end)

-- ───────────────────────────── ESP loop ─────────────────────────────
local ROLE_COLORS = {
	Police   = Color3.fromRGB(80, 150, 255),
	Criminal = Color3.fromRGB(255, 90, 90),
	Civilian = Color3.fromRGB(210, 210, 210),
}

local roleFilter = { Civilian = true, Criminal = true, Police = true }

local function roleOf(c)
	return (c and c:GetAttribute("RRRole")) or "Civilian"
end

local function drawPlayers()
	if not (F.espPlayers or F.espRole) then return end
	local myRoot = root()
	local style = F.boxStyle or "Corner"
	local thick = F.boxThickness or 1
	for _, plr in Players:GetPlayers() do
		if plr ~= LP then
			local c = plr.Character
			local h = c and c:FindFirstChildOfClass("Humanoid")
			local rt = c and c:FindFirstChild("HumanoidRootPart")
			local head = c and c:FindFirstChild("Head")
			if h and rt and head and h.Health > 0 then
				local dist = myRoot and (rt.Position - myRoot.Position).Magnitude or 0
				local role = roleOf(c)
				if dist <= F.espPlayerDist and (not F.roleFilterOn or roleFilter[role]) then
					local col = ROLE_COLORS[role] or Color3.fromRGB(210, 210, 210)
					if F.roleColor == false then col = Color3.fromRGB(210, 210, 210) end

					local draw = true
					if F.espWallCheck or F.espDimHidden then
						local seen = visCheck(head, c)
						if not seen then
							if F.espWallCheck then
								draw = false
							else
								col = Color3.new(col.R * 0.35, col.G * 0.35, col.B * 0.35)
							end
						end
					end

					if draw then
						local tl, br = projectBox(c)
						if tl then
							if F.boxFill then
								filledBox(tl, br, Color3.new(col.R, col.G, col.B))
								-- filled squares inherit no transparency here; keep it faint via the draw below
							end
							if style == "Corner" then
								cornerBox(tl, br, col, thick)
							elseif style == "Filled" then
								fullBox(tl, br, col, thick)
							else
								fullBox(tl, br, col, thick)
							end

							if F.espHealthBar then
								espBar(tl, br, h.Health / math.max(h.MaxHealth, 1), col)
							end

							if F.espRole then
								espText(Vector3.new(0, 0, 0), role:upper(), col, F.espTextSize, Vector2.new((tl.X + br.X) / 2, tl.Y - 16))
							end

							if not F.hideNames then
								local label = plr.DisplayName
								if F.richValue then
									label = string.format("%s  $%s", label,
										tostring(math.floor(plr:GetAttribute("RRDirtyCash") or 0)))
								end
								espText(nil, label, col, F.espTextSize, Vector2.new((tl.X + br.X) / 2, br.Y + 4))
							end

							if F.espHealth then
								espText(nil, string.format("%d HP  %dm", math.floor(h.Health), math.floor(dist)),
									col, F.espTextSize, Vector2.new((tl.X + br.X) / 2, br.Y + 18))
							end

							if F.espSnapline then
								local vs = cam().ViewportSize
								line2(Vector2.new(vs.X / 2, vs.Y), Vector2.new((tl.X + br.X) / 2, br.Y), col, thick)
							end
						end
					end
				end
			end
		end
	end
end

-- ───────────────────────────── chams ─────────────────────────────
local chams = {}

local function shade(c, m)
	return Color3.new(
		math.clamp(c.R * m, 0, 1),
		math.clamp(c.G * m, 0, 1),
		math.clamp(c.B * m, 0, 1)
	)
end

local function tint(c, r, g, b, t)
	return Color3.new(
		c.R + (r - c.R) * t,
		c.G + (g - c.G) * t,
		c.B + (b - c.B) * t
	)
end

local function destroyChams()
	for plr, hl in chams do
		pcall(function() hl:Destroy() end)
		chams[plr] = nil
	end
	chams = {}
end

local function chamsFor(plr, c)
	local hl = chams[plr]
	if hl and hl.Parent == c then return hl end
	if hl then pcall(function() hl:Destroy() end) end
	local nh = Instance.new("Highlight")
	nh.Name = "RapWareChams"
	nh.DepthMode = Enum.HighlightDepthMode.Occluded
	nh.OutlineTransparency = 0
	nh.Adornee = c
	nh.Parent = c
	chams[plr] = nh
	return nh
end

local function wallColor(base)
	local style = F.chamsWallStyle or "Dim"
	if style == "White" then return Color3.fromRGB(255, 255, 255) end
	if style == "Magenta" then return Color3.fromRGB(255, 90, 255) end
	if style == "Cyan" then return Color3.fromRGB(90, 240, 255) end
	return shade(base, 0.42)
end

local function updateChams()
	if not F.chams then
		if next(chams) then destroyChams() end
		return
	end
	local myRoot = root()
	for _, plr in Players:GetPlayers() do
		if plr ~= LP then
			local c = plr.Character
			local hh = c and c:FindFirstChildOfClass("Humanoid")
			local head = c and c:FindFirstChild("Head")
			local rt = c and c:FindFirstChild("HumanoidRootPart")
			local hl = chams[plr]
			if c and hh and head and rt and hh.Health > 0 then
				local dist = myRoot and (rt.Position - myRoot.Position).Magnitude or 0
				local role = roleOf(c)
				if dist <= F.espPlayerDist and (not F.roleFilterOn or roleFilter[role]) then
					hl = chamsFor(plr, c)
					local base = ROLE_COLORS[role] or Color3.fromRGB(210, 210, 210)
					if F.roleColor == false then base = Color3.fromRGB(210, 210, 210) end
					local seen = visCheck(head, c)
					local fill = F.chamsFill or 0.55
					if seen then
						hl.DepthMode = Enum.HighlightDepthMode.Occluded
						hl.FillColor = base
						hl.OutlineColor = tint(base, 1, 1, 1, 0.55)
						hl.FillTransparency = fill
						hl.OutlineTransparency = 0
					else
						local wall = wallColor(base)
						hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
						hl.FillColor = wall
						hl.OutlineColor = tint(wall, 1, 1, 1, 0.4)
						hl.FillTransparency = math.min(1, fill + 0.25)
						hl.OutlineTransparency = 0.15
					end
					hl.Enabled = true
				elseif hl then
					hl.Enabled = false
				end
			elseif hl then
				pcall(function() hl:Destroy() end)
				chams[plr] = nil
			end
		end
	end
end

local function drawLoot()
	if not (F.espLoot or F.espBags or F.espContainers or F.espCargo or F.espCollection) then return end
	local myRoot = root()
	if not myRoot then return end
	local seen = {}

	local function handle(node, colOverride)
		if seen[node] then return end
		seen[node] = true
		local p = partOf(node)
		if not p then return end
		local dist = (p.Position - myRoot.Position).Magnitude
		if dist > F.espLootDist then return end

		local worth = nodeValue(node)
		if worth < F.espMinPrice then return end
		if nodeBestRarity(node) < F.espMinRarity then return end

		local col = colOverride or RARITY[math.clamp(nodeBestRarity(node) + 1, 1, 6)]
		local text = nodeName(node)
		if worth > 0 then text = text .. "  $" .. tostring(math.floor(worth)) end
		text = text .. "  " .. tostring(math.floor(dist)) .. "m"
		espText(p.Position + Vector3.new(0, 1.6, 0), text, col)
	end

	for _, node in CollectionService:GetTagged("RRLootNode") do
		local def = nodeDef(node)
		if node:GetAttribute("RRDeathBag") then
			if F.espBags then handle(node, Color3.fromRGB(255, 120, 120)) end
		elseif def and def.container then
			if F.espContainers then handle(node, Color3.fromRGB(255, 200, 90)) end
		elseif F.espLoot then
			handle(node)
		end
	end

	if F.espLoot then
		for _, node in CollectionService:GetTagged("RRPickup") do handle(node) end
	end

	if F.espCargo then
		for _, tag in { "RRCargoTrunk", "RRCargoVan", "RRTrunkOpen" } do
			for _, node in CollectionService:GetTagged(tag) do
				if node:GetAttribute("RRCargo") ~= nil then
					handle(node, Color3.fromRGB(255, 220, 80))
				end
			end
		end
	end

	if F.espCollection then
		for _, node in CollectionService:GetTagged("RRLootNode") do
			if nodeBestRarity(node) >= 4 then handle(node, Color3.fromRGB(255, 120, 255)) end
		end
	end
end

RunService.RenderStepped:Connect(function()
	if unloaded then return end
	bumpVis()
	if not (F.silentAim or F.aimbot or F.autoShoot) then
		Target = nil
	else
		Target = pickTarget()
	end

	pcall(updateChams)

	if not Draw then return end
	if not (F.espPlayers or F.espRole or F.espLoot or F.espBags or F.espContainers or F.espCargo or F.espCollection) then
		if Draw.used > 0 or #Draw.pool > 0 then
			for _, o in Draw.pool do o.Visible = false end
			Draw.used = 0
		end
		return
	end
	Draw.reset()
	pcall(drawPlayers)
	pcall(drawLoot)
	Draw.flush()
end)

-- ───────────────────────────── loot automation ─────────────────────────────
task.spawn(function()
	while not unloaded do
		task.wait(0.4)
		if (F.autoLoot or F.autoBags) and alive() and Inventory then
			local myRoot = root()
			if myRoot then
				for _, node in CollectionService:GetTagged("RRLootNode") do
					local p = partOf(node)
					if p and (p.Position - myRoot.Position).Magnitude <= F.autoLootRange then
						local isBag = node:GetAttribute("RRDeathBag")
						local def = nodeDef(node)
						local isBox = def and def.container ~= nil
						local want = (isBag and F.autoBags) or (isBox and F.autoLoot)
						if want and nodeBestRarity(node) >= F.autoLootRarity then
							pcall(function() Inventory:FireServer("takeall", node) end)
							task.wait(0.15)
						end
					end
				end
			end
		end
	end
end)

local function refillPouch()
	if not (Loot and Inventory) then return end
	local items, n = decodeInv("RRInv")
	local pockets = Loot.pockets and Loot.pockets(LP) or 3
	local pItems = decodeInv("RRPockets")
	local filled = {}
	for i = 1, pockets do
		if pItems[i] then filled[i] = true end
	end
	for slot = 1, (n or 0) do
		if items[slot] then
			for p = 1, pockets do
				if not filled[p] then
					filled[p] = true
					pcall(function() Inventory:FireServer("pocket", slot, p) end)
					task.wait(0.12)
					break
				end
			end
		end
	end
end

task.spawn(function()
	while not unloaded do
		task.wait(4)
		if F.autoRefill and alive() then pcall(refillPouch) end
	end
end)

local lastGear = 0
task.spawn(function()
	while not unloaded do
		task.wait(0.35)
		if (F.autoHeal or F.autoArmor) and alive() and Inventory and Loot and not seatPart() then
			local now = os.clock()
			if now - lastGear >= F.gearDelay then
				local h = hum()
				local items = decodeInv("RRInv")
				local curArmor = LP:GetAttribute("RRArmor") or 0
				local maxArmor = LP:GetAttribute("RRArmorMax") or 0
				local needArmor = F.autoArmor and maxArmor > 0 and curArmor < maxArmor
				local needHeal = F.autoHeal and h.Health < h.MaxHealth

				for slot, id in items do
					local it = Loot.ITEMS[id]
					if it then
						local want = (needHeal and it.kind == "medicine") or (needArmor and it.kind == "plate")
						if want then
							pcall(function() Inventory:FireServer("use", "bag", slot) end)
							if F.instantGear then
								task.delay(0.05, function()
									pcall(function() Inventory:FireServer("used") end)
								end)
							end
							lastGear = now
							break
						end
					end
				end
			end
		end
	end
end)

-- ───────────────────────────── movement / vehicle loops ─────────────────────────────
RunService.Stepped:Connect(function()
	if unloaded or not alive() then return end

	if F.noclip then
		local c = char()
		if c then
			for _, p in c:GetDescendants() do
				if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
			end
		end
	end

	local h = hum()
	if h and not seatPart() then
		if F.speed then
			h.WalkSpeed = F.speedValue
		elseif F.speedRestored == nil then
			F.speedRestored = true
		elseif h.WalkSpeed ~= 16 then
			h.WalkSpeed = 16
		end
	end

	if F.upsideDown then
		local r = root()
		if r then
			local pos = r.Position
			r.CFrame = CFrame.new(pos, pos + r.CFrame.LookVector) * CFrame.Angles(0, 0, math.pi)
		end
	end
end)

RunService.Heartbeat:Connect(function()
	if unloaded or not alive() then return end
	local seat = seatPart()
	if not seat then return end
	local model = carModel()
	local chassis = model and (model:FindFirstChild("Chassis") or model:FindFirstChildWhichIsA("BasePart", true))
	if not (chassis and chassis:IsA("BasePart")) then return end

	if F.carBoost then
		local v = chassis.AssemblyLinearVelocity
		if Vector3.new(v.X, 0, v.Z).Magnitude > 2 then
			local mult = F.carBoostMult
			if F.fastReverse then
				local fwd = chassis.CFrame.LookVector
				local along = v:Dot(fwd)
				if along < 0 then mult = math.max(mult, F.reverseMult or 2) end
			end
			pcall(function()
				chassis.AssemblyLinearVelocity = Vector3.new(v.X * mult, v.Y, v.Z * mult)
			end)
		end
	end

	if F.heliBoost and model:GetAttribute("RRHeliName") then
		local v = chassis.AssemblyLinearVelocity
		if v.Magnitude > 1 then
			pcall(function() chassis.AssemblyLinearVelocity = v * F.heliBoostMult end)
		end
	end
end)

task.spawn(function()
	while not unloaded do
		task.wait(1)
		if F.autoGate and BollardsRS then
			pcall(function() BollardsRS:FireServer() end)
		end
	end
end)

-- ───────────────────────────── camera ─────────────────────────────
local freecamConn, freecamCF

local function stopFreecam()
	if freecamConn then freecamConn:Disconnect() freecamConn = nil end
	cam().CameraType = Enum.CameraType.Custom
	local h = hum()
	if h then cam().CameraSubject = h end
end

local function startFreecam()
	stopFreecam()
	cam().CameraType = Enum.CameraType.Scriptable
	freecamCF = cam().CFrame
	freecamConn = RunService.RenderStepped:Connect(function(dt)
		local speed = (UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and 140 or 45) * dt
		local move = Vector3.zero
		if UserInputService:IsKeyDown(Enum.KeyCode.W) then move = move + freecamCF.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.S) then move = move - freecamCF.LookVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.D) then move = move + freecamCF.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.A) then move = move - freecamCF.RightVector end
		if UserInputService:IsKeyDown(Enum.KeyCode.E) then move = move + Vector3.yAxis end
		if UserInputService:IsKeyDown(Enum.KeyCode.Q) then move = move - Vector3.yAxis end
		freecamCF = freecamCF + move * speed
		local d = UserInputService:GetMouseDelta()
		if d.Magnitude > 0 then
			freecamCF = freecamCF * CFrame.Angles(math.rad(-d.Y * 0.25), math.rad(-d.X * 0.25), 0)
		end
		cam().CFrame = freecamCF
	end)
end

-- ───────────────────────────── actions ─────────────────────────────
local function unstuck()
	local r = root()
	if r then
		r.CFrame = r.CFrame + Vector3.new(0, 6, 0)
		note("Movement", "Nudged up 6 studs.")
	end
end

local function respawn()
	if CharacterEvent then
		pcall(function() CharacterEvent:FireServer("respawn", "home") end)
		note("Player", "Respawn requested.")
	end
end

local function goHome()
	if CharacterEvent then
		pcall(function() CharacterEvent:FireServer("respawn", "home") end)
		note("Travel", "Heading back to Looty Sands.")
	end
end

local function safeExit()
	local m = carModel()
	local chassis = m and m:FindFirstChild("Chassis")
	if chassis and chassis:IsA("BasePart") then
		pcall(function() chassis.AssemblyLinearVelocity = Vector3.zero end)
	end
	if m and CarAction then
		pcall(function() CarAction:FireServer("exit", m) end)
	end
	note("Vehicles", "Exited safely.")
end

local function sortBag()
	if not (Inventory and Loot) then return end
	local items, n = decodeInv("RRInv")
	local list = {}
	for slot = 1, (n or 0) do
		local id = items[slot]
		local it = id and Loot.ITEMS[id]
		if it then
			table.insert(list, { slot = slot, group = it.group or "zzz", value = it.value or 0 })
		end
	end
	table.sort(list, function(a, b)
		if a.group == b.group then return a.value > b.value end
		return a.group < b.group
	end)
	for i, e in list do
		if e.slot ~= i then
			pcall(function() Inventory:FireServer("move", e.slot, i) end)
			task.wait(0.1)
		end
	end
	note("Loot", "Bag sorted.")
end

local function bagReport()
	if not Loot then return "Loot module unavailable." end
	local items, n = decodeInv("RRInv")
	local lines, total = {}, 0
	for slot = 1, (n or 0) do
		local id = items[slot]
		local it = id and Loot.ITEMS[id]
		if it then
			total = total + (it.value or 0)
			table.insert(lines, string.format("%02d  %s  $%s", slot, it.name, tostring(it.value or 0)))
		end
	end
	table.insert(lines, string.format("— %d items, $%s", #lines, tostring(total)))
	return table.concat(lines, "\n")
end

local function whereToFind(itemId)
	if not Loot then return "no data" end
	local it = Loot.ITEMS[itemId]
	if not it then return "unknown item id" end
	local hits = {}
	for nodeId, def in Loot.NODES do
		if def.fixed == itemId then
			table.insert(hits, nodeId)
		elseif def.groups and it.group and def.groups[it.group] then
			table.insert(hits, nodeId)
		end
	end
	if #hits == 0 then return "no spawn node" end
	return table.concat(hits, ", ")
end

-- ───────────────────────────── UI ─────────────────────────────
local window = Rayfield:CreateWindow({
	name = "RapWare Hub",
	subtitle = "Rob Rush",
	sidebarLayout = true,
	theme = "cobalt",
	configuration = { autoSave = true, autoLoad = true, fileName = "RapWareRobRush" },
})

-- Combat
local combat = window:CreateTab({ name = "Combat" })
combat:CreateSection({ name = "Aim" })

combat:CreateToggle({ name = "Silent Aim", description = "Rewrites shot hit data onto the closest target.",
	flag = "SilentAim", value = true, callback = function(v) F.silentAim = v end })

combat:CreateToggle({ name = "Aimbot", description = "Feeds targets to the game's aim channel.",
	flag = "Aimbot", callback = function(v) F.aimbot = v end })

combat:CreateToggle({ name = "Visible Only", description = "Ignore targets behind walls.",
	flag = "VisibleOnly", callback = function(v) F.visibleOnly = v end })

combat:CreateToggle({ name = "Silent Aim Wall Check", description = "Skip the silent-aim rewrite when the target is behind a wall.",
	flag = "SilentWallCheck", callback = function(v) F.silentWallCheck = v end })

combat:CreateSlider({ name = "Aim FOV", range = { 20, 800 }, increment = 10, value = 220,
	flag = "AimFov", callback = function(v) F.aimFov = v end })

combat:CreateSlider({ name = "Aim Range", range = { 50, 800 }, increment = 10, value = 350,
	flag = "AimRange", callback = function(v) F.aimRange = v end })

combat:CreateSection({ name = "Fire" })

combat:CreateToggle({ name = "Auto Shoot", flag = "AutoShoot",
	callback = function(v) F.autoShoot = v end })

combat:CreateToggle({ name = "Auto Shoot Only Visible", flag = "AutoShootVis", value = true,
	callback = function(v) F.autoShootVisible = v end })

combat:CreateToggle({ name = "Full Auto All Guns", description = "Fires continuously while left mouse is held.",
	flag = "FullAuto", callback = function(v) F.fullAuto = v end })

combat:CreateSlider({ name = "Fire Rate (CPS)", range = { 2, 60 }, increment = 1, value = 20,
	flag = "FireRate", callback = function(v) F.autoShootRate = v end })

combat:CreateSection({ name = "Gun Settings" })

combat:CreateToggle({ name = "No Recoil", flag = "NoRecoil", value = true,
	callback = function(v) F.noRecoil = v applyFeel() end })

combat:CreateToggle({ name = "No Camera Shake", flag = "NoShake", value = true,
	callback = function(v) F.noShake = v applyFeel() end })

combat:CreateToggle({ name = "No Spread", flag = "NoSpread",
	callback = function(v) F.noSpread = v applyFeel() end })

combat:CreateToggle({ name = "Instant Reload", flag = "InstantReload",
	callback = function(v) F.instantReload = v end })

combat:CreateToggle({ name = "Rapid Fire", flag = "RapidFire",
	callback = function(v) F.rapidFire = v applyConfig() end })

combat:CreateSlider({ name = "Rapid Fire Multiplier", range = { 1, 4 }, increment = 0.5, value = 2,
	flag = "RapidMult", callback = function(v) F.rapidMult = v applyConfig() end })

combat:CreateToggle({ name = "No Fall Damage", flag = "NoFall", value = true,
	callback = function(v) F.noFall = v end })

applyFeel()

-- ESP
local espTab = window:CreateTab({ name = "ESP" })
espTab:CreateSection({ name = "Players" })

espTab:CreateToggle({ name = "Player ESP", flag = "EspPlayers",
	callback = function(v) F.espPlayers = v F.espAny = true end })

espTab:CreateDropdown({ name = "Box Style", description = "Corner brackets, full outline, or filled overlay.",
	options = { "Corner", "Outline", "Filled" }, value = "Corner", flag = "BoxStyle",
	callback = function(sel) F.boxStyle = sel end })
F.boxStyle = "Corner"

espTab:CreateSlider({ name = "Box Thickness", range = { 1, 4 }, increment = 1, value = 1,
	flag = "BoxThickness", callback = function(v) F.boxThickness = v end })
F.boxThickness = 1

espTab:CreateToggle({ name = "Box Fill", description = "Faint tint inside the box.", flag = "BoxFill",
	callback = function(v) F.boxFill = v end })

espTab:CreateToggle({ name = "Health Bar", description = "Vertical bar left of the box.", flag = "EspHealthBar",
	value = true, callback = function(v) F.espHealthBar = v end })
F.espHealthBar = true

espTab:CreateToggle({ name = "Snaplines", description = "Line from screen bottom to each player.", flag = "EspSnapline",
	callback = function(v) F.espSnapline = v end })

espTab:CreateToggle({ name = "Health / Distance", flag = "EspHealth", value = true,
	callback = function(v) F.espHealth = v end })

espTab:CreateToggle({ name = "Rich Value", description = "Appends carried dirty cash to labels.",
	flag = "RichValue", callback = function(v) F.richValue = v end })

espTab:CreateToggle({ name = "Hide Names", flag = "HideNames",
	callback = function(v) F.hideNames = v end })

espTab:CreateToggle({ name = "Role ESP", description = "Prints POLICE / CRIMINAL / CIVILIAN above each player.",
	flag = "EspRole", callback = function(v) F.espRole = v end })

espTab:CreateToggle({ name = "Role Colors", description = "Blue = Police, red = Criminal, grey = Civilian.",
	flag = "RoleColor", value = true, callback = function(v) F.roleColor = v end })
F.roleColor = true

espTab:CreateDropdown({ name = "Role Filter", description = "Only draw the roles ticked here.",
	multiSelect = true, options = { "Civilian", "Criminal", "Police" },
	value = { "Civilian", "Criminal", "Police" }, flag = "RoleFilter",
	callback = function(sel)
		local set = {}
		for _, r in sel do set[r] = true end
		roleFilter = set
		F.roleFilterOn = #sel > 0
	end })

espTab:CreateToggle({ name = "Hide Civilians", description = "Skip every Civilian on the list.",
	flag = "HideCivs", callback = function(v)
		roleFilter.Civilian = not v
		F.roleFilterOn = true
	end })

espTab:CreateToggle({ name = "Chams", description = "Highlights each player model. Colour changes when walled.",
	flag = "Chams", callback = function(v)
		F.chams = v
		if not v then destroyChams() end
	end })

espTab:CreateSlider({ name = "Chams Fill", range = { 0, 1 }, increment = 0.05, value = 0.55,
	flag = "ChamsFill", callback = function(v) F.chamsFill = v end })
F.chamsFill = 0.55

espTab:CreateDropdown({ name = "Chams Wall Style", description = "Colour used while the player is behind geometry.",
	options = { "Dim", "White", "Magenta", "Cyan" }, value = "Dim", flag = "ChamsWallStyle",
	callback = function(sel) F.chamsWallStyle = sel end })
F.chamsWallStyle = "Dim"

espTab:CreateToggle({ name = "Wall Check", description = "Only draw players you can actually see.",
	flag = "EspWallCheck", callback = function(v) F.espWallCheck = v end })

espTab:CreateToggle({ name = "Dim Hidden", description = "Draw walled players dark instead of hiding them.",
	flag = "EspDimHidden", callback = function(v) F.espDimHidden = v end })

espTab:CreateSlider({ name = "Player Distance", range = { 50, 3000 }, increment = 50, value = 1500,
	flag = "EspPlayerDist", callback = function(v) F.espPlayerDist = v end })

espTab:CreateSection({ name = "Loot" })

espTab:CreateToggle({ name = "Loot ESP", flag = "EspLoot",
	callback = function(v) F.espLoot = v F.espAny = true end })

espTab:CreateToggle({ name = "Death Bags", flag = "EspBags",
	callback = function(v) F.espBags = v F.espAny = true end })

espTab:CreateToggle({ name = "Containers", flag = "EspContainers",
	callback = function(v) F.espContainers = v F.espAny = true end })

espTab:CreateToggle({ name = "Cargo", flag = "EspCargo",
	callback = function(v) F.espCargo = v F.espAny = true end })

espTab:CreateToggle({ name = "Collection ESP", description = "High-rarity loot nodes only.",
	flag = "EspCollection", callback = function(v) F.espCollection = v end })

espTab:CreateSlider({ name = "Loot Distance", range = { 20, 1500 }, increment = 10, value = 400,
	flag = "EspLootDist", callback = function(v) F.espLootDist = v end })

espTab:CreateSlider({ name = "Min Price", range = { 0, 200000 }, increment = 500, value = 0,
	flag = "EspMinPrice", callback = function(v) F.espMinPrice = v end })

espTab:CreateSlider({ name = "Min Rarity", range = { 0, 5 }, increment = 1, value = 0,
	flag = "EspMinRarity", callback = function(v) F.espMinRarity = v end })

espTab:CreateSection({ name = "Display" })

espTab:CreateSlider({ name = "Text Size", range = { 8, 28 }, increment = 1, value = 14,
	flag = "EspTextSize", callback = function(v) F.espTextSize = v end })

espTab:CreateToggle({ name = "FPS Boost", flag = "FpsBoost",
	callback = function(v)
		pcall(function()
			if v then
				Lighting.GlobalShadows = false
				Lighting.FogEnd = 1e5
				settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
			else
				Lighting.GlobalShadows = true
				settings().Rendering.QualityLevel = Enum.QualityLevel.Level10
			end
		end)
	end })

-- Loot
local lootTab = window:CreateTab({ name = "Loot" })
lootTab:CreateSection({ name = "Automation" })

lootTab:CreateToggle({ name = "Auto Loot Death Bags", flag = "AutoBags",
	callback = function(v) F.autoBags = v end })

lootTab:CreateToggle({ name = "Auto Loot Boxes", flag = "AutoLoot",
	callback = function(v) F.autoLoot = v end })

lootTab:CreateSlider({ name = "Auto Loot Range", range = { 4, 40 }, increment = 1, value = 12,
	flag = "AutoLootRange", callback = function(v) F.autoLootRange = v end })

lootTab:CreateSlider({ name = "Auto Loot Min Rarity", range = { 0, 5 }, increment = 1, value = 0,
	flag = "AutoLootRarity", callback = function(v) F.autoLootRarity = v end })

lootTab:CreateToggle({ name = "Auto Refill Pouch", flag = "AutoRefill",
	callback = function(v) F.autoRefill = v end })

lootTab:CreateButton({ name = "Fill Pouch Now",
	callback = function() pcall(refillPouch) note("Loot", "Pouch filled.") end })

lootTab:CreateSection({ name = "Bag" })

lootTab:CreateButton({ name = "Sort Bag", callback = function() pcall(sortBag) end })

lootTab:CreateSection({ name = "Gear" })

lootTab:CreateToggle({ name = "Auto Heal", flag = "AutoHeal",
	callback = function(v) F.autoHeal = v end })

lootTab:CreateToggle({ name = "Auto Armor Plate", flag = "AutoArmor",
	callback = function(v) F.autoArmor = v end })

lootTab:CreateSlider({ name = "Gear Delay (s)", range = { 0.5, 6 }, increment = 0.1, value = 2.4,
	flag = "GearDelay", callback = function(v) F.gearDelay = v end })

lootTab:CreateToggle({ name = "Instant Gear", description = "Completes the plate/medicine animation immediately.",
	flag = "InstantGear", callback = function(v) F.instantGear = v end })

lootTab:CreateSection({ name = "Inventory Viewer" })

local invText = lootTab:CreateText({ name = "Bag", text = "Press refresh." })

lootTab:CreateButton({ name = "Refresh Inventory",
	callback = function()
		local ok, out = pcall(bagReport)
		invText:Set(ok and out or "error")
	end })

lootTab:CreateInput({ name = "Where To Find", placeholder = "item id, e.g. ring_3",
	callback = function(text)
		if text and text ~= "" then note("Where To Find", text .. " → " .. whereToFind(text), 8) end
	end })

-- Player
local playerTab = window:CreateTab({ name = "Player" })
playerTab:CreateSection({ name = "Movement" })

playerTab:CreateToggle({ name = "Speed Boost", flag = "Speed",
	callback = function(v) F.speed = v F.speedRestored = nil end })

playerTab:CreateSlider({ name = "Walk Speed", range = { 16, 120 }, increment = 2, value = 32,
	flag = "SpeedValue", callback = function(v) F.speedValue = v end })

playerTab:CreateToggle({ name = "Noclip", description = "Server may pull you back through walls.",
	flag = "Noclip", callback = function(v) F.noclip = v end })

playerTab:CreateToggle({ name = "Upside Down", flag = "UpsideDown",
	callback = function(v) F.upsideDown = v end })

playerTab:CreateButton({ name = "Unstuck", callback = unstuck })
playerTab:CreateSection({ name = "Character" })
playerTab:CreateButton({ name = "Instant Respawn", callback = respawn })

-- Vehicles
local vehTab = window:CreateTab({ name = "Vehicles" })
vehTab:CreateSection({ name = "Boost" })

vehTab:CreateToggle({ name = "Car Boost", description = "Above 1.5x the server may eject you.",
	flag = "CarBoost", callback = function(v) F.carBoost = v end })

vehTab:CreateSlider({ name = "Car Boost Multiplier", range = { 1, 3 }, increment = 0.1, value = 1.5,
	flag = "CarBoostMult", callback = function(v) F.carBoostMult = v end })

vehTab:CreateToggle({ name = "Fast Reverse", description = "Applies the boost multiplier in reverse too.",
	flag = "FastReverse", callback = function(v) F.fastReverse = v end })

vehTab:CreateToggle({ name = "Heli Boost", flag = "HeliBoost",
	callback = function(v) F.heliBoost = v end })

vehTab:CreateSlider({ name = "Heli Boost Multiplier", range = { 1, 3 }, increment = 0.1, value = 1.5,
	flag = "HeliBoostMult", callback = function(v) F.heliBoostMult = v end })

vehTab:CreateSection({ name = "Utility" })
vehTab:CreateButton({ name = "Safe Car Exit", callback = safeExit })

vehTab:CreateToggle({ name = "Auto Open / Close Gate", flag = "AutoGate",
	callback = function(v) F.autoGate = v end })

-- Camera
local camTab = window:CreateTab({ name = "Camera" })
camTab:CreateSection({ name = "View" })

camTab:CreateToggle({ name = "Freecam", description = "WASD move, Q/E down/up, Shift faster.",
	flag = "Freecam", callback = function(v)
		if v then startFreecam() else stopFreecam() end
	end })

camTab:CreateInput({ name = "Spectate Player", placeholder = "username",
	callback = function(text)
		local plr = text and Players:FindFirstChild(text)
		local h = plr and plr.Character and plr.Character:FindFirstChildOfClass("Humanoid")
		if h then
			cam().CameraType = Enum.CameraType.Custom
			cam().CameraSubject = h
			note("Camera", "Spectating " .. plr.Name)
		else
			note("Camera", "Player not found.")
		end
	end })

camTab:CreateButton({ name = "Stop Spectate", callback = stopFreecam })

-- Settings
local setTab = window:CreateTab({ name = "Settings" })
setTab:CreateSection({ name = "Config" })

setTab:CreateButton({ name = "Export Config",
	callback = function()
		local ok = pcall(function() window:Save() end)
		note("Config", ok and "Saved." or "Save failed.")
	end })

setTab:CreateButton({ name = "Import Config",
	callback = function()
		local ok = pcall(function() window:Load() end)
		note("Config", ok and "Loaded." or "Load failed.")
	end })

setTab:CreateButton({ name = "Back to Looty Sands", callback = goHome })

setTab:CreateSection({ name = "Interface" })

setTab:CreateToggle({ name = "Auto Close UI", description = "Hides the menu when you move.",
	flag = "AutoClose", callback = function(v) F.autoClose = v end })

local uiShown = true
local lastKey = 0

-- the game re-locks the mouse every frame while armed, which hides the cursor.
-- raising RRMenuOpen is what the game's own menus do to hand the pointer back.
local function releaseMouse(on)
	pcall(function()
		LP:SetAttribute("RRMenuOpen", on or nil)
		if on then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			UserInputService.MouseIconEnabled = true
		end
	end)
end

local function setShown(v)
	uiShown = v
	if v then window:Show() else window:Hide() end
	releaseMouse(v)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or not F.autoClose or not uiShown then return end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.W or kc == Enum.KeyCode.A or kc == Enum.KeyCode.S or kc == Enum.KeyCode.D then
		pcall(setShown, false)
	end
end)

-- the game re-locks the pointer every frame while armed; hold it open while the menu is up.
-- RenderStepped, not a timed loop, because the game's lock runs per frame too.
setTab:CreateToggle({ name = "Keep Cursor Visible", description = "Fights the game's per-frame mouse lock while the menu is open.",
	flag = "KeepCursor", value = true, callback = function(v) F.keepCursor = v end })
F.keepCursor = true

setTab:CreateToggle({ name = "Draw Cursor", description = "Paints our own cursor, so it shows even when Roblox hides it.",
	flag = "DrawCursor", value = true, callback = function(v)
		F.drawCursor = v
		if not v and fakeCursor then fakeCursor.Visible = false end
	end })
F.drawCursor = true

local fakeCursor
if Draw then
	local ok, cur = pcall(function() return Drawing.new("Triangle") end)
	if ok then
		fakeCursor = cur
		fakeCursor.Thickness = 1
		fakeCursor.Filled = true
		fakeCursor.Color = Color3.fromRGB(255, 255, 255)
		fakeCursor.Transparency = 0.15
		fakeCursor.Visible = false
	end
end

local function updateCursor()
	if not fakeCursor then return end
	if unloaded or not uiShown or not F.drawCursor then
		if fakeCursor.Visible then fakeCursor.Visible = false end
		return
	end
	local m = UserInputService:GetMouseLocation()
	local x, y = m.X, m.Y
	fakeCursor.PointA = Vector2.new(x, y)
	fakeCursor.PointB = Vector2.new(x, y + 20)
	fakeCursor.PointC = Vector2.new(x + 13, y + 14)
	fakeCursor.Visible = true
end

RunService.RenderStepped:Connect(function()
	pcall(updateCursor)
	if unloaded or not uiShown or not F.keepCursor then return end
	pcall(function()
		if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
		if not UserInputService.MouseIconEnabled then
			UserInputService.MouseIconEnabled = true
		end
		if LP:GetAttribute("RRMenuOpen") ~= true then
			LP:SetAttribute("RRMenuOpen", true)
		end
	end)
end)

setTab:CreateKeybind({ name = "UI Toggle Key", value = ToggleKey, flag = "UiKey",
	callback = function(key)
		if unloaded then return end
		local now = os.clock()
		if now - lastKey < 0.3 then return end
		lastKey = now
		ToggleKey = key
		pcall(setShown, not uiShown)
	end })

setTab:CreateButton({ name = "Unload",
	callback = function()
		unloaded = true
		F.espPlayers, F.espLoot, F.espBags = false, false, false
		F.espContainers, F.espCargo, F.espCollection = false, false, false
		restoreFeel()
		destroyChams()
		releaseMouse(false)
		if fakeCursor then pcall(function() fakeCursor:Remove() end) fakeCursor = nil end
		if Config then
			for name, def in Config do
				local o = cfgOrig[name]
				if o and type(def) == "table" then
					def.rpm, def.mode = o.rpm, o.mode
				end
			end
		end
		pcall(stopFreecam)
		if oldNamecall then pcall(function() hookmetamethod(game, "__namecall", oldNamecall) end) end
		pcall(function() window:Unload() end)
	end })

note("RapWare Hub", "Loaded. " .. ToggleKey.Name .. " toggles the menu.", 6)
