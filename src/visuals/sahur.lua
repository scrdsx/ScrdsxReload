-- Tung Tung Sahur skin. Two styles:
--   "Model"  the free Creator Store model "Tung Tung Tung Sahur" by ArrogantArgon (asset 138151705692565, no scripts in it),
--            loaded with game:GetObjects, scaled to your height and welded to your root part. It is a statue: it moves and
--            turns with you but its limbs do not animate. If the executor has no GetObjects or the load fails, it falls
--            back to "Simple" by itself.
--   "Simple" the old log built from plain parts.
-- Your real body is made invisible on your screen. CLIENT-SIDE ONLY: you see it, other players still see your normal avatar
-- (the game server decides what others see; only the server can change your real character).
local Players = game:GetService("Players")
local lp = Players.LocalPlayer

local RunService = game:GetService("RunService")
local Sahur = { Enabled = false, Bat = true, Size = 1, Style = "Model", Turn = 0, Info = "off" }
Sahur.Styles = { "Model", "Simple" }
local ASSET = 138151705692565

local WOOD = Color3.fromRGB(150, 103, 62)
local WOOD_DARK = Color3.fromRGB(112, 74, 42)
local BAT = Color3.fromRGB(196, 150, 96)
local model, charConn
local hidden = {} -- part -> original LocalTransparencyModifier / Transparency

local function part(props)
	local p = Instance.new("Part")
	p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
	p.Material = Enum.Material.Wood; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = true
	for k, v in pairs(props) do p[k] = v end
	return p
end
local function weld(a, b)
	local w = Instance.new("WeldConstraint"); w.Part0 = a; w.Part1 = b; w.Parent = b
end

-- the face: a thin invisible plate in front of the log with a SurfaceGui (eyes, pupils, brows, mouth)
local function face(plate)
	local sg = Instance.new("SurfaceGui")
	sg.Face = Enum.NormalId.Front; sg.CanvasSize = Vector2.new(200, 200); sg.LightInfluence = 0.6; sg.Parent = plate
	local function blob(x, y, w, h, col, r)
		local f = Instance.new("Frame")
		f.AnchorPoint = Vector2.new(.5, .5); f.Position = UDim2.fromOffset(x, y); f.Size = UDim2.fromOffset(w, h)
		f.BackgroundColor3 = col; f.BorderSizePixel = 0; f.Parent = sg
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(r or 1, 0); c.Parent = f
		return f
	end
	local white, black = Color3.fromRGB(250, 248, 242), Color3.fromRGB(16, 12, 10)
	blob(62, 78, 58, 66, white); blob(138, 78, 58, 66, white)            -- eyes
	blob(68, 84, 26, 30, black); blob(132, 84, 26, 30, black)            -- pupils (looking a bit inward)
	blob(74, 76, 8, 8, white); blob(138, 76, 8, 8, white)                -- shine
	local b1 = blob(60, 36, 54, 9, WOOD_DARK, .5); b1.Rotation = 10      -- brows
	local b2 = blob(140, 36, 54, 9, WOOD_DARK, .5); b2.Rotation = -10
	blob(100, 150, 46, 22, Color3.fromRGB(70, 30, 24))                   -- mouth
end

local function hideBody(ch)
	for _, d in ipairs(ch:GetDescendants()) do
		if (d:IsA("BasePart") or d:IsA("Decal")) and not (model and d:IsDescendantOf(model)) and not d:FindFirstAncestorOfClass("Tool") then -- keep your gun visible
			if hidden[d] == nil then hidden[d] = d.Transparency end
			d.Transparency = 1
		end
	end
end
local function showBody()
	for d, t in pairs(hidden) do if d.Parent then pcall(function() d.Transparency = t end) end end
	hidden = {}
end

local function buildSimple()
	local ch = lp.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then Sahur.Info = "no character"; return end
	if model then model:Destroy() end
	local s = Sahur.Size
	model = Instance.new("Model")
	model.Name = tostring(math.random(1e6, 9e6))
	local base = hrp.CFrame
	-- standing height: the log's bottom sits about where the hips are
	local hip = (hum.RigType == Enum.HumanoidRigType.R6 and 2 or hum.HipHeight) + hrp.Size.Y / 2
	local legH = 1.6 * s
	local logH, logD = 4.6 * s, 2.3 * s
	local logY = -hip + legH + logH / 2
	-- log: a vertical cylinder (a cylinder's long axis is X, so turn it upright), with darker end rings
	local log = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(logH, logD, logD), Color = WOOD, CFrame = base * CFrame.new(0, logY, 0) * CFrame.Angles(0, 0, math.rad(90)) })
	log.Parent = model; weld(hrp, log)
	for _, y in ipairs({ logH / 2 - 0.08 * s, -logH / 2 + 0.08 * s }) do
		local ring = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.16 * s, logD + 0.08, logD + 0.08), Color = WOOD_DARK, CFrame = base * CFrame.new(0, logY + y, 0) * CFrame.Angles(0, 0, math.rad(90)) })
		ring.Parent = model; weld(hrp, ring)
	end
	-- face plate just in front of the log (front = -Z of the root part)
	local plate = part({ Size = Vector3.new(logD * 0.86, logD * 0.86, 0.05), Transparency = 1, CFrame = base * CFrame.new(0, logY + logH * 0.12, -logD / 2 - 0.03) })
	plate.Parent = model; weld(hrp, plate); face(plate)
	-- legs
	for _, x in ipairs({ -0.5 * s, 0.5 * s }) do
		local leg = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(legH, 0.42 * s, 0.42 * s), Color = WOOD_DARK, CFrame = base * CFrame.new(x, -hip + legH / 2, 0) * CFrame.Angles(0, 0, math.rad(90)) })
		leg.Parent = model; weld(hrp, leg)
	end
	-- arms: angled sticks out of the sides
	local armL = 2 * s
	for _, side in ipairs({ -1, 1 }) do
		local a = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(armL, 0.36 * s, 0.36 * s), Color = WOOD_DARK,
			CFrame = base * CFrame.new(side * (logD / 2 + armL * 0.38), logY + 0.2 * s, 0) * CFrame.Angles(0, 0, side * math.rad(-28)) })
		a.Parent = model; weld(hrp, a)
	end
	-- the bat in the right hand, held up
	if Sahur.Bat then
		local batL = 3.4 * s
		local bat = part({ Shape = Enum.PartType.Cylinder, Size = Vector3.new(batL, 0.5 * s, 0.5 * s), Color = BAT,
			CFrame = base * CFrame.new(logD / 2 + armL * 0.8, logY + 0.9 * s + batL * 0.3, -0.2 * s) * CFrame.Angles(0, 0, math.rad(70)) })
		bat.Parent = model; weld(hrp, bat)
	end
	model.Parent = ch
	hideBody(ch)
	Sahur.Info = "on, simple (you see it, others see your normal avatar)"
end

-- MODEL STYLE ------------------------------------------------------------------------------------------------------------------
local template, loadErr
local function loadTemplate()
	if template or loadErr then return template end
	local ok, objs = pcall(function() return game:GetObjects("rbxassetid://" .. ASSET) end)
	local m = ok and type(objs) == "table" and objs[1]
	if not m then loadErr = ok and "asset came back empty" or ("GetObjects failed: " .. tostring(objs)); return nil end
	if not m:IsA("Model") then local w = Instance.new("Model"); m.Parent = w; m = w end
	for _, d in ipairs(m:GetDescendants()) do
		-- nothing from the asset runs or collides
		if d:IsA("LuaSourceContainer") or d:IsA("Humanoid") or d:IsA("Sound") or d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then d:Destroy() end
	end
	template = m
	return m
end

local function buildModel()
	local ch = lp.Character
	local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
	local hum = ch and ch:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) then Sahur.Info = "no character"; return false end
	local t = loadTemplate()
	if not t then return false end
	if model then model:Destroy() end
	model = t:Clone()
	model.Name = tostring(math.random(1e6, 9e6))
	local parts = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true; d.CastShadow = true
			parts[#parts + 1] = d
		end
	end
	if #parts == 0 then model:Destroy(); model = nil; loadErr = "asset has no parts"; return false end
	-- upright, then scale to your standing height (about 5.2 studs) times Size
	model:PivotTo(CFrame.new(model:GetPivot().Position))
	local _, size = model:GetBoundingBox()
	local targetH = 5.4 * Sahur.Size
	if size.Y > 0.01 then pcall(function() model:ScaleTo(model:GetScale() * targetH / size.Y) end) end
	-- feet on the ground under you, facing where you face (+ the Turn setting if the asset points another way)
	local boxCF, box = model:GetBoundingBox()
	local offset = model:GetPivot():ToObjectSpace(boxCF)
	local hip = (hum.RigType == Enum.HumanoidRigType.R6 and 2 or hum.HipHeight) + hrp.Size.Y / 2
	local feetY = hrp.Position.Y - hip
	local rot = (hrp.CFrame - hrp.Position) * CFrame.Angles(0, math.rad(Sahur.Turn), 0)
	local goalBox = CFrame.new(hrp.Position.X, feetY + box.Y / 2, hrp.Position.Z) * rot
	model:PivotTo(goalBox * offset:Inverse())
	for _, p in ipairs(parts) do
		weld(hrp, p)
		p.Anchored = false
	end
	model.Parent = ch
	hideBody(ch)
	Sahur.Info = "on, model (you see it, others see your normal avatar)"
	return true
end

local function build()
	if Sahur.Style == "Model" and buildModel() then return end
	buildSimple()
	if Sahur.Style == "Model" and loadErr then Sahur.Info = "model failed (" .. loadErr .. "), using simple" end
end

local function clear()
	fpHidden = false
	if model then pcall(function() model:Destroy() end); model = nil end
	showBody()
end

function Sahur.SetEnabled(v)
	Sahur.Enabled = v
	if v then build() else clear(); Sahur.Info = "off" end
end
function Sahur.Rebuild() if Sahur.Enabled then clear(); build() end end

local fpConn, fpHidden = nil, false
local function firstPersonCheck()
	if not model then return end
	local cam = workspace.CurrentCamera
	local fp = cam and (cam.Focus.Position - cam.CFrame.Position).Magnitude < 1.2
	if fp == fpHidden then return end
	fpHidden = fp
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then d.LocalTransparencyModifier = fp and 1 or 0 end
	end
end

function Sahur.Start()
	fpConn = RunService.RenderStepped:Connect(function() if Sahur.Enabled then pcall(firstPersonCheck) end end)
	charConn = lp.CharacterAdded:Connect(function(ch)
		hidden, model = {}, nil
		if not Sahur.Enabled then return end
		ch:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.6) -- let the avatar finish loading so its parts get hidden too
		if Sahur.Enabled then build() end
	end)
	-- accessories / tools added later get hidden too
	task.spawn(function()
		while charConn do
			task.wait(1)
			if Sahur.Enabled and model and lp.Character then pcall(hideBody, lp.Character) end
		end
	end)
end

function Sahur.Destroy()
	if fpConn then fpConn:Disconnect(); fpConn = nil end
	if charConn then charConn:Disconnect(); charConn = nil end
	clear()
	Sahur.Enabled = false
end

return Sahur
