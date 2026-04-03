# Roblox MCP Server

## 📁 Project Structure

```
MCP-Roblox/
├── src/                          # Main server source code
│   ├── index.ts                  # MCP Server entry point
│   └── libs/                    # Bundled libraries (offline)
│       ├── LuaEncode.lua         # Table serialization
│       └── Lucide.lua            # Icon module
│
├── scripts/                      # Roblox scripts (run in executor)
│   ├── connector.luau           # Main bridge script
│   ├── Cobalt.luau              # Cobalt remote spy (bundled)
│   └── dump-map.lua              # Game dumper script
│
├── Assets/                      # Static assets
│   ├── Logo.png                  # Cobalt logo
│   ├── lucide-1.png              # Lucide spritesheet 1
│   ├── lucide-2.png              # Lucide spritesheet 2
│   ├── Cobalt-Logo.png           # Cobalt logo (alternate)
│   └── roblox-icon-test.png       # Roblox API icon test
│
├── External/                    # Original external repositories (git clones)
│   ├── cobalt/                  # Cobalt source (https://github.com/notpoiu/cobalt)
│   ├── LuaEncode/               # LuaEncode source (https://github.com/chadhyatt/LuaEncode)
│   └── lucide-roblox-direct/    # Lucide icons (https://github.com/notpoiu/lucide-roblox-direct)
│
├── dist/                        # Compiled output
├── node_modules/                # Dependencies
├── package.json
├── tsconfig.json
├── LICENSE                      # Project license (MIT)
└── README.md
```

## 🔗 External Dependencies

All external dependencies have been bundled locally for offline use:

| Library | Original Source | Local Path |
|---------|----------------|------------|
| LuaEncode | raw.githubusercontent.com/chadhyatt/LuaEncode | `src/libs/LuaEncode.lua` |
| Cobalt | github.com/notpoiu/cobalt | `scripts/Cobalt.luau` |
| Lucide Icons | raw.githubusercontent.com/deividcomsono/lucide-roblox-direct | `src/libs/Lucide.lua` |
| Lucide Sprites | deividcomsono/lucide-roblox-direct/spritesheets | `Assets/lucide-1.png`, `Assets/lucide-2.png` |
| Cobalt Assets | notpoiu/cobalt/Assets | `Assets/Logo.png` |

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
loadstring(game:HttpGet("https://raw.githubusercontent.com/YOUR_USER/roblox-executor-mcp/main/scripts/connector.luau"))()
```

Or use local path (if uploading scripts manually):
```lua
-- Point to local file or ReplicatedStorage module
```

## 📜 Licenses

- **Project**: MIT License (see `LICENSE`)
- **LuaEncode**: MIT License (see `External/LuaEncode/LICENSE` if exists)
- **Cobalt**: Apache License 2.0 (see `External/cobalt/LICENSE.md`)
- **Lucide Icons**: ISC License
