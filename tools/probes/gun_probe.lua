-- gun_probe.lua : how Urban Reload's guns shoot, so the aimbot / spin aimbot can be made exact.
-- Run it, take out a gun, shoot a few times (at a wall is fine, at a player is better), reload once, then press Right Ctrl.
-- Report -> clipboard + workspace/gun_report.txt
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local UIS = game:GetService("UserInputService")
local Teams = game:GetService("Teams")
local lp = Players.LocalPlayer
local env = (getgenv and getgenv()) or _G
if env.GunProbe then pcall(env.GunProbe.Stop) end

local T0 = os.clock()
local out, active, conns = {}, true, {}
local function log(s) out[#out + 1] = ("[+%6.2f] %s"):format(os.clock() - T0, s) end
local function full(i) local ok, r = pcall(game.GetFullName, i); return ok and r or tostring(i) end
local function v3(v) return ("(%.1f,%.1f,%.1f)"):format(v.X, v.Y, v.Z) end
local function fmt(v, depth)
	depth = depth or 0
	local t = typeof(v)
	if t == "Instance" then return "<" .. v.ClassName .. " " .. full(v) .. ">" end
	if t == "Vector3" then return "V3" .. v3(v) end
	if t == "CFrame" then return "CF" .. v3(v.Position) .. " look" .. v3(v.LookVector) end
	if t == "table" then
		if depth > 2 then return "{...}" end
		local p = {}
		for k, x in pairs(v) do p[#p + 1] = tostring(k) .. "=" .. fmt(x, depth + 1); if #p > 12 then p[#p + 1] = "..."; break end end
		return "{" .. table.concat(p, ", ") .. "}"
	end
	if t == "string" then return ("%q"):format(v:sub(1, 80)) end
	return t .. ":" .. tostring(v)
end
local function attrs(i)
	local p = {}
	local ok, a = pcall(i.GetAttributes, i)
	if ok then for k, v in pairs(a) do p[#p + 1] = k .. "=" .. fmt(v) end end
	table.sort(p)
	return table.concat(p, "  ")
end

-- overview
log("place " .. game.PlaceId .. "  players " .. #Players:GetPlayers())
local tl = {}
for _, t in ipairs(Teams:GetTeams()) do tl[#tl + 1] = t.Name .. "(" .. #t:GetPlayers() .. ")" end
log("teams: " .. (#tl > 0 and table.concat(tl, ", ") or "none (no Roblox Teams)") .. "   my team: " .. tostring(lp.Team and lp.Team.Name) .. "  neutral=" .. tostring(lp.Neutral))
log("player attributes: " .. attrs(lp))
local ch = lp.Character
if ch then
	log("character attributes: " .. attrs(ch))
	local parts = {}
	for _, c in ipairs(ch:GetChildren()) do parts[#parts + 1] = c.Name .. ":" .. c.ClassName end
	log("character children: " .. table.concat(parts, ", "))
end
for _, p in ipairs(Players:GetPlayers()) do
	if p ~= lp and p.Character then log("another player's character attributes (" .. p.Name .. "): " .. attrs(p.Character) .. " | player: " .. attrs(p)); break end
end
local cam = workspace.CurrentCamera
local camKids = {}
for _, c in ipairs(cam:GetChildren()) do camKids[#camKids + 1] = c.Name .. ":" .. c.ClassName end
log("camera children (viewmodel?): " .. table.concat(camKids, ", "))

-- remotes
local rem = {}
for _, d in ipairs(RS:GetDescendants()) do
	if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") or d:IsA("UnreliableRemoteEvent") then rem[#rem + 1] = d.ClassName:gsub("Remote", "R") .. " " .. full(d) end
end
log(#rem .. " remotes:")
for i = 1, math.min(#rem, 120) do log("   " .. rem[i]) end

-- held tool details (logged whenever you equip one)
local function dumpTool(t)
	log("== tool equipped: " .. full(t) .. "  attrs: " .. attrs(t))
	for _, d in ipairs(t:GetDescendants()) do
		if d:IsA("LuaSourceContainer") or d:IsA("ValueBase") or d:IsA("ModuleScript") or d:IsA("RemoteEvent") or d:IsA("Configuration") then
			log("     " .. d.ClassName .. " " .. d:GetFullName():sub(#t:GetFullName() + 2) .. (d:IsA("ValueBase") and (" = " .. fmt(d.Value)) or "") .. "  " .. attrs(d))
		end
	end
end
local function watchChar(c)
	if not c then return end
	for _, t in ipairs(c:GetChildren()) do if t:IsA("Tool") then dumpTool(t) end end
	conns[#conns + 1] = c.ChildAdded:Connect(function(t) if active and t:IsA("Tool") then dumpTool(t) end end)
end
watchChar(ch)
conns[#conns + 1] = lp.CharacterAdded:Connect(watchChar)

-- client -> server calls (what a shot sends)
local queue = {}
pcall(function()
	local old
	old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
		local m = getnamecallmethod()
		if active and (m == "FireServer" or m == "InvokeServer") and not checkcaller() then
			queue[#queue + 1] = { self, m, table.pack(...) }
		end
		setnamecallmethod(m)
		return old(self, ...)
	end))
end)
local count = {}
task.spawn(function()
	while active do
		task.wait(0.05)
		while #queue > 0 do
			local q = table.remove(queue, 1)
			local key = full(q[1])
			count[key] = (count[key] or 0) + 1
			if count[key] <= 15 then
				local a = {}
				for i = 1, q[3].n do a[i] = fmt(q[3][i]) end
				log(("C>S %s %s (%s)"):format(q[2], key, table.concat(a, "  ,  ")))
			elseif count[key] == 16 then
				log("(" .. key .. " keeps firing, muted)")
			end
		end
	end
end)

-- mouse clicks with where the camera looked
conns[#conns + 1] = UIS.InputBegan:Connect(function(i)
	if i.UserInputType == Enum.UserInputType.MouseButton1 then
		local c = workspace.CurrentCamera
		log(("click: cam %s look %s  mouseBehavior=%s"):format(v3(c.CFrame.Position), v3(c.CFrame.LookVector), tostring(UIS.MouseBehavior)))
	end
end)

local function stop()
	if not active then return end
	active = false
	for _, c in ipairs(conns) do pcall(function() c:Disconnect() end) end
	local txt = table.concat(out, "\n")
	pcall(function() writefile("gun_report.txt", txt) end)
	local ok = pcall(function() setclipboard(txt) end)
	print("[gun probe] done, " .. #out .. " lines" .. (ok and " (copied)" or ""))
end
env.GunProbe = { Stop = stop }
conns[#conns + 1] = UIS.InputBegan:Connect(function(i) if i.KeyCode == Enum.KeyCode.RightControl then stop() end end)
print("[gun probe] running: take out a gun, shoot a few times, reload, then press Right Ctrl")
