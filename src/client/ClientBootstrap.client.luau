--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Loader = require(Shared.Modules.Loader)

local modules = Loader.load(script.Parent.Controllers, require :: any)
Loader.run(modules, task.spawn)

if GameConfig.Debug then
	print(`[{GameConfig.Name} v{GameConfig.Version}] Client siap, {#modules} modul Controllers`)
end
