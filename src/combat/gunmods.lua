-- Gun + movement mods: no recoil, no spread, no camera shake, infinite stamina.
-- Urban Reload keeps its gun and stamina numbers in client Lua tables (nothing about recoil or stamina is in the tool or
-- player attributes; the gun dump showed Ammo / MagSize / ReloadTime / Durability only). So this walks the Lua heap
-- (getgc) for tables whose keys name those values and rewrites them, keeping the originals so turning a mod off puts them back.
-- Keys that act as a speed / time / rate are left alone (zeroing them would divide by zero in the game's own code).
-- UNVERIFIED: which tables the game actually reads. reload_probe.lua lists every matching key it finds; Status shows hit counts.
-- A rescan runs on enable, on respawn and whenever a tool is equipped (gun configs are often built on equip).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer

local Mods = { NoRecoil = false, NoSpread = false, NoShake = false, InfStamina = false, Info = "idle" }

local CAT = {
	recoil = { "recoil", "kick" },
	spread = { "spread", "bloom", "inaccuracy", "deviation" },
	shake = { "shake", "sway" },
}
local SKIP = { "speed", "time", "recover", "rate", "duration", "damp", "delay", "return", "decay", "smooth" }
local function has(s, list) for _, w in ipairs(list) do if s:find(w, 1, true) then return true end end return false end
local function catOf(lk)
	if has(lk, SKIP) then return nil end
	for c, words in pairs(CAT) do if has(lk, words) then return c end end
	return nil
end
local function enabled(c)
	return (c == "recoil" and Mods.NoRecoil) or (c == "spread" and Mods.NoSpread) or (c == "shake" and Mods.NoShake)
end

local found = { recoil = {}, spread = {}, shake = {} } -- { t = table, k = key }
local orig = setmetatable({}, { __mode = "k" })     -- orig[t][k] = original value
local stamina = {}                                   -- { t, k, max }
local drains = {}                                    -- stamina cost / drain keys { t, k }

local function writable(t)
	if isreadonly and setreadonly then
		local ok, ro = pcall(isreadonly, t)
		if ok and ro then pcall(setreadonly, t, false) end
	end
end
local function set(t, k, v)
	writable(t)
	pcall(function() rawset(t, k, v) end)
end
local function remember(t, k)
	local o = orig[t]
	if not o then o = {}; orig[t] = o end
	if o[k] == nil then o[k] = rawget(t, k) end
end
local function zeroOf(v)
	local tv = typeof(v)
	if tv == "number" then return 0 end
	if tv == "Vector3" then return Vector3.zero end
	if tv == "Vector2" then return Vector2.zero end
	if tv == "NumberRange" then return NumberRange.new(0) end
	return nil
end

local function scan()
	if not getgc then Mods.Info = "executor has no getgc"; return end
	for _, l in pairs(found) do table.clear(l) end
	table.clear(stamina); table.clear(drains)
	local ok, gc = pcall(getgc, true)
	if not ok or type(gc) ~= "table" then Mods.Info = "getgc failed"; return end
	for _, t in ipairs(gc) do
		if type(t) == "table" then
			local n = 0
			local maxStam
			for k, v in next, t do
				n = n + 1
				if n > 300 then break end
				if type(k) == "string" then
					local lk = k:lower()
					if lk:find("stamina", 1, true) or lk == "energy" then
						if type(v) == "number" then
							if lk:find("max", 1, true) then
								maxStam = v
							elseif has(lk, { "drain", "cost", "use", "consum" }) then
								drains[#drains + 1] = { t = t, k = k }
							elseif not has(lk, { "regen", "rate", "delay", "recover", "min" }) then
								stamina[#stamina + 1] = { t = t, k = k }
							end
						end
					else
						local c = catOf(lk)
						if c then
							if zeroOf(v) ~= nil then
								found[c][#found[c] + 1] = { t = t, k = k }
							elseif type(v) == "table" then
								-- Recoil = { Up = 2, Side = .5 } style: every number inside counts
								for k2, v2 in next, v do
									if type(k2) == "string" and zeroOf(v2) ~= nil and not has(k2:lower(), SKIP) then
										found[c][#found[c] + 1] = { t = v, k = k2 }
									end
								end
							end
						end
					end
				end
			end
			if maxStam then
				for i = #stamina, 1, -1 do
					local s = stamina[i]
					if s.t ~= t then break end
					s.max = maxStam
				end
			end
		end
	end
	for _, s in ipairs(stamina) do
		if not s.max then local v = rawget(s.t, s.k); s.max = (type(v) == "number" and v > 0) and v or 100 end
	end
end

local function apply()
	for c, list in pairs(found) do
		local on = enabled(c)
		for _, e in ipairs(list) do
			if on then
				local z = zeroOf(rawget(e.t, e.k))
				if z ~= nil then remember(e.t, e.k); set(e.t, e.k, z) end
			else
				local o = orig[e.t]
				if o and o[e.k] ~= nil then set(e.t, e.k, o[e.k]); o[e.k] = nil end
			end
		end
	end
	for _, d in ipairs(drains) do
		if Mods.InfStamina then remember(d.t, d.k); set(d.t, d.k, 0)
		else local o = orig[d.t]; if o and o[d.k] ~= nil then set(d.t, d.k, o[d.k]); o[d.k] = nil end end
	end
	Mods.Info = ("recoil %d · spread %d · shake %d · stamina %d"):format(#found.recoil, #found.spread, #found.shake, #stamina)
end

local function anyOn() return Mods.NoRecoil or Mods.NoSpread or Mods.NoShake or Mods.InfStamina end

local pending = false
local function rescan(delay)
	if pending or not anyOn() then return end
	pending = true
	task.delay(delay or 0, function()
		pending = false
		if not anyOn() then return end
		local ok, err = pcall(scan)
		if not ok then Mods.Info = "scan error"; warn("[gunmods] " .. tostring(err)) end
		pcall(apply)
	end)
end

-- stamina attributes / value objects on the player or character (set locally; only the local scripts read them back)
local function topUpInstances(holder)
	if not holder then return end
	for k, v in pairs(holder:GetAttributes()) do
		local lk = k:lower()
		if type(v) == "number" and lk:find("stamina", 1, true) and not lk:find("max", 1, true) then
			local mx = holder:GetAttribute("Max" .. k) or holder:GetAttribute("MaxStamina") or 100
			if v < mx then holder:SetAttribute(k, mx) end
		end
	end
	local nv = holder:FindFirstChild("Stamina")
	if nv and (nv:IsA("NumberValue") or nv:IsA("IntValue")) then
		local mx = holder:FindFirstChild("MaxStamina")
		nv.Value = (mx and mx:IsA("ValueBase")) and mx.Value or math.max(nv.Value, 100)
	end
end

local beat, conns = nil, {}
local function step()
	if not Mods.InfStamina then return end
	for _, s in ipairs(stamina) do
		local v = rawget(s.t, s.k)
		if type(v) == "number" and v < s.max then set(s.t, s.k, s.max) end
	end
	pcall(topUpInstances, lp)
	pcall(topUpInstances, lp.Character)
end

local function hookChar(c)
	rescan(1.5)
	conns[#conns + 1] = c.ChildAdded:Connect(function(t) if t:IsA("Tool") then rescan(0.3) end end)
end

function Mods.Set(name, v)
	Mods[name] = v
	if anyOn() then
		if not beat then
			beat = RunService.Heartbeat:Connect(function() pcall(step) end)
			if lp.Character then hookChar(lp.Character) end
			conns[#conns + 1] = lp.CharacterAdded:Connect(hookChar)
		end
		rescan(0)
	else
		pcall(apply) -- restores everything
		Mods.Info = "idle"
	end
end

function Mods.Rescan() rescan(0) end

function Mods.Destroy()
	Mods.NoRecoil, Mods.NoSpread, Mods.NoShake, Mods.InfStamina = false, false, false, false
	pcall(apply)
	if beat then beat:Disconnect(); beat = nil end
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	table.clear(conns)
end

return Mods
