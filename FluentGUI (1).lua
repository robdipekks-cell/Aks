-- // Fluent GUI Script
-- // Requires Fluent UI Library

local Fluent = loadstring(game:HttpGet("https://github.com/dawid-scripts/Fluent/releases/latest/download/main.lua"))()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local LocalPlayerName = LocalPlayer.Name

-- =============================================
-- // HELPERS
-- =============================================

local function GetMyPlot()
    local plots = workspace:WaitForChild("Map"):WaitForChild("Plots"):GetChildren()
    for _, plot in ipairs(plots) do
        local assigned = plot:FindFirstChild("Assigned")
        if assigned and assigned.Value and assigned.Value.Name == LocalPlayerName then
            return plot
        end
    end
    return nil
end

local function GetPlacements(plot)
    local placements = {}
    if not plot then return placements end
    local folder = plot:FindFirstChild("Placements")
    if not folder then return placements end
    for i = 1, 50 do
        local p = folder:FindFirstChild("Placement" .. i)
        if p then table.insert(placements, p) end
    end
    return placements
end

local function TeleportTo(cf)
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if root then root.CFrame = cf end
end

-- =============================================
-- // WINDOW
-- =============================================

local Window = Fluent:CreateWindow({
    Title = "Script Hub",
    SubTitle = "by " .. LocalPlayerName,
    TabWidth = 160,
    Size = UDim2.fromOffset(580, 460),
    Acrylic = true,
    Theme = "Dark",
    MinimizeKey = Enum.KeyCode.LeftControl
})

-- =============================================
-- // TAB 1: MAIN — Auto Collect
-- =============================================
local MainTab = Window:AddTab({ Title = "Main", Icon = "home" })
local autoCollectEnabled = false

MainTab:AddToggle("AutoCollect", {
    Title = "Auto Collect",
    Description = "Automatically claim money from all your placements.",
    Default = false,
    Callback = function(state)
        autoCollectEnabled = state
        if state then
            task.spawn(function()
                while autoCollectEnabled do
                    local plot = GetMyPlot()
                    if plot then
                        for _, placement in ipairs(GetPlacements(plot)) do
                            local button = placement:FindFirstChild("Button")
                            if button then
                                pcall(function()
                                    ReplicatedStorage.RemoteEvents.Server.ClaimMoney:FireServer(button)
                                end)
                            end
                        end
                    end
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 2: UPGRADES
-- =============================================
local UpgradesTab = Window:AddTab({ Title = "Upgrades", Icon = "trending-up" })

local upgradeAmount = 1
local upgradeAllEnabled = false
local upgradeSingleEnabled = false

UpgradesTab:AddInput("UpgradeAmountInput", {
    Title = "Upgrade Amount",
    Description = "How many upgrades to apply per placement.",
    Default = "1",
    Placeholder = "Enter number...",
    Numeric = true,
    Finished = false,
    Callback = function(val)
        upgradeAmount = tonumber(val) or 1
    end
})

-- Upgrade All
UpgradesTab:AddToggle("UpgradeAll", {
    Title = "Upgrade All",
    Description = "Upgrade every placement continuously.",
    Default = false,
    Callback = function(state)
        upgradeAllEnabled = state
        if state then
            task.spawn(function()
                while upgradeAllEnabled do
                    local plot = GetMyPlot()
                    if plot then
                        for _, placement in ipairs(GetPlacements(plot)) do
                            pcall(function()
                                ReplicatedStorage.RemoteEvents.Server.Upgrade:InvokeServer(
                                    placement, "Upgrade", upgradeAmount
                                )
                            end)
                            task.wait(0.05)
                        end
                    end
                    task.wait(1)
                end
            end)
        end
    end
})

-- ─── Upgrade Single dropdown: shows the MODEL NAME inside each placement ───
-- Ignored child names that are not the actual mob/machine
local IGNORED = { Button = true, Podium = true, UpgradeScreen = true }

-- Map from dropdown label → placement instance
local upgradeModelToPlacement = {}

local function BuildUpgradeOptions()
    local options = {}
    upgradeModelToPlacement = {}
    local plot = GetMyPlot()
    if not plot then return { "Waiting for plot..." } end

    for _, placement in ipairs(GetPlacements(plot)) do
        for _, child in ipairs(placement:GetChildren()) do
            -- Find the first Model that is NOT Button/Podium/UpgradeScreen
            if child:IsA("Model") and not IGNORED[child.Name] then
                local label = child.Name
                -- Handle duplicate model names across placements
                if upgradeModelToPlacement[label] then
                    label = child.Name .. " (" .. placement.Name .. ")"
                end
                upgradeModelToPlacement[label] = placement
                table.insert(options, label)
                break
            end
        end
    end

    return #options > 0 and options or { "No valid placements found" }
end

local upgradeOptions = BuildUpgradeOptions()
local selectedUpgradeLabel = upgradeOptions[1]

local UpgradeDropdown = UpgradesTab:AddDropdown("UpgradePlacementDropdown", {
    Title = "Select Placement to Upgrade",
    Description = "Shows the actual mob/machine name inside each placement.",
    Values = upgradeOptions,
    Multi = false,
    Default = upgradeOptions[1],
    Callback = function(val)
        selectedUpgradeLabel = val
    end
})

UpgradesTab:AddButton({
    Title = "Refresh List",
    Description = "Reload placements after your plot loads.",
    Callback = function()
        local newOpts = BuildUpgradeOptions()
        UpgradeDropdown:SetValues(newOpts)
        selectedUpgradeLabel = newOpts[1]
        Fluent:Notify({ Title = "Refreshed", Content = "Placement list updated.", Duration = 3 })
    end
})

UpgradesTab:AddToggle("UpgradeSingle", {
    Title = "Upgrade (Single)",
    Description = "Continuously upgrade the selected placement.",
    Default = false,
    Callback = function(state)
        upgradeSingleEnabled = state
        if state then
            task.spawn(function()
                while upgradeSingleEnabled do
                    local placement = upgradeModelToPlacement[selectedUpgradeLabel]
                    if placement and placement.Parent then
                        pcall(function()
                            ReplicatedStorage.RemoteEvents.Server.Upgrade:InvokeServer(
                                placement, "Upgrade", upgradeAmount
                            )
                        end)
                    end
                    task.wait(0.5)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 3: REBIRTH
-- =============================================
local RebirthTab = Window:AddTab({ Title = "Rebirth", Icon = "refresh-cw" })
local autoRebirthEnabled = false

RebirthTab:AddToggle("AutoRebirth", {
    Title = "Auto Rebirth",
    Description = "Automatically fire the rebirth event.",
    Default = false,
    Callback = function(state)
        autoRebirthEnabled = state
        if state then
            task.spawn(function()
                while autoRebirthEnabled do
                    pcall(function()
                        ReplicatedStorage.RemoteEvents.Server.RebirthEvent:FireServer()
                    end)
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 4: SPEED
-- =============================================
local SpeedTab = Window:AddTab({ Title = "Speed", Icon = "zap" })
local speedAmount = 1
local buySpeedEnabled = false

SpeedTab:AddInput("SpeedAmountInput", {
    Title = "Speed Amount",
    Description = "Amount to purchase per cycle.",
    Default = "1",
    Placeholder = "Enter amount...",
    Numeric = true,
    Finished = false,
    Callback = function(val) speedAmount = tonumber(val) or 1 end
})

SpeedTab:AddToggle("BuySpeed", {
    Title = "Buy Speed",
    Description = "Automatically purchase speed.",
    Default = false,
    Callback = function(state)
        buySpeedEnabled = state
        if state then
            task.spawn(function()
                while buySpeedEnabled do
                    pcall(function()
                        ReplicatedStorage.RemoteEvents.Server.PurchaseSpeed:FireServer(speedAmount)
                    end)
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 5: WEATHER
-- =============================================
local WeatherTab = Window:AddTab({ Title = "Weather", Icon = "cloud" })

local WEATHERS = {
    { display = "Gold Rain",    key = "GoldRain"    },
    { display = "Diamond Rain", key = "DiamondRain" },
    { display = "Lightning",    key = "Lightning"   },
    { display = "Black Hole",   key = "Blackhole"   },
    { display = "Nebula",       key = "Nebula"      },
    { display = "Fire Quake",   key = "Firequake"   },
}
local weatherDisplayList = {}
local weatherDisplayToKey = {}
for _, w in ipairs(WEATHERS) do
    table.insert(weatherDisplayList, w.display)
    weatherDisplayToKey[w.display] = w.key
end

local selectedWeathers = {}
local buyWeatherEnabled = false

WeatherTab:AddDropdown("WeatherDropdown", {
    Title = "Select Weather(s)",
    Description = "Pick one or more weather effects to buy.",
    Values = weatherDisplayList,
    Multi = true,
    Default = {},
    Callback = function(val) selectedWeathers = val end
})

WeatherTab:AddToggle("BuyWeather", {
    Title = "Buy Weather",
    Description = "Automatically purchase the selected weathers.",
    Default = false,
    Callback = function(state)
        buyWeatherEnabled = state
        if state then
            task.spawn(function()
                while buyWeatherEnabled do
                    for displayName, enabled in pairs(selectedWeathers) do
                        if enabled then
                            local key = weatherDisplayToKey[displayName]
                            if key then
                                pcall(function()
                                    ReplicatedStorage.RemoteEvents.Server.PurchaseWeather:FireServer(key)
                                end)
                                task.wait(0.1)
                            end
                        end
                    end
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 6: SPIN
-- =============================================
local SpinTab = Window:AddTab({ Title = "Spin", Icon = "rotate-cw" })
local autoSpinEnabled = false

SpinTab:AddToggle("AutoSpin", {
    Title = "Auto Spin",
    Description = "Automatically invoke the spin event.",
    Default = false,
    Callback = function(state)
        autoSpinEnabled = state
        if state then
            task.spawn(function()
                while autoSpinEnabled do
                    pcall(function()
                        ReplicatedStorage.RemoteEvents.Server.ActivateSpin:InvokeServer()
                    end)
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 7: CARRY
-- =============================================
local CarryTab = Window:AddTab({ Title = "Carry", Icon = "package" })
local autoBuyCarryEnabled = false

CarryTab:AddToggle("AutoBuyCarry", {
    Title = "Auto Buy Carry",
    Description = "Automatically fire BuyCarry.",
    Default = false,
    Callback = function(state)
        autoBuyCarryEnabled = state
        if state then
            task.spawn(function()
                while autoBuyCarryEnabled do
                    pcall(function()
                        ReplicatedStorage.RemoteEvents.Server.BuyCarry:FireServer()
                    end)
                    task.wait(1)
                end
            end)
        end
    end
})

-- =============================================
-- // TAB 8: FARM
-- =============================================
local FarmTab = Window:AddTab({ Title = "Farm", Icon = "layers" })

local ZONE_RARITY = {
    "CommonZone", "UncommonZone", "RareZone", "ToxicZone",
    "LegendaryZone", "MythicalZone", "SecretZone", "ExoticZone",
}
local ZONE_DISPLAY = {
    CommonZone    = "Common Zone",    UncommonZone = "Uncommon Zone",
    RareZone      = "Rare Zone",      ToxicZone    = "Toxic Zone",
    LegendaryZone = "Legendary Zone", MythicalZone = "Mythical Zone",
    SecretZone    = "Secret Zone",    ExoticZone   = "Exotic Zone",
}

local zoneDisplayList = {}
local displayToZoneKey = {}
for _, z in ipairs(ZONE_RARITY) do
    local d = ZONE_DISPLAY[z]
    table.insert(zoneDisplayList, d)
    displayToZoneKey[d] = z
end

local selectedZoneKey = nil
local autoGetEnabled = false

FarmTab:AddDropdown("ZoneDropdown", {
    Title = "Select Zone",
    Description = "Sorted from Common (lowest) → Exotic (highest) rarity.",
    Values = zoneDisplayList,
    Multi = false,
    Default = zoneDisplayList[1],
    Callback = function(val)
        selectedZoneKey = displayToZoneKey[val]
    end
})

FarmTab:AddToggle("AutoGet", {
    Title = "Auto Get",
    Description = "Unban jailed hackers, pick them up, then return to your plot. Loops until none remain.",
    Default = false,
    Callback = function(state)
        autoGetEnabled = state
        if not state then return end

        task.spawn(function()
            while autoGetEnabled do
                if not selectedZoneKey then task.wait(1) continue end

                -- Get hacker names list
                local assetsFolder = ReplicatedStorage:FindFirstChild("Assets")
                local hackersFolder = assetsFolder and assetsFolder:FindFirstChild("Hackers")
                if not hackersFolder then task.wait(2) continue end

                local hackerNames = {}
                for _, h in ipairs(hackersFolder:GetChildren()) do
                    table.insert(hackerNames, h.Name)
                end

                -- Get zone container
                local zonesFolder = workspace:WaitForChild("Map"):WaitForChild("Zones")
                local zoneFolder = zonesFolder:FindFirstChild(selectedZoneKey)
                local containerFolder = zoneFolder and zoneFolder:FindFirstChild("Container")
                if not containerFolder then task.wait(1) continue end

                local foundAny = false

                for _, cell in ipairs(containerFolder:GetChildren()) do
                    if not autoGetEnabled then break end
                    -- Only check PrisonCells
                    if not string.find(cell.Name, "PrisonCell") then continue end

                    for _, hackerName in ipairs(hackerNames) do
                        if not autoGetEnabled then break end

                        local hackerModel = cell:FindFirstChild(hackerName)
                        if not hackerModel then continue end

                        local hRoot = hackerModel:FindFirstChild("HumanoidRootPart")
                        if not hRoot then continue end

                        local unbanPrompt = hRoot:FindFirstChild("UnbanPrompt")
                        if not unbanPrompt then continue end

                        foundAny = true

                        -- Step 1: TP 5 studs below the jailed hacker
                        TeleportTo(hRoot.CFrame * CFrame.new(0, -5, 0))
                        task.wait(0.5)

                        -- Step 2: Fire UnbanPrompt using executor global
                        pcall(function()
                            fireproximityprompt(unbanPrompt)
                        end)
                        task.wait(1) -- Wait for server to process unban

                        -- Step 3: Wait for hacker to appear in HackerDebris (up to 5s)
                        local debrisFolder = workspace:FindFirstChild("HackerDebris")
                        local pickupPrompt = nil
                        local debrisRoot = nil

                        if debrisFolder then
                            for _ = 1, 25 do
                                local debrisHacker = debrisFolder:FindFirstChild(hackerName)
                                if debrisHacker then
                                    debrisRoot = debrisHacker:FindFirstChild("HumanoidRootPart")
                                    if debrisRoot then
                                        pickupPrompt = debrisRoot:FindFirstChild("PickupPrompt")
                                        if pickupPrompt then break end
                                    end
                                end
                                task.wait(0.2)
                            end
                        end

                        -- Step 4: TP to debris hacker and fire PickupPrompt
                        if pickupPrompt and debrisRoot then
                            TeleportTo(debrisRoot.CFrame * CFrame.new(0, -5, 0))
                            task.wait(0.5)
                            pcall(function()
                                fireproximityprompt(pickupPrompt)
                            end)
                            task.wait(1)
                        end

                        -- Step 5: TP back to assigned plot
                        local myPlot = GetMyPlot()
                        if myPlot and myPlot.PrimaryPart then
                            TeleportTo(myPlot.PrimaryPart.CFrame * CFrame.new(0, 5, 0))
                        end

                        task.wait(0.5)
                    end
                end

                -- No hackers found → return to plot and wait
                if not foundAny then
                    local myPlot = GetMyPlot()
                    if myPlot and myPlot.PrimaryPart then
                        TeleportTo(myPlot.PrimaryPart.CFrame * CFrame.new(0, 5, 0))
                    end
                    task.wait(3)
                end

                task.wait(0.2)
            end
        end)
    end
})

-- =============================================
-- // Finalize
-- =============================================
Window:SelectTab(1)

Fluent:Notify({
    Title = "Script Loaded",
    Content = "Welcome, " .. LocalPlayerName .. "!",
    Duration = 5
})
