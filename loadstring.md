# Loadstring documentation

This file documents the supported approach for loading code in a legitimate Roblox Studio project.

## Recommended approach

Use `ModuleScript` instances and `require()` to organize and reuse project code. Keep scripts you run in Studio inside your own experience, and review any code before adding it.

```lua
local MyModule = require(game.ServerScriptService:WaitForChild("MyModule"))
MyModule.Init()
```

## Important

Roblox Studio does not support executor-based `game:HttpGet()` loaders as a normal game-development workflow. Do not run unreviewed remote code. If you maintain this repository for a Roblox Studio experience, move reusable features into reviewed ModuleScripts and document their expected location and API here.
