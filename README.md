# Destroy - Roblox MCP Server

A **MCP server** that bridges LLMs (Cursor, Claude, etc.) and a running **Roblox Game Client** — execute code, inspect scripts, spy on remotes, and more.

Forked from [notpoiu/roblox-executor-mcp](https://github.com/notpoiu/roblox-executor-mcp)

## Features

- **Code Execution & Data Querying** — Run Lua and fetch data from the game client.
- **Script Inspection** — Decompile LocalScripts/ModuleScripts and search across sources.
- **Instance Search** — CSS-like selectors via `QueryDescendants` and hierarchy trees.
- **Remote Spy** — Cobalt integration to intercept, log, block, and ignore Remotes/Bindables.
- **Multi-Client** — Connect multiple Roblox clients simultaneously; target each by `clientId`.
- **Screenshot** — Capture Roblox window screenshots (Windows only).
- **Primary / Secondary** — Multiple MCP instances auto-coordinate; secondaries relay through the primary.

## 📁 Project Structure

```
Destroy/
├── scripts/              # Roblox scripts (run in executor)
│   ├── connector.luau    # Main bridge script
│   ├── Cobalt.luau       # Cobalt remote spy (bundled)
│   └── dump-map.lua       # Game dumper script
│
├── libs/                 # Bundled Lua libraries
│   ├── LuaEncode.lua      # Table serialization
│   └── Lucide.lua        # Icon module
│
├── assets/               # Static assets
│   ├── Logo.png           # Cobalt logo
│   ├── Cobalt-Logo.png    # Cobalt logo alternate
│   ├── lucide-1.png      # Lucide spritesheet 1
│   ├── lucide-2.png      # Lucide spritesheet 2
│   └── roblox-icon-test.png
│
├── src/                  # MCP Server source (TypeScript)
│   └── index.ts
│
├── External/             # Original repositories (reference)
│   ├── cobalt/           # Cobalt source
│   ├── LuaEncode/        # LuaEncode source
│   ├── lucide-roblox-direct/
│   └── RobloxAPI/        # Roblox API reference
│
├── dist/                 # Compiled output
├── node_modules/         # Dependencies
├── package.json
├── tsconfig.json
├── LICENSE
└── README.md
```

## 🚀 Quick Start

### 1. Install dependencies
```bash
npm install
```

### 2. Build
```bash
npm run build
```

### 3. Run server
```bash
npm start
```

### 4. Connect from Roblox
```lua
-- Run in your executor
loadstring(game:HttpGet("https://raw.githubusercontent.com/fluki3-06s/Destroy/main/scripts/connector.luau"))()
```

## 🔧 Configuration

### Cursor

Settings > Features > MCP > Add:
- Name: `roblox-executor-mcp`
- Type: `command`
- Command: `node /path/to/dist/index.js`

## ⚠️ External Dependencies

Some features require online connectivity:

| Service | URL | Purpose |
|---------|-----|---------|
| Medal API | medal.upio.dev/decompile | Script decompilation |
| RobloxAPI | robloxapi.github.io | Class icons (auto-cached) |

## 📜 Licenses

- **Project**: MIT License
- **Cobalt**: Apache License 2.0
- **LuaEncode**: MIT License
- **Lucide Icons**: ISC License
