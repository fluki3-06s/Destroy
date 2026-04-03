--[[
    OPTIMIZED DUMPER V4.0 (LocalPlayer + Full Dump)
    Low-Level: _G, GC, Registry, Enum, Instances, Metatables
    + Remotes, Bindables, Assets, Attributes, Tags, Extra Services
    + Phase 4: ScriptHash, Dependencies, Connections, Strings, Memory,
               AntiCheat, RemoteHooks, AssetMeta, Bytecode, Network,
               Character, Physics, Animation
]]

local CONFIG = {
    DumpScripts = true,
    DumpWorkspace = true,
    DumpGC = true,
    DumpGlobals = true,
    DumpRegistry = true,
    DumpEnum = true,
    DumpInstances = true,
    DumpMetatables = true,
    DumpRemotes = true,
    DumpBindables = true,
    DumpAssets = true,
    DumpAttributes = true,
    DumpTags = true,
    DumpExtraServices = true,
    DumpFuncConstants = true,
    DumpFuncUpvalues = true,
    DumpStringsInGC = true,
    DumpProtos = true,
    DumpScriptBytecode = false,  -- ช้ามาก ปิดไว้ก่อน
    DumpEnvironments = true,
    DumpGuiTree = true,

    -- === NEW: Phase 4 Advanced ===
    DumpScriptHashes = true,        -- getscripthash ทุก script
    DumpScriptDependencies = true,   -- require / ModuleScript dependency map
    DumpConnections = true,          -- ทุก signal connection ที่ถูก bind
    DumpScriptStrings = true,       -- string ทั้งหมดจาก decompiled source
    DumpMemoryPatterns = true,       -- scan หา WalkSpeed, Health, Money ใน GC
    DumpAntiCheat = true,           -- scan หา anti-cheat pattern ใน scripts
    DumpRemoteHooks = false,         -- metatable hook ที่ remote objects
    DumpAssetMetadata = false,       -- ดึง asset info จาก MarketplaceService
    DumpFullBytecode = false,       -- เก็บ bytecode file แยก (ใหญ่มาก)
    DumpNetworkRequests = true,     -- HTTPService request history
    DumpCharacterAnalysis = true,   -- LocalPlayer character แบบละเอียด
    DumpPhysicsWorld = true,       -- PhysicsService, Collision groups
    DumpAnimationData = true,       -- Animation IDs, Animator data

    TimeBudget = 0.03,
    Overwrite = true,
    Verbose = false,  -- true = log ทุก script/object (รก)

    Debug = true,     -- false = เพิ่ม rconsole debug log แบบละเอียด
}

local Services = {
    Players = game:GetService("Players"),
    HttpService = game:GetService("HttpService"),
    RunService = game:GetService("RunService"),
    MarketplaceService = game:GetService("MarketplaceService"),
    CoreGui = game:GetService("CoreGui"),
    CorePackages = game:GetService("CorePackages")
}

local LocalPlayer = Services.Players.LocalPlayer

-- ระบบตรวจสอบ Executor
local isfile = isfile or function(f) return false end
local readfile = readfile or function(f) return "" end
local writefile = writefile or function(f, c) end
local makefolder = makefolder or function(f) end
local isfolder = isfolder or function(f) return false end
local decompile = decompile or function() return "-- Decompile not supported" end
local getproperties = getproperties or nil

-- rconsole stubs (disabled - using plain print)
local rconsoleprint = function() end
local rconsolename = function() end

-- appendfile helper (ถ้า executor ไม่มี appendfile ให้จำลองด้วย readfile+writefile)
local appendfile = appendfile or function(path, text)
    local ok, existing = pcall(readfile, path)
    if not ok or not existing then existing = "" end
    writefile(path, existing .. text)
end

-- path ไฟล์ debug log จะถูกตั้งค่าหลังจากที่ RootFolder ถูกสร้าง
local DebugLogFile = nil

local function DebugLog(section, detail)
    if not CONFIG.Debug then return end
    local line = string.format("[%s][%s] %s", os.date("%X"), tostring(section), tostring(detail))
    if DebugLogFile then
        pcall(function()
            appendfile(DebugLogFile, line .. "\n")
        end)
    end
end

-- Executor API (ใช้ได้เมื่อรันใน executor)
local getgc = getgc or function() return {} end
local getrawmetatable = getrawmetatable or function() return nil end
local getconstant = getconstant or function() return nil end
local getconstants = getconstants or function() return {} end
local getproto = getproto or function() return nil end
local getprotos = getprotos or function() return {} end
local getscriptbytecode = getscriptbytecode or function() return nil end
local getscripthash = getscripthash or function() return nil end
local getsenv = getsenv or function() return nil end
local checkcaller = checkcaller or function() return false end
local hookfunc = hookfunc or function() return function() end end
local getconnections = getconnections or function() return {} end
local debug_getupvalue = debug and debug.getupvalue
local debug_getinfo = debug and debug.getinfo

-- Blacklist
local BlacklistServices = {
    Services.CoreGui,
    Services.CorePackages,
    game:GetService("Chat"),
    game:GetService("TextChatService"),
    game:GetService("LocalizationService")
}

-- ================================================
-- PRINT HELPERS (Plain text output)
-- ================================================

local function rawprint(...)
    local args = {...}
    local parts = {}
    for _, v in ipairs(args) do table.insert(parts, tostring(v)) end
    print(table.concat(parts, " "))
end

local function p_info(text)      rawprint("[*] " .. text) end
local function p_info2(text)      rawprint("    " .. text) end
local function p_ok(text)         rawprint(" [OK] " .. text) end
local function p_ok2(text)        rawprint("     " .. text) end
local function p_warn(text)       rawprint("[!] " .. text) end
local function p_err(text)        rawprint("[x] " .. text) end
local function p_title(text)      rawprint("  " .. text) end
local function p_sub(text)        rawprint("  " .. text) end
local function p_stat(label, value)
    rawprint("  " .. label .. " : " .. value)
end
local function p_phase(name)
    rawprint("")
    rawprint("  ---- " .. name .. " ----")
end
local function p_step(n, total, label)
    rawprint("  Step " .. string.format("%2d/%2d", n, total) .. " | " .. label)
end
local function p_progress(current, total, label)
    local w = 16
    local filled = total > 0 and math.floor((current / total) * w) or 0
    local bar = "[" .. string.rep("#", filled) .. string.rep("-", w - filled) .. "]"
    local pct = total > 0 and math.floor(current / total * 100) or 0
    rawprint("  " .. bar .. " " .. string.format("%3d%%", pct) .. " " .. current .. "/" .. total .. "  " .. label)
end
local function p_done(folder)
    rawprint("")
    rawprint("  +==========================================+")
    rawprint("  |  DONE -- Output: " .. (folder or "workspace"))
    rawprint("  +==========================================+")
    rawprint("")
end
local function p_banner(gameName)
    rawprint("")
    rawprint("  +==========================================+")
    rawprint("  |  OPTIMIZED DUMPER V4.0")
    rawprint("  |  Game: " .. gameName)
    rawprint("  +==========================================+")
end
local Stats = {}
local function Record(key, val)
    if key and val then Stats[key] = tostring(val) end
end
local Quiet = false
local function Log(t, text)
    if t == "Success" and text then
        local name = text:match("Saved ([%w_%.%/%-]+)")
        if name then
            local val = text:match("%((.-)%)") or text:gsub("^Saved [%w_%.]+%s*", "")
            Record(name:gsub("%.json", ""), #val > 0 and val or "ok")
        elseif text:match("Scripts Saved") then
            Record("Scripts", text:match("Scripts Saved: (%d+)"))
        elseif text:match("Saved ") then
            Record("Map", text:gsub("Saved ", ""))
        end
    end
    if Quiet and t == "Info" then return end
    if t == "Success" then p_ok(text)
    elseif t == "Info" then p_info(text)
    elseif t == "Warn" then p_warn(text)
    elseif t == "Error" then p_err(text)
    end
end
local function PrintSummary()
    rawprint("")
    p_phase("DUMP SUMMARY")
    local order = {"Scripts", "MapData/Workspace", "MapData/ReplicatedStorage", "MapData/Lighting", "_G_globals", "gc_objects", "registry", "enums", "instances", "metatables", "remotes", "bindables", "gui_tree", "assets", "attributes", "tags", "extra_services", "func_constants", "func_upvalues", "strings_gc", "protos", "script_bytecode", "environments", "script_hashes", "script_deps", "connections", "script_strings", "memory_patterns", "anticheat_detected", "remote_hooks", "asset_metadata", "bytecode_manifest", "network_requests", "character_analysis", "physics_world", "animation_data"}
    for _, k in ipairs(order) do
        if Stats[k] then
            local label = k:gsub("_", " "):gsub("/", " > ")
            if label:match("^%l") then label = label:sub(1,1):upper()..label:sub(2) end
            p_stat(label, Stats[k])
        end
    end
    rawprint("")
    p_ok("Output: " .. tostring(RootFolder or "workspace"))
end

local ProgressStep, TotalSteps = 0, 35
local CurrentPhase = ""
local PhaseStartStep = 0

local function PhaseHeader(name)
    rawprint("")
    rawprint("  ---- " .. name .. " ----")
    CurrentPhase = name
    PhaseStartStep = ProgressStep
end

local function ProgressBar(step, total, label)
    ProgressStep = step
    local w = 16
    local filled = total > 0 and math.floor((step / total) * w) or 0
    local bar = "[" .. string.rep("#", filled) .. string.rep("-", w - filled) .. "]"
    local pct = total > 0 and math.floor(step / total * 100) or 0
    rawprint("  " .. bar .. " " .. string.format("%3d%%", pct) .. " " .. step .. "/" .. total .. "  " .. label)
end

local function NextStep(label)
    ProgressStep = ProgressStep + 1
    ProgressBar(ProgressStep, TotalSteps, label)
end

local Clock = os.clock()
local function YieldCheck()
    if os.clock() - Clock > CONFIG.TimeBudget then
        Services.RunService.Heartbeat:Wait()
        Clock = os.clock()
    end
end

local function GetGameInfo()
    local success, info = pcall(function()
        return Services.MarketplaceService:GetProductInfo(game.PlaceId)
    end)
    local name = (success and info and info.Name) or game.Name
    name = name:gsub('[/:*?"<>|]', ""):gsub("%s+", "_")
    return name
end

local GameName = GetGameInfo()
local RootFolder = GameName .. "_Dump"
if not isfolder(RootFolder) then makefolder(RootFolder) end

-- ตั้ง path สำหรับ debug log และเคลียร์ไฟล์เดิมทุกครั้งที่รันใหม่
DebugLogFile = RootFolder .. "/debug_log.txt"
pcall(function()
    writefile(DebugLogFile, "-- DUMP DEBUG LOG (" .. os.date("%Y-%m-%d %H:%M:%S") .. ")\n")
end)

local function GetPath(obj)
    local path = obj.Name
    local p = obj.Parent
    while p and p ~= game do
        path = p.Name .. "/" .. path
        p = p.Parent
    end
    return path
end

local function IsIgnored(obj)
    for _, service in ipairs(BlacklistServices) do
        if obj:IsDescendantOf(service) then return true end
    end
    if obj:IsDescendantOf(Services.Players) then
        if not obj:IsDescendantOf(LocalPlayer) then return true end
    end
    for _, player in ipairs(Services.Players:GetPlayers()) do
        if player ~= LocalPlayer and player.Character then
            if obj:IsDescendantOf(player.Character) then return true end
        end
    end
    return false
end

-- ปิดการทำงานของ Script/LocalScript ส่วนใหญ่ก่อน dump (กัน anti-dump ง่าย ๆ)
local function DisableGameScripts()
    Log("Info", "Disabling Scripts / LocalScripts before dump...")
    local disabledCount = 0
    local scanned = 0

    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        scanned += 1
        if scanned % 200 == 0 then
            DebugLog("DisableGameScripts", "scanned=" .. scanned .. " last=" .. obj:GetFullName())
        end

        if (obj:IsA("LocalScript") or obj:IsA("Script")) and not IsIgnored(obj) then
            pcall(function()
                if obj.Enabled ~= nil and obj.Enabled == true then
                    obj.Enabled = false
                    disabledCount = disabledCount + 1
                end
            end)
        end
    end

    Log("Success", "Disabled " .. tostring(disabledCount) .. " scripts")
    task.wait(0.1) -- เผื่อเวลาให้ทุกอย่างหยุดทำงานก่อนเริ่ม dump
end

-- ปิด GUI ของ LocalPlayer ชั่วคราว เพื่อลด visual/anti บางแบบที่ผูกกับ UI
local function DisablePlayerGui()
    local pg = LocalPlayer and LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return end

    Log("Info", "Disabling PlayerGui for LocalPlayer...")
    local count = 0

    local idx = 0
    for _, gui in ipairs(pg:GetChildren()) do
        YieldCheck()
        idx += 1
        if idx % 50 == 0 then
            DebugLog("DisablePlayerGui", "processed=" .. idx .. " last=" .. gui:GetFullName())
        end
        if gui:IsA("ScreenGui") or gui:IsA("LayerCollector") then
            pcall(function()
                if gui.Enabled ~= nil and gui.Enabled == true then
                    gui.Enabled = false
                    count += 1
                end
            end)
        end
    end

    Log("Success", "Disabled " .. tostring(count) .. " PlayerGui roots")
end

-- ตัด connection ที่อาจใช้ heartbeat/render เพื่อตรวจจับ exploit/dump (ถ้า executor รองรับ getconnections)
local function DisconnectSuspiciousConnections()
    if typeof(getconnections) ~= "function" then
        Log("Warn", "getconnections not available, skipping DisconnectSuspiciousConnections")
        return
    end

    Log("Info", "Disconnecting suspicious RunService / character connections...")
    local rs = Services.RunService
    local signals = {
        rs.Heartbeat,
        rs.RenderStepped,
        rs.Stepped,
        LocalPlayer and LocalPlayer.CharacterAdded,
        LocalPlayer and LocalPlayer.CharacterRemoving
    }

    local disconnected = 0

    for _, sig in ipairs(signals) do
        if sig ~= nil then
            local ok, conns = pcall(getconnections, sig)
            if ok and type(conns) == "table" then
                for _, conn in ipairs(conns) do
                    YieldCheck()
                    pcall(function()
                        if conn.Disconnect then
                            conn:Disconnect()
                        elseif conn.Disable then
                            conn:Disable()
                        end
                        disconnected += 1
                    end)
                end
            end
        end
    end

    DebugLog("DisconnectSuspiciousConnections", "disconnected=" .. tostring(disconnected))
    Log("Success", "Disconnected " .. tostring(disconnected) .. " connections")
end

-- ปิด Script/LocalScript ของผู้เล่นคนอื่น (Character + PlayerGui)
local function DisableOtherPlayersScripts()
    Log("Info", "Disabling Scripts for other players...")
    local disabled = 0

    for _, plr in ipairs(Services.Players:GetPlayers()) do
        if plr ~= LocalPlayer then
            -- Character scripts
            if plr.Character then
                local cIdx = 0
                for _, obj in ipairs(plr.Character:GetDescendants()) do
                    YieldCheck()
                    cIdx += 1
                    if cIdx % 50 == 0 then
                        DebugLog("DisableOtherPlayersScripts(Character)", plr.Name .. " idx=" .. cIdx .. " last=" .. obj:GetFullName())
                    end
                    if obj:IsA("LocalScript") or obj:IsA("Script") then
                        pcall(function()
                            if obj.Enabled ~= nil and obj.Enabled == true then
                                obj.Enabled = false
                                disabled += 1
                            end
                        end)
                    end
                end
            end

            -- PlayerGui scripts
            local pg = plr:FindFirstChild("PlayerGui")
            if pg then
                local gIdx = 0
                for _, obj in ipairs(pg:GetDescendants()) do
                    YieldCheck()
                    gIdx += 1
                    if gIdx % 50 == 0 then
                        DebugLog("DisableOtherPlayersScripts(PlayerGui)", plr.Name .. " idx=" .. gIdx .. " last=" .. obj:GetFullName())
                    end
                    if obj:IsA("LocalScript") then
                        pcall(function()
                            if obj.Enabled ~= nil and obj.Enabled == true then
                                obj.Enabled = false
                                disabled += 1
                            end
                        end)
                    end
                end
            end
        end
    end

    Log("Success", "Disabled " .. tostring(disabled) .. " scripts from other players")
end

-- ==========================================
-- 1. DECOMPILE SCRIPT (LocalPlayer Only)
-- ==========================================
local function DumpScripts()
    if not CONFIG.DumpScripts then return end
    Log("Info", "Starting Script Decompilation (LocalPlayer Only)...")
    DebugLog("DumpScripts", "begin")
    
    local ScriptsPath = RootFolder .. "/Scripts"
    if not isfolder(ScriptsPath) then makefolder(ScriptsPath) end

    local list = game:GetDescendants()
    local saved = 0
    local scanned = 0

    for _, obj in ipairs(list) do
        YieldCheck()
        scanned += 1
        if scanned % 200 == 0 then
            DebugLog("DumpScripts", "scanned=" .. scanned .. " last=" .. obj:GetFullName())
        end

        if (obj:IsA("LocalScript") or obj:IsA("ModuleScript")) and not IsIgnored(obj) then
            local relPath = GetPath(obj)
            if CONFIG.Verbose then Log("Info", "Decompiling: " .. relPath) end
            
            if #relPath > 180 then  
                relPath = "LongPath/" .. obj.Name .. "_" .. math.random(1000,9999)
            end

            local fullDir = ScriptsPath
            local parts = {}
            for part in relPath:gmatch("[^/]+") do table.insert(parts, part) end
            local fileName = table.remove(parts)

            local validDir = true
            for _, part in ipairs(parts) do
                local cleanPart = part:gsub('[/:*?"<>|]', "")
                if #cleanPart == 0 then cleanPart = "Unknown" end
                fullDir = fullDir .. "/" .. cleanPart
                if not isfolder(fullDir) then  
                    local s, e = pcall(makefolder, fullDir)
                    if not s then validDir = false; break end
                end
            end

            if validDir then
                local safeName = fileName:gsub('[/:*?"<>|]', "")
                if #safeName == 0 then safeName = "Script" end
                local filePath = fullDir .. "/" .. safeName .. ".lua"

                if not isfile(filePath) or CONFIG.Overwrite then
                    local s, src = pcall(decompile, obj)
                    if s and src and #src > 0 then
                        local wSuccess, wErr = pcall(writefile, filePath, src)
                        if wSuccess then saved = saved + 1
                        else Log("Warn", "Failed to write: " .. safeName) end
                    end
                end
            end
        end
    end
    Log("Success", "Scripts Saved: " .. saved)
end

-- ==========================================
-- 2. MAP DUMP (BasePart, Light, Camera)
-- ==========================================
local function Serialize(val)
    local t = typeof(val)
    if t == "Vector3" then return {X=val.X, Y=val.Y, Z=val.Z}
    elseif t == "CFrame" then return {tostring(val)}
    elseif t == "Color3" then return {R=val.R, G=val.G, B=val.B}
    elseif t == "Instance" then return val:GetFullName()
    else return tostring(val) end
end

local function GetProps(obj)
    local data = {ClassName = obj.ClassName, Name = obj.Name}
    local CommonProps = {"Position", "Size", "Color", "Transparency", "Anchored", "CanCollide", "Reflectance", "Material"}
    for _, prop in ipairs(CommonProps) do
        pcall(function() data[prop] = Serialize(obj[prop]) end)
    end
    return data
end

local function DumpMap()
    if not CONFIG.DumpWorkspace then return end
    Log("Info", "Starting Map Dump (Filtering Others)...")
    local MapFolder = RootFolder .. "/MapData"
    if not isfolder(MapFolder) then makefolder(MapFolder) end

    local Targets = {game.Workspace, game.ReplicatedStorage, game.Lighting}
    
    for _, RootTarget in ipairs(Targets) do
        local ServiceData = {}
        Log("Info", "Scanning: " .. RootTarget.Name)
        
        for _, obj in ipairs(RootTarget:GetDescendants()) do
            YieldCheck()
            if (obj:IsA("BasePart") or obj:IsA("Light") or obj:IsA("Camera")) and not IsIgnored(obj) then
                if CONFIG.Verbose then Log("Info", "Saving Object: " .. GetPath(obj)) end
                table.insert(ServiceData, {Path = GetPath(obj), Props = GetProps(obj)})
            end
        end

        if #ServiceData > 0 then
            pcall(writefile, MapFolder .. "/" .. RootTarget.Name .. ".json", Services.HttpService:JSONEncode(ServiceData))
            Log("Success", "Saved MapData/" .. RootTarget.Name .. " (" .. #ServiceData .. " objects)")
        end
    end
end

-- ==========================================
-- 3. LOW-LEVEL DUMPS
-- ==========================================
local LowLevelPath = RootFolder .. "/LowLevel"
if not isfolder(LowLevelPath) then makefolder(LowLevelPath) end

-- _G (Global) สำหรับ rawset/rawget
-- ใช้ getrenv > getfenv(0) > _G (บาง executor _G ว่างเปล่า)
local getrenv = getrenv or function() return nil end
local function DumpGlobals()
    if not CONFIG.DumpGlobals then return end
    Log("Info", "Dumping _G (rawset/rawget targets)...")
    local env = _G
    if type(getrenv) == "function" then
        local ok, renv = pcall(getrenv)
        if ok and renv and type(renv) == "table" and next(renv) then
            env = renv
        end
    end
    if not next(env) and getfenv and type(getfenv) == "function" then
        local ok, fenv = pcall(getfenv, 0)
        if ok and fenv and type(fenv) == "table" and next(fenv) then
            env = fenv
        end
    end
    local function valToEntry(v)
        local ok, typ = pcall(typeof, v)
        if not ok then return "[error]" end
        if typ == "table" then
            local sub = {}
            pcall(function()
                for sk, sv in pairs(v) do
                    local stok, styp = pcall(typeof, sv)
                    if stok then
                        sub[tostring(sk)] = styp
                    end
                end
            end)
            return { _type = "table", _keys = sub }
        elseif typ == "function" then
            local name = "(anon)"
            if debug_getinfo and type(debug_getinfo) == "function" then
                pcall(function()
                    local info = debug_getinfo(v, "n")
                    if info and info.name then name = info.name end
                end)
            end
            return { _type = "function", _name = name }
        elseif typ == "Instance" then
            local full, cls = nil, nil
            pcall(function() full = v:GetFullName() end)
            pcall(function() cls = v.ClassName end)
            return { _type = "Instance", _full = full or "?", _class = cls or "?" }
        elseif typ == "userdata" or typ == "thread" then
            return { _type = typ }
        else
            return v
        end
    end
    local g = {}
    for k, v in pairs(env) do
        local ok, entry = pcall(valToEntry, v)
        g[tostring(k)] = ok and entry or "[error]"
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, g)
    if ok and j then
        writefile(LowLevelPath .. "/_G_globals.json", j)
        Log("Success", "Saved _G_globals.json (" .. #j .. " bytes)")
    end
end

-- GC objects สำหรับ getgc/hookfunc/setconstant
local function DumpGC()
    if not CONFIG.DumpGC then return end
    Log("Info", "Dumping GC (getgc/hookfunc)...")
    local list = {}
    local n = 0
    local scanned = 0
    pcall(function()
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 1000 == 0 then
                DebugLog("DumpGC", "scanned=" .. scanned)
            end
            local t = type(obj)
            local entry = { _type = t, _addr = tostring(obj) }
            if t == "function" and debug_getinfo and type(debug_getinfo) == "function" then
                pcall(function()
                    local info = debug_getinfo(obj, "nS")
                    if info then
                        entry._name = info.name or "(anon)"
                        entry._source = info.short_src
                    end
                end)
            elseif t == "table" and getrawmetatable then
                local mt = getrawmetatable(obj)
                if mt then entry._has_metatable = true end
            end
            table.insert(list, entry)
            n = n + 1
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/gc_objects.json", j)
        Log("Success", "Saved gc_objects.json (" .. #list .. " objects)")
    end
end

-- Registry (shallow)
local function DumpRegistry()
    if not CONFIG.DumpRegistry or not debug or type(debug.getregistry) ~= "function" then return end
    Log("Info", "Dumping registry...")
    local regData = {}
    local okReg, reg = pcall(debug.getregistry)
    if okReg and reg and type(reg) == "table" then
        local n = 0
        for k, v in pairs(reg) do
            local typ = type(v)
            if typ == "string" or typ == "number" or typ == "boolean" then
                regData[tostring(k)] = v
            else
                regData[tostring(k)] = { _type = typ }
            end
            n = n + 1
        end
        regData._count = n
    else
        regData._error = "getregistry failed"
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, regData)
    if ok and j then
        writefile(LowLevelPath .. "/registry.json", j)
        Log("Success", "Saved registry.json")
    end
end

-- Enum สำหรับค่าคงที่ (แยก pcall ต่อ enum เพื่อไม่ให้ error ตัวเดียวหยุดทั้งหมด)
local function DumpEnum()
    if not CONFIG.DumpEnum then return end
    Log("Info", "Dumping Enum...")
    local enums = {}
    local enumList = {}
    pcall(function() enumList = Enum:GetEnums() end)
    for _, enum in ipairs(enumList) do
        YieldCheck()
        local items = {}
        local okItems, itemList = pcall(function() return enum:GetEnumItems() end)
        if okItems and itemList then
            for _, item in ipairs(itemList) do
                pcall(function()
                    items[item.Name] = item.Value
                end)
            end
        end
        local okName, enumNameVal = pcall(function() return enum.Name end)
        local key = (okName and enumNameVal) or tostring(enum):gsub("^Enum%.", "") or "Unknown"
        enums[key] = items
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, enums)
    if ok and j then
        writefile(LowLevelPath .. "/enums.json", j)
        Log("Success", "Saved enums.json (" .. #j .. " bytes)")
    end
end

-- Instances ทั้งหมด (hierarchy)
local function DumpInstances()
    if not CONFIG.DumpInstances then return end
    Log("Info", "Dumping Instances...")
    local flat = {}
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        table.insert(flat, { Path = obj:GetFullName(), Class = obj.ClassName, Name = obj.Name })
    end
    table.insert(flat, { Path = "game", Class = "DataModel", Name = game.Name })
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, flat)
    if ok and j then
        writefile(LowLevelPath .. "/instances.json", j)
        Log("Success", "Saved instances.json (" .. #flat .. " instances)")
    end
end

-- Metatables สำหรับ setrawmetatable
-- ใช้ getrawmetatable ก่อน ถ้า nil ให้ลอง getmetatable
local getmetatable_safe = getmetatable or (debug and debug.getmetatable)
local function DumpMetatables()
    if not CONFIG.DumpMetatables then return end
    Log("Info", "Scanning metatables...")
    local mtList = {}
    local seen = {}
    local function addMT(obj, source)
        if type(obj) ~= "table" then return end
        local mt = nil
        if getrawmetatable and type(getrawmetatable) == "function" then
            local ok, r = pcall(getrawmetatable, obj)
            if ok then mt = r end
        end
        if not mt and getmetatable_safe then
            local ok, r = pcall(getmetatable_safe, obj)
            if ok then mt = r end
        end
        if mt and not seen[mt] then
            seen[mt] = true
            local info = { _addr = tostring(mt), _from = source or "gc" }
            pcall(function()
                for k, v in pairs(mt) do info[tostring(k)] = type(v) end
            end)
            table.insert(mtList, info)
        end
    end
    pcall(function()
        for i, obj in ipairs(getgc()) do
            YieldCheck()
            addMT(obj, "gc")
        end
    end)
    pcall(function()
        local t = {}
        setmetatable(t, { __index = function() return 1 end })
        addMT(t, "test")
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, mtList)
    if ok and j then
        writefile(LowLevelPath .. "/metatables.json", j)
        Log("Success", "Saved metatables.json (" .. #mtList .. " unique, " .. #j .. " bytes)")
    else
        Log("Warn", "metatables.json save failed")
    end
end

-- ==========================================
-- 9. REMOTES (RemoteEvent, RemoteFunction)
-- ==========================================
local function DumpRemotes()
    if not CONFIG.DumpRemotes then return end
    Log("Info", "Dumping Remotes...")
    local remotes = { events = {}, functions = {} }
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        if obj:IsA("RemoteEvent") then
            table.insert(remotes.events, { path = obj:GetFullName(), name = obj.Name })
        elseif obj:IsA("RemoteFunction") then
            table.insert(remotes.functions, { path = obj:GetFullName(), name = obj.Name })
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, remotes)
    if ok and j then
        writefile(LowLevelPath .. "/remotes.json", j)
        Log("Success", "Saved remotes.json (" .. #remotes.events .. " events, " .. #remotes.functions .. " functions)")
    end
end

-- ==========================================
-- 10. BINDABLES
-- ==========================================
local function DumpBindables()
    if not CONFIG.DumpBindables then return end
    Log("Info", "Dumping Bindables...")
    local bindables = { events = {}, functions = {} }
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        if obj:IsA("BindableEvent") then
            table.insert(bindables.events, { path = obj:GetFullName(), name = obj.Name })
        elseif obj:IsA("BindableFunction") then
            table.insert(bindables.functions, { path = obj:GetFullName(), name = obj.Name })
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, bindables)
    if ok and j then
        writefile(LowLevelPath .. "/bindables.json", j)
        Log("Success", "Saved bindables.json")
    end
end

-- ==========================================
-- 11. ASSET IDs (Decal, Sound, Mesh, Texture)
-- ==========================================
local function DumpAssets()
    if not CONFIG.DumpAssets then return end
    Log("Info", "Dumping Asset IDs...")
    local assets = {}
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        local ids = {}
        pcall(function()
            if obj:IsA("Decal") then ids.texture = tostring(obj.Texture) end
            if obj:IsA("Texture") then ids.texture = tostring(obj.Texture) end
            if obj:IsA("Sound") then ids.sound = tostring(obj.SoundId) end
            if obj:IsA("MeshPart") then ids.mesh = tostring(obj.MeshId) end
            if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then ids.image = tostring(obj.Image) end
            if obj:IsA("VideoFrame") then ids.video = tostring(obj.Video) end
            if obj:IsA("Sky") then ids.skybox = tostring(obj.SkyboxFt) end
        end)
        if next(ids) then
            table.insert(assets, { path = obj:GetFullName(), class = obj.ClassName, ids = ids })
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, assets)
    if ok and j then
        writefile(LowLevelPath .. "/assets.json", j)
        Log("Success", "Saved assets.json (" .. #assets .. " objects)")
    end
end

-- ==========================================
-- 12. INSTANCE ATTRIBUTES
-- ==========================================
local function DumpAttributes()
    if not CONFIG.DumpAttributes then return end
    Log("Info", "Dumping Attributes...")
    local list = {}
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        local ok, attrs = pcall(function() return obj:GetAttributes() end)
        if ok and attrs and next(attrs) then
            table.insert(list, { path = obj:GetFullName(), class = obj.ClassName, attributes = attrs })
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/attributes.json", j)
        Log("Success", "Saved attributes.json (" .. #list .. " instances)")
    end
end

-- ==========================================
-- 13. TAGS (CollectionService)
-- ==========================================
local function DumpTags()
    if not CONFIG.DumpTags then return end
    Log("Info", "Dumping Tags...")
    local CollectionService = nil
    pcall(function() CollectionService = game:GetService("CollectionService") end)
    if not CollectionService then return end
    local allTags = {}
    pcall(function()
        for _, tag in ipairs(CollectionService:GetTags()) do
            local instances = {}
            for _, obj in ipairs(CollectionService:GetTagged(tag)) do
                table.insert(instances, obj:GetFullName())
            end
            allTags[tag] = instances
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, allTags)
    if ok and j then
        writefile(LowLevelPath .. "/tags.json", j)
        Log("Success", "Saved tags.json")
    end
end

-- ==========================================
-- 14. EXTRA SERVICES (ServerStorage, ReplicatedFirst, etc.)
-- ==========================================
local function DumpExtraServices()
    if not CONFIG.DumpExtraServices then return end
    Log("Info", "Dumping extra services...")
    local extra = {}
    local svcNames = {"ServerStorage", "ReplicatedStorage", "ReplicatedFirst", "StarterGui", "StarterPack", "StarterPlayer", "SoundService", "Workspace"}
    for _, name in ipairs(svcNames) do
        local ok, svc = pcall(game.GetService, game, name)
        if ok and svc then
            local items = {}
            pcall(function()
                for _, child in ipairs(svc:GetDescendants()) do
                    table.insert(items, { path = child:GetFullName(), class = child.ClassName, name = child.Name })
                end
            end)
            extra[name] = { count = #items, sample = {} }
            for i = 1, math.min(500, #items) do extra[name].sample[i] = items[i] end
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, extra)
    if ok and j then
        writefile(LowLevelPath .. "/extra_services.json", j)
        Log("Success", "Saved extra_services.json")
    end
end

-- ==========================================
-- 14b. GUI TREE (ScreenGui, Frame, TextLabel, etc.)
-- ==========================================
local function DumpGuiTree()
    if not CONFIG.DumpGuiTree then return end
    Log("Info", "Dumping Gui Tree...")
    local function guiProps(obj)
        local p = { name = obj.Name, class = obj.ClassName }
        pcall(function()
            if obj:IsA("GuiObject") then
                p.position = tostring(obj.Position)
                p.size = tostring(obj.Size)
                p.visible = obj.Visible
            end
            if obj:IsA("TextLabel") or obj:IsA("TextButton") or obj:IsA("TextBox") then p.text = obj.Text end
            if obj:IsA("ImageLabel") or obj:IsA("ImageButton") then p.image = tostring(obj.Image) end
        end)
        return p
    end
    local function walkGui(parent, depth)
        if depth > 20 then return nil end
        local children = {}
        pcall(function()
            for _, child in ipairs(parent:GetChildren()) do
                YieldCheck()
                if child:IsA("GuiObject") or child:IsA("ScreenGui") or child:IsA("GuiMain") or child:IsA("LayerCollector") then
                    local node = guiProps(child)
                    node.children = walkGui(child, depth + 1) or {}
                    table.insert(children, node)
                end
            end
        end)
        return children
    end
    local gui = {}
    pcall(function()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        if pg then
            for _, sg in ipairs(pg:GetChildren()) do
                if sg:IsA("ScreenGui") and not IsIgnored(sg) then
                    table.insert(gui, { name = sg.Name, class = sg.ClassName, children = walkGui(sg, 0) or {} })
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, gui)
    if ok and j then
        writefile(LowLevelPath .. "/gui_tree.json", j)
        local count = 0
        for _ in j:gmatch('"class"') do count = count + 1 end
        Log("Success", "Saved gui_tree.json (" .. count .. " elements)")
    end
end

-- ==========================================
-- 15. FUNCTION CONSTANTS (setconstant targets)
-- ==========================================
local function DumpFuncConstants()
    if not CONFIG.DumpFuncConstants then return end
    Log("Info", "Dumping Function Constants (setconstant targets)...")
    local list = {}
    local keywords = {"FireServer", "InvokeServer", "Remote", "walk", "speed", "health", "damage", "money", "cash", "hack", "check", "validate"}
    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 500 == 0 then
                DebugLog("DumpFuncConstants", "scanned=" .. scanned)
            end
            if type(obj) == "function" then
                local ok, consts = pcall(getconstants, obj)
                if ok and consts and #consts > 0 then
                    local name = "(anon)"
                    if debug_getinfo then pcall(function() local i = debug_getinfo(obj, "n"); name = i and i.name or name end) end
                    for i, c in ipairs(consts) do
                        if type(c) == "string" and #c > 2 then
                            for _, kw in ipairs(keywords) do
                                if c:lower():find(kw:lower()) then
                                    table.insert(list, { _name = name, _addr = tostring(obj), index = i, value = c })
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/func_constants.json", j)
        Log("Success", "Saved func_constants.json (" .. #list .. " setconstant targets)")
    end
end

-- ==========================================
-- 16. FUNCTION UPVALUES (setupvalue targets)
-- ==========================================
local function DumpFuncUpvalues()
    if not CONFIG.DumpFuncUpvalues or not debug_getupvalue then return end
    Log("Info", "Dumping Function Upvalues (setupvalue targets)...")
    local list = {}
    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 500 == 0 then
                DebugLog("DumpFuncUpvalues", "scanned=" .. scanned)
            end
            if type(obj) == "function" then
                local name = "(anon)"
                if debug_getinfo then pcall(function() local i = debug_getinfo(obj, "n"); name = i and i.name or name end) end
                local ups = {}
                for idx = 1, 256 do
                    local ok, n, v = pcall(debug_getupvalue, obj, idx)
                    if not ok or not n then break end
                    local vt = type(v)
                    ups[n] = (vt == "number" or vt == "string" or vt == "boolean") and tostring(v) or vt
                end
                if next(ups) then
                    table.insert(list, { _name = name, _addr = tostring(obj), upvalues = ups })
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/func_upvalues.json", j)
        Log("Success", "Saved func_upvalues.json (" .. #list .. " functions)")
    end
end

-- ==========================================
-- 17. STRINGS IN GC (API keys, URLs, secrets)
-- ==========================================
local function DumpStringsInGC()
    if not CONFIG.DumpStringsInGC then return end
    Log("Info", "Dumping Strings in GC...")
    local seen = {}
    local strings = {}
    local interesting = {"http", "api", "key", "token", "secret", "password", "roblox", "discord", "webhook", "rbxassetid"}
    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 500 == 0 then
                DebugLog("DumpStringsInGC", "scanned=" .. scanned .. " strings=" .. #strings)
            end
            if type(obj) == "string" and #obj > 4 and #obj < 500 and not seen[obj] then
                seen[obj] = true
                local lower = obj:lower()
                for _, kw in ipairs(interesting) do
                    if lower:find(kw) then
                        table.insert(strings, obj)
                        break
                    end
                end
            elseif type(obj) == "table" then
                for _, v in pairs(obj) do
                    if type(v) == "string" and #v > 4 and #v < 500 and not seen[v] then
                        seen[v] = true
                        local lower = v:lower()
                        for _, kw in ipairs(interesting) do
                            if lower:find(kw) then
                                table.insert(strings, v)
                                break
                            end
                        end
                    end
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, strings)
    if ok and j then
        writefile(LowLevelPath .. "/strings_gc.json", j)
        Log("Success", "Saved strings_gc.json (" .. #strings .. " interesting strings)")
    end
end

-- ==========================================
-- 18. PROTOS (getprotos - Lua bytecode)
-- ==========================================
local function DumpProtos()
    if not CONFIG.DumpProtos or type(getprotos) ~= "function" then return end
    Log("Info", "Dumping Protos...")
    local list = {}
    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 500 == 0 then
                DebugLog("DumpProtos", "scanned=" .. scanned .. " funcs=" .. #list)
            end
            if type(obj) == "function" then
                local ok, protos = pcall(getprotos, obj)
                if ok and protos and #protos > 0 then
                    local name = "(anon)"
                    if debug_getinfo then pcall(function() local i = debug_getinfo(obj, "n"); name = i and i.name or name end) end
                    table.insert(list, { _name = name, _addr = tostring(obj), proto_count = #protos })
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/protos.json", j)
        Log("Success", "Saved protos.json (" .. #list .. " functions)")
    end
end

-- ==========================================
-- 19. SCRIPT BYTECODE
-- ==========================================
local function DumpScriptBytecode()
    if not CONFIG.DumpScriptBytecode or type(getscriptbytecode) ~= "function" then return end
    Log("Info", "Dumping Script Bytecode...")
    local list = {}
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        if obj:IsA("LuaSourceContainer") then
            local ok, bc = pcall(getscriptbytecode, obj)
            if ok and bc and type(bc) == "string" and #bc > 0 then
                table.insert(list, { path = obj:GetFullName(), size = #bc })
            end
        end
    end
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, list)
    if ok and j then
        writefile(LowLevelPath .. "/script_bytecode.json", j)
        Log("Success", "Saved script_bytecode.json (" .. #list .. " scripts)")
    end
end

-- ==========================================
-- 20. ENVIRONMENTS (getfenv of key refs)
-- ==========================================
local function DumpEnvironments()
    if not CONFIG.DumpEnvironments or not getfenv or type(getfenv) ~= "function" then return end
    Log("Info", "Dumping Environments...")
    local getrenv = getrenv or function() return nil end
    local envs = {}
    pcall(function()
        local env = _G
        if type(getrenv) == "function" then
            local ok, r = pcall(getrenv)
            if ok and r and next(r) then env = r end
        end
        envs._G_keys = {}
        for k in pairs(env) do table.insert(envs._G_keys, tostring(k)) end
        local ok2, curr = pcall(getfenv, 0)
        if ok2 and curr and type(curr) == "table" then
            envs.current_keys = {}
            for k in pairs(curr) do table.insert(envs.current_keys, tostring(k)) end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, envs)
    if ok and j then
        writefile(LowLevelPath .. "/environments.json", j)
        Log("Success", "Saved environments.json")
    end
end

-- ==========================================
-- 21. SCRIPT HASHES (getscripthash)
-- ==========================================
local function DumpScriptHashes()
    if not CONFIG.DumpScriptHashes or type(getscripthash) ~= "function" then return end
    Log("Info", "Dumping Script Hashes...")
    local hashes = {}
    local scanned = 0
    pcall(function()
        for _, obj in ipairs(game:GetDescendants()) do
            YieldCheck()
            scanned += 1
            if scanned % 200 == 0 then
                DebugLog("DumpScriptHashes", "scanned=" .. scanned)
            end
            if obj:IsA("LuaSourceContainer") then
                local ok, h = pcall(getscripthash, obj)
                if ok and h and type(h) == "string" and #h > 0 then
                    hashes[obj:GetFullName()] = {
                        hash = h,
                        class = obj.ClassName,
                        source = tostring(obj)
                    }
                end
            end
        end
    end)
    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, hashes)
    if ok and j then
        writefile(LowLevelPath .. "/script_hashes.json", j)
        Log("Success", "Saved script_hashes.json (" .. #hashes .. " scripts)")
    end
end

-- ==========================================
-- 22. SCRIPT DEPENDENCIES (ModuleScript require graph)
-- ==========================================
local function DumpScriptDependencies()
    if not CONFIG.DumpScriptDependencies then return end
    Log("Info", "Dumping Script Dependencies...")
    local modules = {}     -- module path -> {used_by: [], refs_count}
    local moduleIndex = {} -- quick lookup by name
    local scanned = 0

    -- Phase 1: index ทุก ModuleScript
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        scanned += 1
        if scanned % 500 == 0 then
            DebugLog("DumpScriptDependencies", "indexing scanned=" .. scanned)
        end
        if obj:IsA("ModuleScript") and not IsIgnored(obj) then
            local path = obj:GetFullName()
            modules[path] = {
                name = obj.Name,
                class = obj.ClassName,
                used_by = {},
                ref_paths = {}
            }
            moduleIndex[obj.Name:lower()] = path
            moduleIndex[path:lower()] = path
        end
    end

    -- Phase 2: search ทุก script หา require/GetModule
    local consumerCount = 0
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        if (obj:IsA("LocalScript") or obj:IsA("ModuleScript") or obj:IsA("Script"))
           and not IsIgnored(obj) then
            local ok, src = pcall(decompile, obj)
            if ok and src then
                local consumerPath = obj:GetFullName()
                consumerCount = consumerCount + 1
                -- pattern: require(path), GetModule(path), module(path)
                for modPath in src:gmatch('require%s*%(?%s*([%w_]+)%)?') do
                    modPath = modPath:gsub("^game%.", ""):gsub("^Game%.", "")
                    local target = moduleIndex[modPath:lower()]
                    if target and target ~= consumerPath then
                        local entry = modules[target]
                        if entry then
                            local already = false
                            for _, v in ipairs(entry.used_by) do
                                if v == consumerPath then already = true; break end
                            end
                            if not already then
                                table.insert(entry.used_by, consumerPath)
                            end
                        end
                    end
                end
                -- also search for GetModules / ReplicatedStorage:WaitForChild
                for wfPath in src:gmatch('WaitForChild%s*%(?%s*"([^"]+)"') do
                    local target = moduleIndex[wfPath:lower()]
                    if target and target ~= consumerPath then
                        local entry = modules[target]
                        if entry then
                            local already = false
                            for _, v in ipairs(entry.ref_paths) do
                                if v == consumerPath then already = true; break end
                            end
                            if not already then
                                table.insert(entry.ref_paths, consumerPath)
                            end
                        end
                    end
                end
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, modules)
    if ok and j then
        writefile(LowLevelPath .. "/script_deps.json", j)
        Log("Success", "Saved script_deps.json (" .. consumerCount .. " consumers scanned)")
    end
end

-- ==========================================
-- 23. CONNECTIONS (all bound signals)
-- ==========================================
local function DumpConnections()
    if typeof(getconnections) ~= "function" then
        Log("Warn", "getconnections not available, skipping connections")
        return
    end
    if not CONFIG.DumpConnections then return end
    Log("Info", "Dumping Connections...")
    local all = {}
    local sigCache = {}
    local scanned = 0

    pcall(function()
        -- เก็บ signals จาก game services ที่เป็น common event sources
        local eventSources = {}
        for _, svc in ipairs({Services.RunService, game:GetService("UserInputService"),
            game:GetService("GuiService"), game:GetService("Players")}) do
            for _, child in ipairs(svc:GetChildren()) do
                if type(child) == "userdata" then
                    table.insert(eventSources, child)
                end
            end
        end

        -- จาก BindableEvents / BindableFunctions
        for _, obj in ipairs(game:GetDescendants()) do
            YieldCheck()
            scanned += 1
            if scanned % 300 == 0 then
                DebugLog("DumpConnections", "scanned=" .. scanned)
            end
            if obj:IsA("BindableEvent") or obj:IsA("BindableFunction") then
                table.insert(eventSources, obj)
            end
        end

        -- RunService standard events
        local rs = Services.RunService
        local rsEvents = {rs.Heartbeat, rs.RenderStepped, rs.Stepped, rs.Heartbeat}
        for _, e in ipairs(rsEvents) do table.insert(eventSources, e) end

        -- Players events
        local plrs = Services.Players
        table.insert(eventSources, plrs.PlayerAdded)
        table.insert(eventSources, plrs.PlayerRemoving)
        if plrs.LocalPlayer then
            table.insert(eventSources, plrs.LocalPlayer.CharacterAdded)
            table.insert(eventSources, plrs.LocalPlayer.CharacterRemoving)
        end

        for _, sig in ipairs(eventSources) do
            if sig ~= nil then
                local sigKey = tostring(sig)
                if not sigCache[sigKey] then
                    sigCache[sigKey] = true
                    local ok, conns = pcall(getconnections, sig)
                    if ok and conns then
                        for _, conn in ipairs(conns) do
                            YieldCheck()
                            local entry = { signal = sigKey }
                            pcall(function()
                                if conn.Function and debug_getinfo then
                                    local fi = debug_getinfo(conn.Function, "nSl")
                                    if fi then
                                        entry.func_name = fi.name or "(anon)"
                                        entry.func_source = fi.short_src or "C"
                                        entry.func_line = fi.linedefined or 0
                                    end
                                end
                                entry.func_addr = tostring(conn.Function)
                                entry.is_lua = conn.Function and type(conn.Function) == "function"
                            end)
                            table.insert(all, entry)
                        end
                    end
                end
            end
        end
    end)

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, all)
    if ok and j then
        writefile(LowLevelPath .. "/connections.json", j)
        Log("Success", "Saved connections.json (" .. #all .. " connections)")
    end
end

-- ==========================================
-- 24. SCRIPT STRINGS (all strings from decompiled source)
-- ==========================================
local function DumpScriptStrings()
    if not CONFIG.DumpScriptStrings then return end
    Log("Info", "Extracting strings from decompiled scripts...")
    local strings = {}
    local seen = {}
    local scanned = 0

    local blacklist = {
        ["game"] = true, ["local"] = true, ["then"] = true,
        ["true"] = true, ["false"] = true, ["nil"] = true,
        ["end"] = true, ["function"] = true, ["return"] = true,
        ["table"] = true, ["string"] = true, ["number"] = true,
        ["if"] = true, ["else"] = true, ["for"] = true, ["while"] = true,
    }

    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        scanned += 1
        if scanned % 300 == 0 then
            DebugLog("DumpScriptStrings", "scanned=" .. scanned .. " strings=" .. #strings)
        end
        if (obj:IsA("LocalScript") or obj:IsA("ModuleScript")) and not IsIgnored(obj) then
            local ok, src = pcall(decompile, obj)
            if ok and src then
                local path = obj:GetFullName()
                for s in src:gmatch('"([^"]{3,120})"') do
                    if not blacklist[s] and not seen[s] then
                        seen[s] = true
                        table.insert(strings, { path = path, value = s })
                    end
                end
                for s in src:gmatch("'([^'%s]{3,120})'") do
                    if not blacklist[s] and not seen[s] then
                        seen[s] = true
                        table.insert(strings, { path = path, value = s })
                    end
                end
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, strings)
    if ok and j then
        writefile(LowLevelPath .. "/script_strings.json", j)
        Log("Success", "Saved script_strings.json (" .. #strings .. " strings)")
    end
end

-- ==========================================
-- 25. MEMORY PATTERNS (WalkSpeed, JumpPower, Money, Health, etc.)
-- ==========================================
local function DumpMemoryPatterns()
    if not CONFIG.DumpMemoryPatterns then return end
    Log("Info", "Scanning memory patterns...")
    local results = {}
    local patterns = {
        { name = "WalkSpeed",     keywords = {"walkspeed","walk_speed","WalkSpeed","ws"} },
        { name = "JumpPower",     keywords = {"jumppower","jump_power","JumpPower","jp"} },
        { name = "Health",        keywords = {"health","maxhealth","max_health","Health","CurrentHealth"} },
        { name = "Money",         keywords = {"money","cash","balance","coins","Coin","Currency","gold"} },
        { name = "Teleport",      keywords = {"teleport","tp","warp","warpTo","SetPrimaryPartCFrame"} },
        { name = "Admin",         keywords = {"admin","sudo","owner","mod","kick","ban"} },
        { name = "ESP",           keywords = {"esp","chams","highlight","box","name ESP"} },
        { name = "Aimbot",        keywords = {"aimbot","silentaim","target","lock"} },
        { name = "AntiVoid",      keywords = {"antivoid","void","fall"} },
        { name = "AntiAFK",       keywords = {"antiafk","afk","idle","anticheat"} },
        { name = "SpeedHack",     keywords = {"speedhack","setspeed","fast","hasted"} },
        { name = "Fly",           keywords = {"fly","hover","airwalk","noclip"} },
        { name = "InfJump",       keywords = {"infjump","infinitejump","doublejump"} },
        { name = "TeleportGun",   keywords = {"teleportGun","tpg","teleportGun"} },
        { name = "Xray",          keywords = {"xray","wallhack","seehidden","transparency"} },
        { name = "ServerHop",     keywords = {"serverhop","shuffle","rejoin","hop"} },
        { name = "DataStore",     keywords = {"DataStoreService","GetAsync","SetAsync","UpdateAsync","datastore"} },
    }

    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 1000 == 0 then
                DebugLog("DumpMemoryPatterns", "scanned=" .. scanned .. " results=" .. #results)
            end
            if type(obj) == "table" then
                for _, pat in ipairs(patterns) do
                    for k, v in pairs(obj) do
                        if type(k) == "string" then
                            for _, kw in ipairs(pat.keywords) do
                                if k:lower():find(kw:lower()) then
                                    local entry = {
                                        pattern = pat.name,
                                        key = tostring(k),
                                        value_type = type(v),
                                        addr = tostring(obj),
                                        value_preview = tostring(v):sub(1, 100)
                                    }
                                    if type(v) == "number" then
                                        entry.value_num = v
                                    elseif type(v) == "boolean" then
                                        entry.value_bool = v
                                    elseif type(v) == "string" then
                                        entry.value_str = v:sub(1, 200)
                                    elseif type(v) == "table" then
                                        entry.sub_keys = {}
                                        local cnt = 0
                                        for sk in pairs(v) do
                                            table.insert(entry.sub_keys, tostring(sk))
                                            cnt = cnt + 1
                                            if cnt > 10 then break end
                                        end
                                    end
                                    table.insert(results, entry)
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, results)
    if ok and j then
        writefile(LowLevelPath .. "/memory_patterns.json", j)
        Log("Success", "Saved memory_patterns.json (" .. #results .. " matches)")
    end
end

-- ==========================================
-- 26. ANTI-CHEAT DETECTION
-- ==========================================
local function DumpAntiCheat()
    if not CONFIG.DumpAntiCheat then return end
    Log("Info", "Scanning Anti-Cheat indicators...")
    local suspects = {}
    local acKeywords = {
        { kw = "anticheat",         label = "anti_cheat_generic" },
        { kw = "anti_cheat",        label = "anti_cheat_generic" },
        { kw = "sentinel",          label = "sentinel_based" },
        { kw = "hookmetatable",     label = "hook_metatable" },
        { kw = "checkcaller",       label = "check_caller" },
        { kw = "exploit",           label = "exploit_detector" },
        { kw = "dumper",            label = "dump_detector" },
        { kw = "injector",          label = "injector_detector" },
        { kw = "getconnections",     label = "connection_monitor" },
        { kw = "getgenv",           label = "env_inspection" },
        { kw = "getrawmetatable",   label = "mt_inspection" },
        { kw = "isfile",            label = "file_api_access" },
        { kw = "readfile",          label = "file_read" },
        { kw = "setreadonly",       label = "readonly_toggle" },
        { kw = "hookfunc",          label = "hookfunc_usage" },
        { kw = "newcquel",          label = "cquel_anticheat" },
        { kw = "a_40b7_b",          label = "vape_detector" },
        { kw = "VectorSwploit",     label = "vector_swploit" },
        { kw = "NotifyAboutAttack",  label = "notif_attack" },
        { kw = "GetSecurity",       label = "security_check" },
        { kw = "CheckCall",         label = "call_check" },
        { kw = "warnPlayer",        label = "player_warn" },
        { kw = "kickPlayer",        label = "player_kick" },
        { kw = "TeleportHack",      label = "teleport_hack" },
        { kw = "SpeedMultiplier",   label = "speed_multiplier" },
        { kw = "NoClipDetect",      label = "noclip_detector" },
        { kw = "WalkSpeedMonitor",  label = "speed_monitor" },
        { kw = "JumpedTimes",       label = "jump_monitor" },
        { kw = "GetMouse",          label = "mouse_monitor" },
        { kw = "VirtualInputManager", label = "input_injection" },
    }

    local scanned = 0
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        scanned += 1
        if scanned % 200 == 0 then
            DebugLog("DumpAntiCheat", "scanned=" .. scanned .. " suspects=" .. #suspects)
        end
        if obj:IsA("LocalScript") and not IsIgnored(obj) then
            local ok, src = pcall(decompile, obj)
            if ok and src then
                local matchedLabels = {}
                local matchedKws = {}
                for _, entry in ipairs(acKeywords) do
                    local count = 0
                    for _ in src:lower():gmatch(entry.kw:lower()) do
                        count = count + 1
                    end
                    if count > 0 then
                        table.insert(matchedLabels, entry.label .. "(x" .. count .. ")")
                        table.insert(matchedKws, entry.kw)
                    end
                end
                if #matchedLabels > 0 then
                    table.insert(suspects, {
                        path = obj:GetFullName(),
                        matched_labels = matchedLabels,
                        matched_keywords = matchedKws,
                        size = #src,
                        confidence = #matchedLabels
                    })
                end
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, suspects)
    if ok and j then
        writefile(LowLevelPath .. "/anticheat_detected.json", j)
        Log("Success", "Saved anticheat_detected.json (" .. #suspects .. " suspects)")
    end
end

-- ==========================================
-- 27. REMOTE HOOKS (metatable hooks on remotes)
-- ==========================================
local function DumpRemoteHooks()
    if not CONFIG.DumpRemoteHooks then return end
    Log("Info", "Scanning Remote Hooks...")
    local hooked = {}
    local seen = {}

    pcall(function()
        local scanned = 0
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            scanned += 1
            if scanned % 500 == 0 then
                DebugLog("DumpRemoteHooks", "scanned=" .. scanned .. " hooked=" .. #hooked)
            end
            if type(obj) == "table" then
                local mt = nil
                if getrawmetatable and type(getrawmetatable) == "function" then
                    local ok, r = pcall(getrawmetatable, obj)
                    if ok then mt = r end
                end
                if mt then
                    for k, v in pairs(mt) do
                        if type(k) == "string" then
                            local hookMethods = {
                                ["FireServer"] = "fireserver",
                                ["InvokeServer"] = "invokeserver",
                                ["Fire"] = "bindable_fire",
                                ["Invoke"] = "bindable_invoke",
                                ["SendCallback"] = "callback_send",
                                ["OnClientEvent"] = "client_event",
                                ["OnServerEvent"] = "server_event",
                                ["SetAttribute"] = "attribute_set",
                            }
                            if hookMethods[k] then
                                local key = tostring(obj) .. "|" .. k
                                if not seen[key] then
                                    seen[key] = true
                                    local entry = {
                                        table_addr = tostring(obj),
                                        table_type = type(v),
                                        metamethod = k,
                                        hook_type = hookMethods[k]
                                    }
                                    if type(v) == "function" and debug_getinfo then
                                        pcall(function()
                                            local fi = debug_getinfo(v, "nSl")
                                            if fi then
                                                entry.func_name = fi.name or "(anon)"
                                                entry.func_source = fi.short_src
                                            end
                                        end)
                                    end
                                    table.insert(hooked, entry)
                                end
                            end
                        end
                    end
                end
            end
        end
    end)

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, hooked)
    if ok and j then
        writefile(LowLevelPath .. "/remote_hooks.json", j)
        Log("Success", "Saved remote_hooks.json (" .. #hooked .. " hooks)")
    end
end

-- ==========================================
-- 28. ASSET METADATA (MarketplaceService info)
-- ==========================================
local function DumpAssetMetadata()
    if not CONFIG.DumpAssetMetadata then return end
    Log("Info", "Dumping Asset Metadata...")
    local assetMap = {}  -- assetId -> metadata
    local idQueue = {}

    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        pcall(function()
            local rawId = nil
            if obj:IsA("Decal") or obj:IsA("Texture") then
                rawId = obj.Texture:match("%d+")
            elseif obj:IsA("Sound") then
                rawId = obj.SoundId:match("%d+")
            elseif obj:IsA("MeshPart") then
                rawId = obj.MeshId:match("%d+")
            elseif obj:IsA("ImageLabel") or obj:IsA("ImageButton") then
                rawId = obj.Image:match("%d+")
            elseif obj:IsA("VideoFrame") then
                rawId = obj.Video:match("%d+")
            elseif obj:IsA("Animation") then
                rawId = obj.AnimationId:match("%d+")
            elseif obj:IsA("ParticleEmitter") or obj:IsA("Trail") then
                local ok, attrs = pcall(function() return obj:GetAttribute("AssetId") end)
                if ok and attrs then rawId = tostring(attrs):match("%d+") end
            end
            if rawId then
                local id = tonumber(rawId)
                if id and not assetMap[id] and not idQueue[id] then
                    idQueue[id] = true
                end
            end
        end)
    end

    -- fetch metadata for each unique asset ID (batch to avoid rate limit)
    local ids = {}
    for id in pairs(idQueue) do table.insert(ids, id) end
    local fetched = 0
    for i, id in ipairs(ids) do
        YieldCheck()
        if i % 10 == 0 then
            DebugLog("DumpAssetMetadata", "fetched=" .. fetched .. "/" .. #ids)
            task.wait(0.05)  -- avoid MarketplaceService rate limit
        end
        local ok, info = pcall(Services.MarketplaceService.GetProductInfo,
            Services.MarketplaceService, id)
        if ok and info then
            fetched = fetched + 1
            assetMap[id] = {
                name = info.Name or "unknown",
                creator = (info.Creator and info.Creator.Name) or "unknown",
                asset_type_id = info.AssetTypeId or 0,
                description = (info.Description or ""):sub(1, 200),
                created = info.Created or "",
                updated = info.Updated or "",
                is_public = info.IsPublic or false,
            }
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, assetMap)
    if ok and j then
        writefile(LowLevelPath .. "/asset_metadata.json", j)
        Log("Success", "Saved asset_metadata.json (" .. fetched .. " assets)")
    end
end

-- ==========================================
-- 29. FULL BYTECODE (separate .bc files)
-- ==========================================
local function DumpFullBytecode()
    if not CONFIG.DumpFullBytecode or type(getscriptbytecode) ~= "function" then return end
    Log("Info", "Dumping Full Bytecode (separate files)...")
    local bcPath = LowLevelPath .. "/bytecode"
    if not isfolder(bcPath) then makefolder(bcPath) end

    local manifest = {}
    local saved = 0
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        if obj:IsA("LuaSourceContainer") then
            local ok, bc = pcall(getscriptbytecode, obj)
            if ok and bc and type(bc) == "string" and #bc > 0 then
                local safeName = obj:GetFullName()
                    :gsub('[/:*?"<>|]', "_")
                    :gsub("%s+", "_")
                if #safeName > 180 then
                    safeName = obj.ClassName .. "_" .. obj.Name
                        :gsub('[/:*?"<>|]', "_"):gsub("%s+", "_")
                        .. "_" .. math.random(1000, 9999)
                end
                local filePath = bcPath .. "/" .. safeName .. ".bc"
                local wOk = pcall(writefile, filePath, bc)
                if wOk then
                    saved = saved + 1
                    table.insert(manifest, {
                        path = obj:GetFullName(),
                        file = safeName .. ".bc",
                        size = #bc
                    })
                end
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, manifest)
    if ok then
        pcall(writefile, LowLevelPath .. "/bytecode_manifest.json", j)
        Log("Success", "Saved LowLevel/bytecode_manifest (" .. saved .. " files, " .. bcPath .. ")")
    end
end

-- ==========================================
-- 30. NETWORK REQUESTS (HttpService history)
-- ==========================================
local function DumpNetworkRequests()
    if not CONFIG.DumpNetworkRequests then return end
    Log("Info", "Dumping Network / HTTP info...")
    local info = {
        http_requests = {},
        urls_found = {},
        api_endpoints = {}
    }

    -- ค้นหา URL ใน decompiled scripts
    local seenUrl = {}
    local scanned = 0
    for _, obj in ipairs(game:GetDescendants()) do
        YieldCheck()
        scanned += 1
        if scanned % 300 == 0 then
            DebugLog("DumpNetworkRequests", "scanned=" .. scanned)
        end
        if (obj:IsA("LocalScript") or obj:IsA("ModuleScript")) and not IsIgnored(obj) then
            local ok, src = pcall(decompile, obj)
            if ok and src then
                for url in src:gmatch('"([^"]*https?://[^"]+)"') do
                    if not seenUrl[url] then
                        seenUrl[url] = true
                        local isApi = false
                        local endpoint = ""
                        if url:lower():find("api") or url:lower():find("/v1/") or url:lower():find("/v2/") then
                            isApi = true
                            endpoint = url
                        end
                        table.insert(info.urls_found, {
                            url = url,
                            script = obj:GetFullName(),
                            is_api = isApi
                        })
                        if isApi then
                            table.insert(info.api_endpoints, url)
                        end
                    end
                end
            end
        end
    end

    -- scan GC สำหรับ HTTP request patterns
    local seenHttp = {}
    pcall(function()
        for _, obj in ipairs(getgc()) do
            YieldCheck()
            if type(obj) == "table" then
                for k, v in pairs(obj) do
                    if type(k) == "string" and type(v) == "string" then
                        if k:lower():find("url") or k:lower():find("endpoint") or k:lower():find("http") then
                            if v:find("http") and not seenHttp[v] then
                                seenHttp[v] = true
                                table.insert(info.http_requests, {
                                    key = tostring(k),
                                    value = v:sub(1, 300),
                                    table_addr = tostring(obj)
                                })
                            end
                        end
                    end
                end
            end
        end
    end)

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, info)
    if ok and j then
        writefile(LowLevelPath .. "/network_requests.json", j)
        Log("Success", "Saved network_requests.json (" .. #info.urls_found .. " URLs, " .. #info.http_requests .. " http refs)")
    end
end

-- ==========================================
-- 31. CHARACTER ANALYSIS (LocalPlayer แบบละเอียด)
-- ==========================================
local function DumpCharacterAnalysis()
    if not CONFIG.DumpCharacterAnalysis then return end
    Log("Info", "Analyzing LocalPlayer Character...")
    local char = LocalPlayer and LocalPlayer.Character
    if not char then
        Log("Warn", "No character found, skipping")
        return
    end

    local data = {
        humanoid = {},
        parts = {},
        joints = {},
        tools = {},
        accessories = {},
        physics = {},
        network = {}
    }

    -- Humanoid data
    local humanoid = char:FindFirstChildOfClass("Humanoid")
    if humanoid then
        pcall(function()
            for _, prop in ipairs({
                "WalkSpeed","JumpPower","JumpHeight","MaxHealth","Health",
                "HipHeight","SeatOffset","AutoRotate","MaxSlopeAngle",
                "JumpHeight","FallDamage","UseJumpHeight","UseJumpPower",
                "Animator","HumanoidStateType","RigType","RootPart"
            }) do
                pcall(function() data.humanoid[prop] = tostring(humanoid[prop]) end)
            end
        end)
    end

    -- Parts
    for _, part in ipairs(char:GetDescendants()) do
        YieldCheck()
        if part:IsA("BasePart") then
            table.insert(data.parts, {
                name = part.Name,
                class = part.ClassName,
                size = tostring(part.Size),
                position = tostring(part.Position),
                cframe = tostring(part.CFrame),
                anchored = part.Anchored,
                cancollide = part.CanCollide,
                transparency = part.Transparency,
                mass = part:GetMass()
            })
        end
    end

    -- Tools (Backpack)
    pcall(function()
        local backpack = LocalPlayer:FindFirstChild("Backpack")
        if backpack then
            for _, item in ipairs(backpack:GetChildren()) do
                if item:IsA("Tool") then
                    local toolInfo = { name = item.Name, class = item.ClassName }
                    pcall(function()
                        if item:FindFirstChild("Handle") then
                            local h = item.Handle
                            toolInfo.handle_cframe = tostring(h.CFrame)
                            toolInfo.handle_size = tostring(h.Size)
                        end
                    end)
                    table.insert(data.tools, toolInfo)
                end
            end
        end
    end)

    -- Accessories
    for _, acc in ipairs(char:GetDescendants()) do
        YieldCheck()
        if acc:IsA("Accessory") or acc:IsA("Hat") then
            table.insert(data.accessories, {
                name = acc.Name,
                class = acc.ClassName,
                handle = acc:FindFirstChild("Handle") and tostring(acc.Handle.CFrame) or nil
            })
        end
    end

    -- Network ownership
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            pcall(function()
                local owner = part:GetNetworkOwner()
                if owner then
                    table.insert(data.network, {
                        part = part.Name,
                        owner = owner.Name,
                        owner_type = "player"
                    })
                end
            end)
        end
    end

    -- HumanoidRootPart specifics
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hrp then
        pcall(function()
            data.physics.hrp_velocity = tostring(hrp.AssemblyLinearVelocity)
            data.physics.hrp_angular_vel = tostring(hrp.AssemblyAngularVelocity)
            data.physics.hrp_cframe = tostring(hrp.CFrame)
            data.physics.hrp_mass = hrp:GetMass()
        end)
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, data)
    if ok and j then
        writefile(LowLevelPath .. "/character_analysis.json", j)
        Log("Success", "Saved character_analysis.json")
    end
end

-- ==========================================
-- 32. PHYSICS WORLD (PhysicsService, Collision Groups)
-- ==========================================
local function DumpPhysicsWorld()
    if not CONFIG.DumpPhysicsWorld then return end
    Log("Info", "Dumping Physics World...")
    local data = {
        collision_groups = {},
        parts_by_collision = {},
        physical_properties = {}
    }

    local PhysicsService = nil
    pcall(function() PhysicsService = game:GetService("PhysicsService") end)
    if PhysicsService then
        pcall(function()
            for _, group in ipairs(PhysicsService:GetCollisionGroups()) do
                local parts = 0
                pcall(function()
                    -- count parts in this group
                    for _, obj in ipairs(game.Workspace:GetDescendants()) do
                        if obj:IsA("BasePart") then
                            pcall(function()
                                local g = PhysicsService:GetPartCollisionGroup(obj)
                                if g == group.name then parts = parts + 1 end
                            end)
                        end
                    end
                end)
                table.insert(data.collision_groups, {
                    name = group.name,
                    id = group.id,
                    parts_in_group = parts
                })
            end
        end)
    end

    -- Physical properties of all BaseParts
    local propCount = 0
    for _, obj in ipairs(game.Workspace:GetDescendants()) do
        YieldCheck()
        if obj:IsA("BasePart") and not IsIgnored(obj) then
            local props = {}
            pcall(function()
                local pp = obj.CustomPhysicalProperties or obj.PhysicalProperties
                if pp then
                    props.density = pp.Density
                    props.friction = pp.Friction
                    props.elasticity = pp.Elasticity
                    props.frictionweight = pp.FrictionWeight
                    props.elasticityweight = pp.ElasticityWeight
                end
            end)
            if next(props) then
                propCount = propCount + 1
                table.insert(data.physical_properties, {
                    path = obj:GetFullName(),
                    class = obj.ClassName,
                    properties = props
                })
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, data)
    if ok and j then
        writefile(LowLevelPath .. "/physics_world.json", j)
        Log("Success", "Saved physics_world.json (" .. propCount .. " custom props)")
    end
end

-- ==========================================
-- 33. ANIMATION DATA (AnimationTrack, Animator, IDs)
-- ==========================================
local function DumpAnimationData()
    if not CONFIG.DumpAnimationData then return end
    Log("Info", "Dumping Animation Data...")
    local data = {
        animations = {},
        animators = {},
        controllers = {}
    }

    local char = LocalPlayer and LocalPlayer.Character
    if char then
        local humanoid = char:FindFirstChildOfClass("Humanoid")
        if humanoid then
            pcall(function()
                local animator = humanoid:FindFirstChildOfClass("Animator")
                if animator then
                    for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
                        YieldCheck()
                        local anim = {}
                        anim.name = track.Name
                        pcall(function()
                            anim.animation_id = track.Animation and track.Animation.AnimationId or "unknown"
                        end)
                        pcall(function() anim.weight = track.Weight end)
                        pcall(function() anim.speed = track.Speed end)
                        pcall(function() anim.time = track.Time end)
                        pcall(function() anim.loop = track.Looped end)
                        pcall(function() anim.priority = tostring(track.Priority) end)
                        table.insert(data.animations, anim)
                    end
                    data.animators.humanoid_animator = {
                        parent = "Humanoid",
                        tracks_playing = #animator:GetPlayingAnimationTracks()
                    }
                end
            end)
        end

        -- all Animate scripts / AnimationControllers
        for _, obj in ipairs(char:GetDescendants()) do
            YieldCheck()
            if obj:IsA("AnimationController") or obj:IsA("Animator") then
                table.insert(data.controllers, {
                    name = obj.Name,
                    class = obj.ClassName,
                    parent = obj.Parent and obj.Parent.Name or "unknown"
                })
            end
        end

        -- scan for Animation objects in character
        for _, obj in ipairs(char:GetDescendants()) do
            YieldCheck()
            if obj:IsA("Animation") then
                table.insert(data.animations, {
                    name = obj.Name,
                    animation_id = obj.AnimationId,
                    source = "Animation instance"
                })
            end
        end
    end

    -- global animations in ReplicatedStorage
    for _, obj in ipairs(game.ReplicatedStorage:GetDescendants()) do
        YieldCheck()
        if obj:IsA("Animation") then
            local id = obj.AnimationId
            if id and id ~= "" then
                table.insert(data.animations, {
                    name = obj.Name,
                    animation_id = id,
                    path = obj:GetFullName(),
                    source = "ReplicatedStorage"
                })
            end
        end
    end

    local ok, j = pcall(Services.HttpService.JSONEncode, Services.HttpService, data)
    if ok and j then
        writefile(LowLevelPath .. "/animation_data.json", j)
        Log("Success", "Saved animation_data.json (" .. #data.animations .. " anims)")
    end
end

-- ==========================================
-- RUN
-- ==========================================
task.spawn(function()
    Quiet = true
    p_banner(GameName)

    -- Phase 0: Hardening ก่อนเริ่ม dump เพื่อลดโอกาสโดน anti-dump
    p_phase("Phase 0: Hardening")
    p_info("Disconnecting suspicious connections...")
    DisconnectSuspiciousConnections()
    p_info("Disabling scripts from other players...")
    DisableOtherPlayersScripts()
    p_info("Disabling PlayerGui...")
    DisablePlayerGui()
    p_info("Disabling game scripts...")
    DisableGameScripts()

    PhaseHeader("Phase 1: Scripts & Map")

    NextStep("Scripts")
    DumpScripts()
    task.wait(0.05)
    NextStep("Map")
    DumpMap()
    task.wait(0.05)
    PhaseHeader("Phase 2: Low-Level")
    NextStep("_G globals")
    DumpGlobals()
    NextStep("GC objects")
    DumpGC()
    NextStep("Registry")
    DumpRegistry()
    NextStep("Enums")
    DumpEnum()
    NextStep("Instances")
    DumpInstances()
    NextStep("Metatables")
    DumpMetatables()
    NextStep("Remotes")
    DumpRemotes()
    NextStep("Bindables")
    DumpBindables()
    NextStep("Assets")
    DumpAssets()
    NextStep("Attributes")
    DumpAttributes()
    NextStep("Tags")
    DumpTags()
    NextStep("Extra services")
    DumpExtraServices()
    PhaseHeader("Phase 3: Exploit")
    NextStep("Gui tree")
    DumpGuiTree()
    NextStep("Func constants")
    DumpFuncConstants()
    NextStep("Func upvalues")
    DumpFuncUpvalues()
    NextStep("Strings in GC")
    DumpStringsInGC()
    NextStep("Protos")
    DumpProtos()
    NextStep("Script bytecode")
    DumpScriptBytecode()
    NextStep("Environments")
    DumpEnvironments()
    PhaseHeader("Phase 4: Advanced Analysis")
    NextStep("Script hashes")
    DumpScriptHashes()
    NextStep("Script deps")
    DumpScriptDependencies()
    NextStep("Connections")
    DumpConnections()
    NextStep("Script strings")
    DumpScriptStrings()
    NextStep("Memory patterns")
    DumpMemoryPatterns()
    NextStep("Anti-cheat scan")
    DumpAntiCheat()
    NextStep("Remote hooks")
    DumpRemoteHooks()
    NextStep("Asset metadata")
    DumpAssetMetadata()
    NextStep("Full bytecode")
    DumpFullBytecode()
    NextStep("Network requests")
    DumpNetworkRequests()
    NextStep("Character analysis")
    DumpCharacterAnalysis()
    NextStep("Physics world")
    DumpPhysicsWorld()
    NextStep("Animation data")
    DumpAnimationData()

    p_progress(TotalSteps, TotalSteps, "Done")
    PrintSummary()
    p_done(RootFolder)
end)
