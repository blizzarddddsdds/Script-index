-- Script Index Connector (3rd script)
-- Run this in your executor alongside connector.luau.
-- Listens for new LocalScript/ModuleScript added to the game and notifies the MCP server
-- so they get decompiled and indexed immediately (no polling delay).

if not game:IsLoaded() then game.Loaded:Wait() end

local HttpService = game:GetService("HttpService")

local ScriptIndexURL = (function()
    local g = getgenv and getgenv()
    if g and g.ScriptIndexBridgeURL then return g.ScriptIndexBridgeURL end
    -- Default: same host as main bridge, port 16386
    local host = "localhost"
    if g and g.BridgeURL then
        host = (g.BridgeURL):match("^([^:]+)") or host
    end
    return host .. ":16386"
end)()

local function connect()
    local ws = WebSocket.connect("ws://" .. ScriptIndexURL)
    return ws
end

local function run()
    while true do
        local ok, ws = pcall(connect)
        if not ok or not ws then
            warn("[Script Index Connector] Failed to connect to " .. ScriptIndexURL .. ". Retrying in 5s...")
            task.wait(5)
            continue
        end

        local connection = ws
        local function send(msg)
            pcall(function()
                connection:Send(HttpService:JSONEncode(msg))
            end)
        end

        -- Notify server we're ready (optional; server just needs script-added)
        send({ type = "ready" })

        local conn = game.DescendantAdded:Connect(function(inst)
            if not (inst:IsA("LocalScript") or inst:IsA("ModuleScript")) then return end
            pcall(function()
                send({
                    type = "script-added",
                    path = inst:GetFullName(),
                    className = inst.ClassName
                })
            end)
        end)

        connection.OnClose:Wait()
        conn:Disconnect()
        warn("[Script Index Connector] Disconnected. Reconnecting in 2s...")
        task.wait(2)
    end
end

task.spawn(run)
