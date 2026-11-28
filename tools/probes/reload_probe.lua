-- reload_probe.lua : Urban Reload dump for the spawn shield (green glow), stamina, recoil / spread and the shot path.
-- How to run it:
--   1. execute it in a server
--   2. stand where players respawn (or wait near someone who just died) so a few players spawn WITH the green glow near you
--   3. sprint until your stamina drops, take out a gun and fire a full burst at a wall, reload once
--   4. die / respawn once yourself if you can
--   5. press Right Ctrl  -> clipboard + workspace/reload_report.txt (stops by itself after 4 minutes)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local lp = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.ReloadProbe then pcall(env.ReloadProbe.Stop) end

local T0 = os.clock()
local out, active, conns = {}, true, {}
local function log(s) out[#out + 1] = ("[+%6.2f] %s"):format(os.clock() - T0, s) end
local function full(i) local ok, r = pcall(game.GetFullName, i); return ok and r or tostring(i) end
local function v3(v) return ("(%.1f,%.1f,%.1f)"):format(v.X, v.Y, v.Z) end
local function col(c) return ("rgb(%d,%d,%d)"):format(c.R * 255, c.G * 255, c.B * 255) end
local function fmt(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "Instance" then return "<" .. v.ClassName .. " " .. full(v) .. ">" end
	if t == "Vector3" then return "V3" .. v3(v) end
	if t == "CFrame" then return "CF" .. v3(v.Position) end
	if t == "Color3" then return col(v) end
	if t == "table" then
		if depth > 1 then return "{...}" end
		local p = {}
		for k, x in pairs(v) do p[#p + 1] = tostring(k) .. "=" .. fmt(x, depth + 1); if #p > 10 then p[#p + 1] = "..."; break end end
		return "{" .. table.concat(p, ", ") .. "}"
	end
	if t == "string" then return ("%q"):format(v:sub(1, 80)) end
	return tostring(v)
end
local function attrs(i)
	local p = {}
	local ok, a = pcall(i.GetAttributes, i)
	if ok then for k, v in pairs(a) do p[#p + 1] = k .. "=" .. fmt(v) end end
	table.sort(p)
	return table.concat(p, "  ")
end
-- the visual-ish things a glow could be made of
local VISUAL = { Highlight = true, ForceField = true, SelectionBox = true, BoxHandleAdornment = true, SphereHandleAdornment = true,
	ParticleEmitter = true, Beam = true, Trail = true, PointLight = true, SurfaceLight = true, BillboardGui = true, SurfaceAppearance = false }
local function describe(d)
	local s = d.ClassName .. " " .. d.Name
	pcall(function()
		if d:IsA("Highlight") then
			s = s .. (" fill=%s/%.2f outline=%s/%.2f enabled=%s adornee=%s depth=%s"):format(col(d.FillColor), d.FillTransparency,
				col(d.OutlineColor), d.OutlineTransparency, tostring(d.Enabled), d.Adornee and full(d.Adornee) or "nil", tostring(d.DepthMode))
		elseif d:IsA("ForceField") then s = s .. " visible=" .. tostring(d.Visible)
		elseif d:IsA("ParticleEmitter") or d:IsA("Beam") or d:IsA("Trail") then s = s .. " enabled=" .. tostring(d.Enabled) .. " color=" .. col(d.Color.Keypoints[1].Value)
		elseif d:IsA("PointLight") or d:IsA("SurfaceLight") then s = s .. " color=" .. col(d.Color) .. " brightness=" .. d.Brightness
		elseif d:IsA("SelectionBox") or d:IsA("HandleAdornment") then s = s .. " color=" .. col(d.Color3)
		end
	end)
	local a = attrs(d)
	return s .. (a ~= "" and ("  attrs: " .. a) or "")
end

-- 1. OVERVIEW + every player's current character --------------------------------------------------------------------------------
log("place " .. game.PlaceId .. "  players " .. #Players:GetPlayers() .. "  server time " .. ("%.2f"):format(workspace:GetServerTimeNow()))
local function snapshot(plr, why)
	local ch = plr.Character
	if not ch then return end
	log(("-- %s  %s  hp=%s  attrs: %s"):format(why, plr.Name, tostring(ch:FindFirstChildOfClass("Humanoid") and ch.Humanoid.Health), attrs(ch)))
	for _, d in ipairs(ch:GetDescendants()) do
		if VISUAL[d.ClassName] then log("      " .. d:GetFullName():sub(#ch:GetFullName() + 2) .. " : " .. describe(d)) end
	end
	local odd = {}
	for _, c in ipairs(ch:GetChildren()) do
		if not (c:IsA("BasePart") or c:IsA("Accessory") or c:IsA("Clothing") or c:IsA("BodyColors") or c:IsA("Humanoid")) then odd[#odd + 1] = c.Name .. ":" .. c.ClassName end
	end
	log("      non-body children: " .. table.concat(odd, ", "))
end
for _, p in ipairs(Players:GetPlayers()) do snapshot(p, "now") end

-- highlights living outside characters (camera / PlayerGui / workspace top level) and who they point at
local function outsideHighlights(why)
	local roots = { workspace.CurrentCamera, lp:FindFirstChildOfClass("PlayerGui"), workspace }
	local n = 0
	for i, r in ipairs(roots) do
		local list = (i == 3) and r:GetChildren() or r:GetDescendants()
		for _, d in ipairs(list) do
			if d:IsA("Highlight") then n = n + 1; if n <= 40 then log(("   [%s] %s : %s"):format(why, full(d), describe(d))) end end
		end
	end
	log(("   [%s] %d highlights outside characters"):format(why, n))
end
outsideHighlights("start")

-- 2. WATCH SPAWNS: everything added to / removed from / changed on a character in its first 20 seconds ------------------------
local function watchSpawn(plr, ch)
	local born = os.clock()
	local function young() return active and os.clock() - born < 20 end
	task.delay(0.1, function() if young() then snapshot(plr, "spawned") end end)
	conns[#conns + 1] = ch.DescendantAdded:Connect(function(d)
		if young() and (VISUAL[d.ClassName] or d.Parent == ch) and not d:IsA("BasePart") then log(("   + %.1fs %s  %s"):format(os.clock() - born, plr.Name, describe(d))) end
	end)
	conns[#conns + 1] = ch.DescendantRemoving:Connect(function(d)
		if young() and VISUAL[d.ClassName] then log(("   - %.1fs %s  %s"):format(os.clock() - born, plr.Name, describe(d))) end
	end)
	conns[#conns + 1] = ch.AttributeChanged:Connect(function(k)
		if young() then log(("   ~ %.1fs %s  attr %s = %s"):format(os.clock() - born, plr.Name, k, fmt(ch:GetAttribute(k)))) end
	end)
	task.delay(3, function() if young() then outsideHighlights(plr.Name .. " +3s") end end)
end
local function watchPlayer(plr)
	conns[#conns + 1] = plr.CharacterAdded:Connect(function(ch) watchSpawn(plr, ch) end)
	conns[#conns + 1] = plr.AttributeChanged:Connect(function(k)
		local lk = k:lower()
		if active and (lk:find("shield") or lk:find("safe") or lk:find("spawn") or lk:find("protect")) then log(("   ~ player %s attr %s = %s"):format(plr.Name, k, fmt(plr:GetAttribute(k)))) end
	end)
end
for _, p in ipairs(Players:GetPlayers()) do watchPlayer(p) end
conns[#conns + 1] = Players.PlayerAdded:Connect(watchPlayer)

-- 3. SERVER -> CLIENT remotes worth knowing (shield / stamina / recoil / anticheat) ------------------------------------------
local WATCH_SC = { "SpawnShieldEnd", "ShieldBack", "SetRecoil", "SetSpread", "SetFireRate", "AntiCheatNotice", "ModNotice", "Hurt", "Downed", "Killed", "Respawn" }
local scCount = {}
for _, n in ipairs(WATCH_SC) do
	for _, d in ipairs(RS:GetDescendants()) do
		if d.Name == n and d:IsA("RemoteEvent") then
			conns[#conns + 1] = d.OnClientEvent:Connect(function(...)
				if not active then return end
				scCount[n] = (scCount[n] or 0) + 1
				if scCount[n] > 12 then return end
				local a = table.pack(...)
				for i = 1, a.n do a[i] = fmt(a[i]) end
				log(("S>C %s (%s)"):format(full(d), table.concat(a, ", ", 1, a.n)))
			end)
		end
	end
end

-- 4. CLIENT -> SERVER (shot path; Beat / CamShare muted after a few) -------------------------------------------------------
local queue, csCount = {}, {}
local MUTE = { CamShare = 3, Beat = 3, HotbarShare = 3 }
pcall(function()
	local old
	old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
		local m = getnamecallmethod()
		if active and (m == "FireServer" or m == "InvokeServer") and not checkcaller() then queue[#queue + 1] = { self, m, table.pack(...) } end
		setnamecallmethod(m)
		return old(self, ...)
	end))
end)
conns[#conns + 1] = RunService.Heartbeat:Connect(function()
	while #queue > 0 do
		local q = table.remove(queue, 1)
		local key = full(q[1])
		csCount[key] = (csCount[key] or 0) + 1
		if csCount[key] <= (MUTE[q[1].Name] or 20) then
			local a = {}
			for i = 1, q[3].n do a[i] = fmt(q[3][i]) end
			log(("C>S %s %s (%s)"):format(q[2], key, table.concat(a, " , ")))
		end
	end
end)
-- does the gun fire from an Actor (parallel Luau)? namecall hooks do not see those VMs, which is why gun_report showed no shot remote
local actors = 0
for _, d in ipairs(game:GetDescendants()) do if d:IsA("Actor") then actors = actors + 1; if actors <= 15 then log("Actor: " .. full(d)) end end end
log(actors .. " Actors in the game")

-- 5. LUA HEAP: tables / modules with stamina, recoil, spread, shake keys ----------------------------------------------------
local function heapScan(tag)
	if not getgc then log("no getgc"); return end
	local ok, gc = pcall(getgc, true)
	if not ok then log("getgc failed"); return end
	local WORDS = { "stamina", "sprint", "recoil", "kick", "spread", "bloom", "shake", "sway", "energy", "firerate", "rpm" }
	local hits, seen = 0, {}
	for _, t in ipairs(gc) do
		if type(t) == "table" then
			local keys, match, n = {}, false, 0
			for k, v in next, t do
				n = n + 1
				if n > 60 then break end
				if type(k) == "string" then
					local lk = k:lower()
					for _, w in ipairs(WORDS) do if lk:find(w, 1, true) then match = true; break end end
					keys[#keys + 1] = k .. "=" .. fmt(v, 2)
				end
			end
			if match then
				table.sort(keys)
				local line = table.concat(keys, "  ")
				if not seen[line] then
					seen[line] = true
					hits = hits + 1
					if hits <= 80 then log(("   [heap %s] %s"):format(tag, line:sub(1, 500))) end
				end
			end
		end
	end
	log(("   [heap %s] %d distinct matching tables"):format(tag, hits))
	-- functions whose constants mention stamina / recoil (tells which LocalScript owns it)
	local owners = {}
	if debug and debug.getconstants then
		for _, f in ipairs(gc) do
			if type(f) == "function" and islclosure and islclosure(f) then
				local okc, consts = pcall(debug.getconstants, f)
				if okc then
					for _, c in ipairs(consts) do
						if type(c) == "string" then
							local lc = c:lower()
							if lc:find("stamina", 1, true) or lc:find("recoil", 1, true) or lc:find("spread", 1, true) then
								local src = "?"
								pcall(function() src = debug.info(f, "s") end)
								local key = src .. " :: " .. c
								if not owners[key] then owners[key] = true; log(("   [const %s] %s"):format(tag, key)) end
							end
						end
					end
				end
			end
		end
	end
end

-- stamina-ish attributes / values / GUI
local function staminaPlaces()
	for _, h in ipairs({ lp, lp.Character }) do
		if h then
			for k, v in pairs(h:GetAttributes()) do if k:lower():find("stam") or k:lower():find("sprint") then log("   stamina attr " .. full(h) .. "." .. k .. " = " .. fmt(v)) end end
			for _, d in ipairs(h:GetDescendants()) do
				if d:IsA("ValueBase") and (d.Name:lower():find("stam") or d.Name:lower():find("sprint")) then log("   stamina value " .. full(d) .. " = " .. fmt(d.Value)) end
			end
		end
	end
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if pg then
		for _, d in ipairs(pg:GetDescendants()) do
			local ln = d.Name:lower()
			if ln:find("stam") or ln:find("sprint") or ln:find("energy") then log("   stamina gui " .. full(d) .. " (" .. d.ClassName .. ")") end
		end
	end
end
staminaPlaces()
heapScan("start")

-- weapon config modules
local wfold = RS:FindFirstChild("Weapons")
if wfold then
	for _, m in ipairs(wfold:GetDescendants()) do
		if m:IsA("ModuleScript") then
			local ok, r = pcall(require, m)
			log("module " .. full(m) .. " -> " .. (ok and fmt(r) or ("require failed: " .. tostring(r))))
		end
	end
end

-- equips trigger a second heap scan (gun configs are often built on equip)
local eqScans = 0
local function hookMe(c)
	if not c then return end
	conns[#conns + 1] = c.ChildAdded:Connect(function(t)
		if active and t:IsA("Tool") and eqScans < 3 then
			eqScans = eqScans + 1
			log("== equipped " .. t.Name .. "  attrs: " .. attrs(t))
			task.delay(0.5, function() if active then heapScan("equip " .. t.Name) end end)
		end
	end)
end
hookMe(lp.Character)
conns[#conns + 1] = lp.CharacterAdded:Connect(hookMe)

-- 6. FINISH ------------------------------------------------------------------------------------------------------------------
local function stop()
	if not active then return end
	staminaPlaces()
	outsideHighlights("end")
	active = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	local txt = table.concat(out, "\n")
	pcall(function() writefile("reload_report.txt", txt) end)
	local ok = pcall(function() setclipboard(txt) end)
	print("[reload probe] done, " .. #out .. " lines" .. (ok and " (copied)" or "") .. " -> workspace/reload_report.txt")
end
env.ReloadProbe = { Stop = stop }
conns[#conns + 1] = UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.RightControl then stop() end end)
task.delay(240, stop)
print("[reload probe] running: watch players spawn (green glow), sprint, shoot a burst, reload, then Right Ctrl")
