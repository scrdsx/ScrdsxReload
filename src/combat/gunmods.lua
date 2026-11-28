-- Gun + movement mods: no recoil, no spread, no camera shake, infinite stamina.
-- Built from reload_report (2026-11-28):
--   ReplicatedStorage.Weapons.WeaponData   per gun { Recoil = {...}, Bloom = {...}, Handling, Fire, Damage, ... }
--                                          -> zero every number in Recoil (no recoil) and Bloom (no spread); originals kept
--   ReplicatedStorage.Weapons.ClientState  live state shared by the client scripts: Spread (current spread, 0.72 when seen),
--                                          StaminaMax = 150 -> Spread pinned to 0, any Stamina key pinned to StaminaMax
--   camera effect tables { cf, fov, kick, punch, shake } (two of them, fov 55 / 70) -> kick (camera recoil) and punch/shake zeroed
--   viewmodel table { kickInit, kickX, kickV, ... } -> gun kick zeroed
-- Keys that act as a speed / time / rate are never zeroed (the game divides by them).
-- UNVERIFIED in game: whether ClientState holds the stamina number (MovementClient / RollClient / BreathingClient all read a
-- "Stamina" key, ClientState has StaminaMax; the dump cut the table before the rest of its keys). If it is not there,
-- a heap scan for other tables with a Stamina key is the fallback. Status shows what was hooked.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer

local Mods = { NoRecoil = false, NoSpread = false, NoShake = false, InfStamina = false, Info = "idle" }

local SKIP = { "speed", "time", "recover", "rate", "duration", "damp", "delay", "return", "decay", "smooth" }
local function has(s, list) for _, w in ipairs(list) do if s:find(w, 1, true) then return true end end return false end
local function zeroOf(v)
	local tv = typeof(v)
	if tv == "number" then return 0 end
	if tv == "Vector3" then return Vector3.zero end
	if tv == "Vector2" then return Vector2.zero end
	if tv == "NumberRange" then return NumberRange.new(0) end
	return nil
end
local function set(t, k, v)
	if isreadonly and setreadonly then
		local ok, ro = pcall(isreadonly, t)
		if ok and ro then pcall(setreadonly, t, false) end
	end
	pcall(function() rawset(t, k, v) end)
end

local function req(name)
	local w = RS:FindFirstChild("Weapons")
	local m = w and w:FindFirstChild(name)
	if not (m and m:IsA("ModuleScript")) then return nil end
	local ok, r = pcall(require, m)
	return (ok and type(r) == "table") and r or nil
end

local WeaponData, ClientState
local camFx, viewmodels, stamTables = {}, {}, {}
local orig = {} -- { t, k, v } for WeaponData edits

-- zero every number in a Recoil / Bloom table (one level of nesting too), remembering the originals
local function zeroTable(t, depth)
	for k, v in next, t do
		if type(k) == "string" and not has(k:lower(), SKIP) then
			local z = zeroOf(v)
			if z ~= nil and v ~= z then
				orig[#orig + 1] = { t = t, k = k, v = v }
				set(t, k, z)
			elseif type(v) == "table" and depth < 2 then
				zeroTable(v, depth + 1)
			end
		end
	end
end
local function restoreAll()
	for i = #orig, 1, -1 do local o = orig[i]; set(o.t, o.k, o.v) end
	table.clear(orig)
end
local function applyWeaponData()
	restoreAll()
	if not WeaponData then return end
	for _, gun in pairs(WeaponData) do
		if type(gun) == "table" then
			if Mods.NoRecoil and type(gun.Recoil) == "table" then zeroTable(gun.Recoil, 0) end
			if Mods.NoSpread and type(gun.Bloom) == "table" then zeroTable(gun.Bloom, 0) end
		end
	end
end

-- live tables the client scripts keep (only reachable through the Lua heap)
local function scanHeap()
	table.clear(camFx); table.clear(viewmodels); table.clear(stamTables)
	if not getgc then return end
	local ok, gc = pcall(getgc, true)
	if not ok then return end
	for _, t in ipairs(gc) do
		if type(t) == "table" and t ~= ClientState then
			if rawget(t, "fov") ~= nil and rawget(t, "shake") ~= nil and rawget(t, "punch") ~= nil then
				camFx[#camFx + 1] = t
			elseif rawget(t, "kickInit") ~= nil then
				viewmodels[#viewmodels + 1] = t
			elseif type(rawget(t, "Stamina")) == "number" then
				stamTables[#stamTables + 1] = t
			end
		end
	end
end

local function stamKeys(t)
	local keys = {}
	for k, v in next, t do
		if type(k) == "string" and type(v) == "number" then
			local lk = k:lower()
			if lk:find("stamina", 1, true) and not has(lk, { "max", "drain", "cost", "regen", "rate", "delay", "edrink" }) then keys[#keys + 1] = k end
		end
	end
	return keys
end

local function anyOn() return Mods.NoRecoil or Mods.NoSpread or Mods.NoShake or Mods.InfStamina end
local function refresh()
	WeaponData = WeaponData or req("WeaponData")
	ClientState = ClientState or req("ClientState")
	applyWeaponData()
	pcall(scanHeap)
	local stam = ClientState and #stamKeys(ClientState) or 0
	Mods.Info = ("guns %s · state %s · cam %d · vm %d · stamina %s"):format(WeaponData and "ok" or "missing", ClientState and "ok" or "missing",
		#camFx, #viewmodels, stam > 0 and "state" or (#stamTables > 0 and (#stamTables .. " tbl") or "not found"))
end

local pending = false
local function rescan(delay)
	if pending or not anyOn() then return end
	pending = true
	task.delay(delay or 0, function()
		pending = false
		if anyOn() then local ok, err = pcall(refresh); if not ok then Mods.Info = "error"; warn("[gunmods] " .. tostring(err)) end end
	end)
end

-- every frame: pin the live values
local function pin()
	if Mods.NoSpread and ClientState and type(rawget(ClientState, "Spread")) == "number" then set(ClientState, "Spread", 0) end
	if Mods.NoRecoil or Mods.NoShake then
		for _, t in ipairs(camFx) do
			if Mods.NoRecoil and type(rawget(t, "kick")) == "number" then rawset(t, "kick", 0) end
			if Mods.NoShake then
				if type(rawget(t, "shake")) == "number" then rawset(t, "shake", 0) end
				if type(rawget(t, "punch")) == "number" then rawset(t, "punch", 0) end
			end
		end
	end
	if Mods.NoRecoil then
		for _, t in ipairs(viewmodels) do
			if type(rawget(t, "kickX")) == "number" then rawset(t, "kickX", 0) end
			if type(rawget(t, "kickV")) == "number" then rawset(t, "kickV", 0) end
		end
	end
	if Mods.InfStamina then
		local mx = ClientState and rawget(ClientState, "StaminaMax")
		mx = type(mx) == "number" and mx or 150
		if ClientState then for _, k in ipairs(stamKeys(ClientState)) do if rawget(ClientState, k) < mx then set(ClientState, k, mx) end end end
		for _, t in ipairs(stamTables) do
			local m = rawget(t, "StaminaMax") or rawget(t, "MaxStamina") or mx
			if type(m) == "number" and rawget(t, "Stamina") < m then rawset(t, "Stamina", m) end
		end
	end
end

local bound, conns = nil, {}
local function hookChar(c)
	rescan(1.5)
	conns[#conns + 1] = c.ChildAdded:Connect(function(t) if t:IsA("Tool") then rescan(0.3) end end)
end

function Mods.Set(name, v)
	Mods[name] = v
	if anyOn() then
		if not bound then
			bound = "SReloadMods" .. math.random(1e5, 9e5)
			-- before the camera step (game scripts apply recoil around it) and again on Heartbeat
			RunService:BindToRenderStep(bound, Enum.RenderPriority.First.Value, function() pcall(pin) end)
			conns[#conns + 1] = RunService.Heartbeat:Connect(function() pcall(pin) end)
			if lp.Character then hookChar(lp.Character) end
			conns[#conns + 1] = lp.CharacterAdded:Connect(hookChar)
		end
		rescan(0)
	else
		restoreAll()
		Mods.Info = "idle"
	end
	if v == false then pcall(applyWeaponData) end -- put back what that mod changed
end

function Mods.Rescan() rescan(0) end

function Mods.Destroy()
	Mods.NoRecoil, Mods.NoSpread, Mods.NoShake, Mods.InfStamina = false, false, false, false
	restoreAll()
	if bound then pcall(function() RunService:UnbindFromRenderStep(bound) end); bound = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

return Mods
