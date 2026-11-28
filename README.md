# Scrdsx Reload

Script for Urban Reload (Roblox), on the same Mocha GUI as ScrdsxScript.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/scrdsx/ScrdsxReload/main/loader.lua?t=" .. os.time()))()
```

- **Combat:** aimbot (hold key, FOV circle, camera or mouse), spin aimbot (spins, snaps to anyone visible, shoots), spinbot, triggerbot
- **Visuals:** player ESP (box / bracket, health, name pill, weapon, skeleton, tracers, visible tint), Tung Tung Sahur skin (client-side)
- **Settings / Configs:** theme, sounds, saved configs

Layout: `src/core` (config, sounds, logo, icons, loading, hud), `src/ui` (the UI library), `src/tabs`, `src/combat`, `src/visuals`.
`python build.py` writes the module list into loader.lua and bundles `dist/ScrdsxReload.lua`. Probes for the game live in `tools/probes`.
