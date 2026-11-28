-- Target filter shared by the aimbot, spin aimbot and triggerbot: who must NOT be shot at.
--   Spawn shield  Urban Reload shows freshly spawned players with a green glow and they take no damage until it ends
--                 (the client fires Remotes.SpawnShieldEnd when its own shield drops). What is CONFIRMED from the gun dump:
--                 that remote exists and characters carry SafeAt / SpawnFloor attributes. What is NOT confirmed yet is which
--                 instance draws the green glow, so it is detected from every likely signal at once:
--                   * a ForceField in the character
--                   * a green Highlight inside the character, or anywhere in the camera / PlayerGui with Adornee = the character
--                   * any child named like shield / spawnprot / protect / forcefield
--                   * any attribute named like shield / spawnprot / invuln / godmode / protected that is true or a future time
--                 reload_probe.lua logs exactly what appears on a freshly spawned player, so this list can be cut to the real one.
--   Downed        character attribute Downed = true (confirmed in the dump). Shooting them wastes the burst.
local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local Targets = {
	SkipShielded = true,
	SkipDowned = true,
	SpawnGrace = 0, -- seconds after a character appears during which it is skipped (0 = off; the visual check is the main one)
}

local NAME_HINT = { "shield", "spawnprot", "protect", "forcefield", "invuln", "godmode" }
local function nameHit(s)
	s = s:lower()
	for _, h in ipairs(NAME_HINT) do if s:find(h, 1, true) then return true end end
	return false
end

local function greenish(c)
	return c.G > 0.45 and c.G > c.R + 0.15 and c.G > c.B + 0.1
end
local function greenHighlight(h)
	if not h.Enabled then return false end
	return (h.FillTransparency < 0.95 and greenish(h.FillColor)) or (h.OutlineTransparency < 0.95 and greenish(h.OutlineColor))
end

-- characters that a green Highlight living outside them points at (camera / PlayerGui), refreshed a few times a second
local adorned, lastScan = {}, 0
local function scanAdornees()
	local now = os.clock()
	if now - lastScan < 0.3 then return end
	lastScan = now
	table.clear(adorned)
	local roots = { workspace.CurrentCamera }
	local pg = lp:FindFirstChildOfClass("PlayerGui")
	if pg then roots[#roots + 1] = pg end
	for _, r in ipairs(roots) do
		for _, d in ipairs(r:GetDescendants()) do
			if d:IsA("Highlight") and d.Adornee and greenHighlight(d) then
				local m = d.Adornee:IsA("Model") and d.Adornee or d.Adornee:FindFirstAncestorOfClass("Model")
				if m then adorned[m] = true end
			end
		end
	end
end

local spawnedAt = setmetatable({}, { __mode = "k" })
local function watch(plr)
	if plr.Character then spawnedAt[plr.Character] = 0 end -- already there when we started: unknown age, treat as old
	plr.CharacterAdded:Connect(function(c) spawnedAt[c] = os.clock() end)
end
for _, p in ipairs(Players:GetPlayers()) do watch(p) end
Players.PlayerAdded:Connect(watch)

local function attrShield(ch)
	local ok, a = pcall(ch.GetAttributes, ch)
	if not ok then return false end
	local now = workspace:GetServerTimeNow()
	for k, v in pairs(a) do
		if nameHit(k) then
			if v == true then return true end
			if type(v) == "number" and v > now and v < now + 600 then return true end -- an "until" timestamp still ahead
		end
	end
	return false
end

function Targets.IsShielded(ch)
	if ch:FindFirstChildOfClass("ForceField") then return true end
	if adorned[ch] then return true end
	if attrShield(ch) then return true end
	for _, d in ipairs(ch:GetChildren()) do
		if d:IsA("Highlight") then
			if greenHighlight(d) then return true end
		elseif not d:IsA("BasePart") and not d:IsA("Accessory") and nameHit(d.Name) then
			return true
		end
	end
	local s = spawnedAt[ch]
	if Targets.SpawnGrace > 0 and s and s > 0 and os.clock() - s < Targets.SpawnGrace then return true end
	return false
end

function Targets.IsDowned(ch)
	return ch:GetAttribute("Downed") == true
end

-- the character if this player may be shot right now, nil otherwise
function Targets.Valid(plr)
	local ch = plr.Character
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hum and hum.Health > 0) then return nil end
	if Targets.SkipShielded and Targets.IsShielded(ch) then return nil end
	if Targets.SkipDowned and Targets.IsDowned(ch) then return nil end
	return ch
end

-- call once per frame before picking targets
function Targets.Tick()
	if Targets.SkipShielded then pcall(scanAdornees) end
end

return Targets
