-- Combat tab: aimbot, spin aimbot (rage), spinbot, triggerbot, shooting.
local UIS = game:GetService("UserInputService")
local Aim = __import("combat/aim")
local Targets = __import("combat/targets")
local Mods = __import("combat/gunmods")

return function(ctx)
	local win, safe = ctx.win, ctx.safe
	local t = win:Tab("Combat", { Section = "Combat", Icon = 4 })

	local mAim = t:Module({ Name = "Aimbot", Default = false, Callback = function(on) Aim.Enabled = on end })
	mAim:Choice({ Name = "Aim key (hold)", Options = Aim.Keys, Default = Aim.Key, Callback = function(v) Aim.Key = v end })
	mAim:Choice({ Name = "Aim at", Options = Aim.Parts, Default = Aim.Part, Callback = function(v) Aim.Part = v end })
	mAim:Choice({ Name = "Method (Mouse if the camera fights back)", Options = Aim.Methods, Default = Aim.Method, Callback = function(v) Aim.Method = v end })
	mAim:Slider({ Name = "FOV circle", Min = 30, Max = 500, Step = 5, Default = Aim.FOV, Suffix = " px", Callback = function(v) Aim.FOV = v end })
	mAim:Slider({ Name = "Speed (30 = instant)", Min = 2, Max = 30, Step = 1, Default = Aim.Speed, Callback = function(v) Aim.Speed = v end })
	mAim:Toggle({ Name = "Show FOV circle", Default = Aim.ShowFOV, Callback = function(v) Aim.ShowFOV = v end })
	mAim:Toggle({ Name = "Shoot automatically when locked", Default = Aim.AutoFire, Callback = function(v) Aim.AutoFire = v end })

	local mRage = t:Module({ Name = "Spin aimbot (rage)", Default = false, Callback = function(on)
		Aim.SetRage(on)
		if on then win:Notify("Spin aimbot on: spinning, snapping and shooting anyone visible in range", 3, "success") end
	end })
	mRage:Label({ Name = "What it does", Value = "spins (others see it), snaps to anyone visible, shoots" })
	mRage:Slider({ Name = "Range", Min = 50, Max = 1500, Step = 25, Default = Aim.RageRange, Suffix = " st", Callback = function(v) Aim.RageRange = v end })
	mRage:Toggle({ Name = "Turn the body to the target for the shot", Default = Aim.FaceOnShot, Callback = function(v) Aim.FaceOnShot = v end })

	local mSpin = t:Module({ Name = "Spinbot", Default = false, Callback = function(on) Aim.SetSpin(on) end })
	mSpin:Slider({ Name = "Spin speed", Min = 90, Max = 3600, Step = 30, Default = Aim.SpinSpeed, Suffix = " °/s", Callback = function(v) Aim.SpinSpeed = v end })
	local spinKey = mSpin:Keybind({ Name = "Toggle key", Default = Enum.KeyCode.V })

	local mTrig = t:Module({ Name = "Triggerbot", Default = false, Callback = function(on) Aim.Trigger = on end })
	mTrig:Label({ Name = "What it does", Value = "shoots while your crosshair is on an enemy" })

	t:Section("Gun mods")
	t:Toggle({ Name = "No recoil", Default = false, Callback = function(v) Mods.Set("NoRecoil", v) end })
	t:Toggle({ Name = "No spread", Default = false, Callback = function(v) Mods.Set("NoSpread", v) end })
	t:Toggle({ Name = "No camera shake", Default = false, Callback = function(v) Mods.Set("NoShake", v) end })
	t:Toggle({ Name = "Infinite stamina", Default = false, Callback = function(v) Mods.Set("InfStamina", v) end })
	t:Button({ Name = "Rescan gun values (after switching guns)", Callback = function() Mods.Rescan() end })
	local lMods = t:Label({ Name = "Found", Value = Mods.Info })

	t:Section("Targets")
	t:Toggle({ Name = "Skip protected players (green glow / safe zone / spawn shield)", Default = Targets.SkipShielded, Callback = function(v) Targets.SkipShielded = v end })
	t:Toggle({ Name = "Skip downed players", Default = Targets.SkipDowned, Callback = function(v) Targets.SkipDowned = v end })
	t:Slider({ Name = "Extra spawn grace (0 = off)", Min = 0, Max = 10, Step = 0.5, Default = Targets.SpawnGrace, Suffix = " s", Callback = function(v) Targets.SpawnGrace = v end })

	t:Section("Shooting")
	t:Choice({ Name = "Click method (Roblox only never clicks outside the game)", Options = Aim.ClickMethods, Default = Aim.ClickMethod, Callback = function(v) Aim.ClickMethod = v end })
	t:Slider({ Name = "Fire rate (clicks per second)", Min = 1, Max = 30, Step = 1, Default = Aim.FireRate, Callback = function(v) Aim.FireRate = v end })
	t:Toggle({ Name = "Wall check (only visible enemies)", Default = Aim.WallCheck, Callback = function(v) Aim.WallCheck = v end })
	t:Toggle({ Name = "Stick to one target", Default = Aim.Sticky, Callback = function(v) Aim.Sticky = v end })
	t:Slider({ Name = "Max distance", Min = 100, Max = 3000, Step = 50, Default = Aim.MaxDist, Suffix = " st", Callback = function(v) Aim.MaxDist = v end })
	local lInfo = t:Label({ Name = "Status", Value = Aim.Info })

	Aim.MenuOpen = function() return win.visible end -- never click while the menu is open
	safe("aim", Aim.Start)
	table.insert(win.conns, UIS.InputBegan:Connect(function(i)
		if i.UserInputType ~= Enum.UserInputType.Keyboard or UIS:GetFocusedTextBox() or spinKey:IsListening() then return end
		if spinKey:Get() == i.KeyCode then mSpin:Set(not mSpin:Get()) end
	end))
	task.spawn(function()
		while ctx.alive() do
			task.wait(0.5)
			pcall(function() lInfo:Set(Aim.Info) end)
			pcall(function() lMods:Set(Mods.Info) end)
		end
	end)
end
