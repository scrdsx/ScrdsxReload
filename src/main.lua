-- Scrdsx Reload (Urban Reload). Entry point: loading screen, the window (same Mocha GUI as ScrdsxScript), the tabs, configs, unload.
local UIS = game:GetService("UserInputService")
local UI = __import("ui/init")
local Sfx = __import("core/sfx")
local Loading = __import("core/loading")

local env = getgenv and getgenv() or _G
local TITLE = "Scrdsx Reload"
local SUBTITLE = "Urban Reload  v" .. tostring(env.SReloadVersion or "?")
print("[Scrdsx Reload] running " .. SUBTITLE)

if env.__SReload then pcall(env.__SReload) end -- a second run replaces the first

local startErrors = {}
local function safe(name, f)
	local ok, err = pcall(f)
	if not ok then
		startErrors[#startErrors + 1] = name .. ": " .. tostring(err)
		warn("[Scrdsx Reload] " .. name .. " failed to start: " .. tostring(err))
	end
end

Loading.run(TITLE, SUBTITLE)
local win = UI.new({ Title = TITLE, Subtitle = SUBTITLE })

local alive = true
local ctx = {
	win = win, UI = UI, safe = safe, startErrors = startErrors,
	alive = function() return alive end,
	cycle = function(parent, title, list, get, set) return parent:Choice({ Name = title, Options = list, Default = get(), Callback = set }) end,
}

for _, name in ipairs({ "combat", "visuals" }) do
	safe("tab " .. name, function() __import("tabs/" .. name)(ctx) end)
end
local configs = __import("tabs/configs")(ctx)

local FEATURES = { "combat/aim", "combat/gunmods", "visuals/esp", "visuals/sahur" }
local function unload()
	pcall(configs.save, true)
	alive = false
	for _, path in ipairs(FEATURES) do
		local m = __import(path)
		if m.Destroy then pcall(m.Destroy) end
	end
	win:Destroy()
	env.__SReload = nil
end
ctx.unload = unload
env.__SReload = unload

local settings = __import("tabs/settings")(ctx)
configs.loadStart()
settings.afterLoad()

table.insert(win.conns, UIS.InputBegan:Connect(function(i, gp)
	if i.KeyCode == Enum.KeyCode.RightShift then
		win:Toggle()
	elseif i.KeyCode == Enum.KeyCode.Slash and win.visible and not gp then
		win.searchBox:CaptureFocus()
		task.defer(function() win.searchBox.Text = "" end)
	end
	if Sfx.Keys and i.UserInputType == Enum.UserInputType.Keyboard then Sfx.Key(i.KeyCode == Enum.KeyCode.Space) end
end))

win:Notify(TITLE .. " loaded  v" .. tostring(env.SReloadVersion or "?"))
if #startErrors > 0 then win:Notify(#startErrors .. " part(s) failed to start (Settings > Copy diagnostics)", 6, "warn") end

task.spawn(function()
	local told = env.SReloadVersion
	task.wait(10)
	while alive and env.SReloadFetchVersion do
		local ok, latest = pcall(env.SReloadFetchVersion)
		if ok and latest ~= "" and latest ~= env.SReloadVersion and latest ~= told then
			told = latest
			win:Notify("Update available: v" .. latest .. "  (Settings > Update now)", 12)
		end
		task.wait(60)
	end
end)
