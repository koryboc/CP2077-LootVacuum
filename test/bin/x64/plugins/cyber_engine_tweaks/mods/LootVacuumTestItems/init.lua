local groups = require("items")

local overlayOpen = false
local queue = {}
local queueIndex = 1
local queueLabel = ""
local added = 0
local missing = 0
local lastResult = ""
local perFrame = 20

local function start(group, tier)
    if #queue >= queueIndex then
        return
    end
    queue = tier.ids
    queueIndex = 1
    queueLabel = group.name .. ", " .. tier.name
    added = 0
    missing = 0
end

local function sortByQuality(group)
    for _, tier in ipairs(group.tiers) do
        tier.ids = {}
    end
    for _, id in ipairs(group.candidates) do
        local quality = TweakDB:GetFlat(id .. ".quality")
        if quality and not string.find(id, "PlusPlus", 1, true) then
            for _, tier in ipairs(group.tiers) do
                if quality.hash == TweakDBID.new(tier.quality).hash then
                    table.insert(tier.ids, id)
                end
            end
        end
    end
end

registerForEvent("onInit", function()
    for _, group in ipairs(groups) do
        if group.candidates then
            sortByQuality(group)
        end
    end
end)

registerForEvent("onOverlayOpen", function() overlayOpen = true end)
registerForEvent("onOverlayClose", function() overlayOpen = false end)

registerForEvent("onUpdate", function()
    if queueIndex > #queue then
        return
    end
    local stop = math.min(queueIndex + perFrame - 1, #queue)
    for i = queueIndex, stop do
        local id = queue[i]
        if TweakDB:GetRecord(id) then
            Game.AddToInventory(id, 1)
            added = added + 1
        else
            missing = missing + 1
        end
    end
    queueIndex = stop + 1
    if queueIndex > #queue then
        lastResult = queueLabel .. ": " .. added .. " added, " .. missing .. " not in the game"
        print("[LootVacuumTestItems] " .. lastResult)
    end
end)

registerForEvent("onDraw", function()
    if not overlayOpen then
        return
    end
    if not ImGui.Begin("Loot Vacuum Test Items", ImGuiWindowFlags.AlwaysAutoResize) then
        ImGui.End()
        return
    end
    local busy = queueIndex <= #queue
    for _, group in ipairs(groups) do
        ImGui.Text(group.name)
        for _, tier in ipairs(group.tiers) do
            local label = tier.name .. " (" .. #tier.ids .. ")##" .. group.name .. tier.name
            if ImGui.Button(label, 260, 0) and not busy then
                start(group, tier)
            end
        end
        ImGui.Separator()
    end
    if busy then
        ImGui.Text(queueLabel .. ": " .. (queueIndex - 1) .. " of " .. #queue)
    elseif lastResult ~= "" then
        ImGui.Text(lastResult)
    end
    ImGui.End()
end)
