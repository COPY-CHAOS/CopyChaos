--!strict
-- Extra screen feel the base HUD does not provide: elimination flash, danger
-- vignette, camera FOV kick, and confetti on a win. Pure presentation.
-- Respects the ReducedFX attribute exactly like the rest of the UI.
local Players = game:GetService("Players")
local Tween = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local root = game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local soundBank = require(root.Shared.SoundBank)

local gui = Instance.new("ScreenGui")
gui.Name = "Juice"
gui.DisplayOrder = 8
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.Parent = playerGui

local overlay = Instance.new("Frame")
overlay.Name = "Flash"
overlay.Size = UDim2.fromScale(1, 1)
overlay.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
overlay.BackgroundTransparency = 1
overlay.BorderSizePixel = 0
overlay.ZIndex = 1
overlay.Parent = gui

local vignette = Instance.new("Frame")
vignette.Name = "Danger"
vignette.Size = UDim2.fromScale(1, 1)
vignette.BackgroundColor3 = Color3.fromRGB(255, 72, 48)
vignette.BackgroundTransparency = 1
vignette.BorderSizePixel = 0
vignette.ZIndex = 1
vignette.Parent = gui

local function reduced(): boolean
	return player:GetAttribute("ReducedFX") == true
end

local BASE_FOV = 70
local fovState = { active = false }
local function kickFov(delta: number, upTime: number?)
	if reduced() then return end
	local cam = workspace.CurrentCamera or camera
	if not cam then return end
	if fovState.active then return end
	fovState.active = true
	local up = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local down = TweenInfo.new(upTime or 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
	Tween:Create(cam, up, { FieldOfView = BASE_FOV + delta }):Play()
	Tween:Create(cam, down, { FieldOfView = BASE_FOV }):Play()
	task.delay((upTime or 0.45) + 0.2, function() fovState.active = false end)
end

local flashToken = 0
local function flash(color: Color3, peak: number, fade: number)
	if reduced() then fade = fade * 0.4 end
	flashToken += 1
	local token = flashToken
	overlay.BackgroundColor3 = color
	overlay.BackgroundTransparency = 1 - peak
	local tween = Tween:Create(overlay, TweenInfo.new(fade, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 1 })
	tween:Play()
	task.delay(fade + 0.05, function()
		if token == flashToken then overlay.BackgroundTransparency = 1 end
	end)
end

-- Pulsing danger vignette while a floor cell under the player is about to drop.
local dangerOn = false
player:GetAttributeChangedSignal("InDanger"):Connect(function()
	local on = player:GetAttribute("InDanger") == true
	if on == dangerOn then return end
	dangerOn = on
	if not on then
		Tween:Create(vignette, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		return
	end
	task.spawn(function()
		while dangerOn and player:GetAttribute("InDanger") == true do
			local low = if reduced() then 0.88 else 0.78
			local high = if reduced() then 0.93 else 0.88
			Tween:Create(vignette, TweenInfo.new(0.35), { BackgroundTransparency = low }):Play()
			task.wait(0.36)
			if not dangerOn or player:GetAttribute("InDanger") ~= true then break end
			Tween:Create(vignette, TweenInfo.new(0.35), { BackgroundTransparency = high }):Play()
			task.wait(0.36)
		end
		if dangerOn then vignette.BackgroundTransparency = 1 end
		dangerOn = false
	end)
end)

player:GetAttributeChangedSignal("Eliminated"):Connect(function()
	if player:GetAttribute("Eliminated") ~= true then return end
	flash(Color3.fromRGB(255, 64, 48), 0.55, 0.7)
	kickFov(-9, 0.6)
end)

-- Confetti rain when the results panel opens for a win.
local function confetti()
	if reduced() then return end
	local palette = {
		Color3.fromRGB(255, 198, 41),   -- gold
		Color3.fromRGB(48, 226, 255),   -- cyan
		Color3.fromRGB(241, 43, 64),    -- red
		Color3.fromRGB(23, 204, 84),    -- green
		Color3.fromRGB(255, 255, 255),  -- white
	}
	local width = math.max(1, gui.AbsoluteSize.X)
	for i = 1, 46 do
		local bit = Instance.new("ImageLabel")
		bit.Name = "Confetti"
		bit.Image = "rbxasset://textures/particles/sparkles_main.dds"
		bit.BackgroundTransparency = 1
		bit.ImageColor3 = palette[(i - 1) % #palette + 1]
		local size = 6 + math.floor(math.random(0, 14))
		bit.Size = UDim2.fromOffset(size * 2, size * 2)
		bit.ZIndex = 2
		bit.Position = UDim2.fromOffset(math.random(0, width), -60 - math.random(0, 240))
		bit.Parent = gui
		local fall = 1.6 + math.random() * 1.4
		Tween:Create(bit, TweenInfo.new(fall, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
			Position = UDim2.fromOffset(bit.Position.X.Offset + math.random(-140, 140), gui.AbsoluteSize.Y + 80),
			Rotation = math.random(0, 720),
			ImageTransparency = 0.15,
		}):Play()
		Debris:AddItem(bit, fall + 0.1)
	end
end

-- Server-driven event banner (LIGHTNING!, COPY FRENZY!, ...). Reads the MatchAction attributes the
-- server sets in RoundEvents.announce. One banner at a time; reduced-FX players get a static fade.
local eventBanner = Instance.new("TextLabel")
eventBanner.Name = "EventBanner"
eventBanner.AnchorPoint = Vector2.new(0.5, 0.5)
eventBanner.Position = UDim2.fromScale(0.5, 0.32)
eventBanner.Size = UDim2.fromOffset(720, 74)
eventBanner.BackgroundTransparency = 1
eventBanner.Font = Enum.Font.FredokaOne
eventBanner.TextColor3 = Color3.fromRGB(255, 198, 41)
eventBanner.TextStrokeColor3 = Color3.fromRGB(13, 22, 68)
eventBanner.TextStrokeTransparency = 0.1
eventBanner.TextSize = 54
eventBanner.Text = ""
eventBanner.TextTransparency = 1
eventBanner.Visible = false
eventBanner.ZIndex = 5
local bannerOutline = Instance.new("UIStroke", eventBanner)
bannerOutline.Thickness = 4
bannerOutline.Color = Color3.fromRGB(13, 22, 68)
local bannerScale = Instance.new("UIScale", eventBanner)
bannerScale.Scale = 1
eventBanner.Parent = gui

-- Critical events get a lingering accent line, dangerous colors and a longer hold.
local accent = Instance.new("Frame")
accent.Name = "EventAccent"
accent.AnchorPoint = Vector2.new(0.5, 0)
accent.Position = UDim2.fromScale(0.5, 0)
accent.Size = UDim2.new(1, 0, 0, 6)
accent.BackgroundColor3 = Color3.fromRGB(255, 198, 41)
accent.BackgroundTransparency = 1
accent.BorderSizePixel = 0
accent.ZIndex = 6
accent.Parent = gui

local function accentFor(text: string): (Color3, boolean)
	if text:find("LAVA") or text:find("SUDDEN") then
		return Color3.fromRGB(255, 72, 56), true
	elseif text:find("LIGHTNING") or text:find("WIND") then
		return Color3.fromRGB(255, 149, 64), true
	elseif text:find("FRENZY") then
		return Color3.fromRGB(48, 226, 255), false
	elseif text:find("GRAVITY") then
		return Color3.fromRGB(190, 160, 255), false
	else
		return Color3.fromRGB(255, 198, 41), false
	end
end

-- Queue events so a sudden-death beat never gets swallowed by a simultaneous lightning cue.
local bannerQueue: { { text: string, sound: string?, critical: boolean } } = {}
local bannerBusy = false
local eventToken = 0
local function pumpBanner()
	if bannerBusy or #bannerQueue == 0 then return end
	bannerBusy = true
	local item = table.remove(bannerQueue, 1) :: any
	local text: string = item.text
	local hold = item.critical and 3.4 or 2.4
	eventToken += 1
	local token = eventToken
	local color = accentFor(text)
	eventBanner.Text = text
	eventBanner.TextColor3 = color
	accent.BackgroundColor3 = color
	local function pulseAccent()
		if reduced() then
			accent.BackgroundTransparency = 0.35
			return
		end
		accent.BackgroundTransparency = 0.15
		Tween:Create(accent, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundTransparency = 0.85 }):Play()
	end
	pulseAccent()
	if reduced() then
		bannerScale.Scale = 1
	else
		bannerScale.Scale = 0.6
		Tween:Create(bannerScale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	eventBanner.Visible = true
	eventBanner.TextTransparency = 0
	if item.sound then
		local id, speed = soundBank.resolve(item.sound, false)
		local gain = player:GetAttribute("SFXVolume") or 0.25
		if gain > 0 then
			local debris = game:GetService("Debris")
			local sound = Instance.new("Sound")
			sound.Name = "EventCue"
			sound.SoundId = id
			sound.PlaybackSpeed = speed
			sound.Volume = gain * 0.5
			sound.Parent = game:GetService("SoundService")
			sound:Play()
			debris:AddItem(sound, 3)
		end
	end
	task.delay(hold, function()
		if token ~= eventToken then return end
		Tween:Create(eventBanner, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		Tween:Create(accent, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
		task.delay(0.35, function()
			if token ~= eventToken then return end
			eventBanner.Visible = false
			bannerBusy = false
			pumpBanner()
		end)
	end)
end

local function showEventBanner(text: string, soundKey: string?)
	local _, critical = accentFor(text)
	table.insert(bannerQueue, { text = text, sound = soundKey, critical = critical } :: any)
	pumpBanner()
end

local matchAction = root:WaitForChild("MatchAction")
matchAction:GetAttributeChangedSignal("EventId"):Connect(function()
	if matchAction:GetAttribute("EventId") == nil then return end
	local text = matchAction:GetAttribute("Event")
	if typeof(text) ~= "string" then return end
	local sound = matchAction:GetAttribute("EventSound")
	showEventBanner(text, if typeof(sound) == "string" then sound else nil)
end)

root:WaitForChild("Results").OnClientEvent:Connect(function(rows)
	for _, row in rows do
		if row.id == player.UserId then
			if row.winner then
				kickFov(8, 0.8)
				flash(Color3.fromRGB(255, 226, 120), 0.35, 0.9)
				confetti()
			end
			break
		end
	end
end)

-- A short GO! punch so the round start reads on screen.
root:WaitForChild("MatchAction"):GetAttributeChangedSignal("Phase"):Connect(function()
	if root.MatchAction:GetAttribute("Phase") == "Active"
		and player:GetAttribute("MatchId") ~= nil
		and player:GetAttribute("Eliminated") ~= true
		and player:GetAttribute("Practicing") ~= true then
		kickFov(6, 0.5)
	end
end)
