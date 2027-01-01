--!strict
local player = game:GetService("Players").LocalPlayer
local gui = player:WaitForChild("PlayerGui")
local root = game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local match = root:WaitForChild("MatchAction") :: RemoteEvent
local soundBank = require(root.Shared.SoundBank)

local tween = game:GetService("TweenService")
local debris = game:GetService("Debris")
local audio = game:GetService("SoundService")
local function note(pitch: number, music: boolean?, key: string?)
	local gain = player:GetAttribute(if music then "MusicVolume" else "SFXVolume") or 0.25
	if gain<=0 then return end
	local sound = Instance.new("Sound")
	sound.Name = if music then "GardenNote" else "Cue"
	if key then
		local id, speed = soundBank.resolve(key, music)
		sound.SoundId = id
		sound.PlaybackSpeed = speed*pitch
	else
		sound.SoundId = "rbxasset://sounds/volume_slider.ogg"
		sound.PlaybackSpeed = pitch
	end
	sound.Volume = gain*(if music then 0.18 else 0.38)
	if music then
		local echo = Instance.new("EchoSoundEffect")
		echo.Delay = 0.32
		echo.Feedback = 0.28
		echo.WetLevel = -10
		echo.Parent = sound
	end
	sound.Parent = audio
	sound:Play()
	debris:AddItem(sound,3)
end
local themeId, themeSpeed = soundBank.ambience()
local hasTheme = soundBank.LobbyTheme ~= nil and soundBank.LobbyTheme.id ~= nil
local wind = Instance.new("Sound")
wind.Name = "LobbyAmbience"
wind.SoundId = themeId
wind.Looped = true
wind.PlaybackSpeed = themeSpeed
wind.Parent = audio
local function ambience()
	local here = player:GetAttribute("InCopyChaosLobby")==true
	if hasTheme then
		local gain = player:GetAttribute("MusicVolume") or 0.25
		wind.Volume = gain*0.5
		wind.Playing = here and gain>0
	else
		wind.Volume = (player:GetAttribute("SFXVolume") or 0.5)*0.055
		wind.Playing = here and wind.Volume>0
	end
end
player:GetAttributeChangedSignal("SFXVolume"):Connect(ambience)
player:GetAttributeChangedSignal("MusicVolume"):Connect(ambience)
player:GetAttributeChangedSignal("InCopyChaosLobby"):Connect(ambience)
ambience()
if not hasTheme then
	-- Chiptune fallback while no theme asset is uploaded.
	task.spawn(function()
		local melody = {0,7,12,0,9,7,4,0,-3,4,9,0,7,2,0,0}
		while gui.Parent do
			for i,semitones in melody do
				if player:GetAttribute("InCopyChaosLobby") and (semitones~=0 or i==1) then
					note(0.55*2^(semitones/12),true)
				end
				task.wait(0.82)
			end
		end
	end)
end

local function reduced(): boolean return player:GetAttribute("ReducedFX")==true end
local function attach(button: Instance)
	if not button:IsA("GuiButton") or button:FindFirstChild("FeedbackScale") then return end
	local scale = Instance.new("UIScale")
	scale.Name = "FeedbackScale"
	scale.Parent = button
	local function resize(value: number)
		tween:Create(scale,TweenInfo.new(0.12),{Scale=if reduced() then 1 else value}):Play()
	end
	button.MouseEnter:Connect(function() resize(1.035) end)
	button.MouseLeave:Connect(function() resize(1) end)
	button.MouseButton1Down:Connect(function() resize(0.94) end)
	button.MouseButton1Up:Connect(function() resize(1) end)
	button.Activated:Connect(function()
		resize(1)
		note(1.1,false,"UiClick")
	end)
end
gui.DescendantAdded:Connect(attach)
for _,obj in gui:GetDescendants() do attach(obj) end

local overlay = Instance.new("ScreenGui")
overlay.Name = "MatchFeedback"
overlay.DisplayOrder = 7
overlay.IgnoreGuiInset = true
overlay.ResetOnSpawn = false
overlay.Parent = gui
local wash = Instance.new("Frame")
wash.Size = UDim2.fromScale(1,1)
wash.BackgroundTransparency = 1
wash.BackgroundColor3 = Color3.fromRGB(65,47,138)
wash.Parent = overlay
local banner = Instance.new("TextLabel")
banner.Size = UDim2.new(1,0,0,55)
banner.Position = UDim2.fromScale(0,0.53)
banner.BackgroundTransparency = 1
banner.TextColor3 = Color3.fromRGB(159,255,244)
banner.TextStrokeTransparency = 0.15
banner.Font = Enum.Font.GothamBlack
banner.Font=Enum.Font.FredokaOne
banner.TextSize=86
banner.AnchorPoint=Vector2.new(.5,.5)
banner.Position=UDim2.fromScale(.5,.6)
local scale=Instance.new("UIScale",banner)
local outline=Instance.new("UIStroke",banner)
outline.Thickness=5
outline.Color=Color3.fromRGB(13,22,68)
banner.Text = ""
banner.Parent = overlay
local function show(text: string)
	banner.Text = text
 banner.TextColor3=if text=="GO!" then Color3.fromRGB(69,255,138) elseif text=="OUT!" then Color3.fromRGB(255,92,84) else Color3.fromRGB(255,215,64)
 outline.Transparency=0
 scale.Scale=if reduced() then 1 else .48
 tween:Create(scale,TweenInfo.new(.29,Enum.EasingStyle.Back),{Scale=1}):Play()
 tween:Create(outline,TweenInfo.new(.33,Enum.EasingStyle.Quad,Enum.EasingDirection.Out,0,false,.54),{Transparency=1}):Play()
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0.15
	tween:Create(banner,TweenInfo.new(0.35,Enum.EasingStyle.Quad,Enum.EasingDirection.Out,0,false,0.55),
		{TextTransparency=1,TextStrokeTransparency=1}):Play()
end

-- Native adaptation of the Motion Tools Arrival Pulse, one burst, no continuous emitter.
local function burst(color: Color3)
	if reduced() then return end
	local part = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not part then return end
	local fx = Instance.new("ParticleEmitter")
	fx.Rate = 0
	fx.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	fx.Color = ColorSequence.new(color)
	fx.Size = NumberSequence.new(0.6,0)
	fx.Lifetime = NumberRange.new(0.6)
	fx.Speed = NumberRange.new(1,6)
	fx.SpreadAngle = Vector2.new(180,180)
	fx.LightEmission = 0.7
	fx.Parent = part
	fx:Emit(20)
	debris:AddItem(fx,1)
end
match:GetAttributeChangedSignal("Seconds"):Connect(function()
	local n = match:GetAttribute("Seconds")
	if not n or n<=0 or n>3 then return end
	if match:GetAttribute("Phase")=="Prepare" and player:GetAttribute("MatchId") and not player:GetAttribute("Practicing") then
		show(tostring(n))
		note(1.5-n*0.2,false,"Countdown")
	elseif player:GetAttribute("Queued") then
		note(1.5-n*0.2,false,"Countdown")
		if n==1 and not reduced() then
			tween:Create(wash,TweenInfo.new(0.85),{BackgroundTransparency=0.45}):Play()
			task.delay(1.1,function() tween:Create(wash,TweenInfo.new(0.3),{BackgroundTransparency=1}):Play() end)
		end
	end
end)
player:GetAttributeChangedSignal("Vote"):Connect(function()
	if player:GetAttribute("Vote") then note(1.45,false,"UiClick") end
end)
player:GetAttributeChangedSignal("Queued"):Connect(function()
	if player:GetAttribute("Queued") then note(0.85,false,"UiClick") end
end)
local balance = player:GetAttribute("Coins") or 0
player:GetAttributeChangedSignal("Coins"):Connect(function()
	local previous = balance
	balance = player:GetAttribute("Coins") or 0
	if balance>previous then
		burst(Color3.fromRGB(255,173,59))
		note(1,false,"Coin")
		task.delay(0.13,function() note(1.15,false,"Coin") end)
	end
end)
local function playing(): boolean
	return player:GetAttribute("MatchId")~=nil and player:GetAttribute("Eliminated")~=true
end
match:GetAttributeChangedSignal("Phase"):Connect(function()
	if match:GetAttribute("Phase")~="Active" or not playing() or player:GetAttribute("Practicing") then return end
	show("GO!")
	burst(Color3.fromRGB(56,242,255))
	note(1,false,"Win")
end)
-- A soft cue for every new wave, a sharp one when it is your own floor.
match:GetAttributeChangedSignal("Wave"):Connect(function()
	if match:GetAttribute("Wave") and playing() and not player:GetAttribute("Practicing") then note(0.55) end
end)
player:GetAttributeChangedSignal("InDanger"):Connect(function()
	if not player:GetAttribute("InDanger") then return end
	note(1,false,"Warn")
	task.delay(0.12,function() note(1.15,false,"Warn") end)
end)
player:GetAttributeChangedSignal("Copying"):Connect(function()
	if player:GetAttribute("Copying") then
		note(1,false,"CopyOn")
		burst(Color3.fromRGB(122,242,229))
	else note(1,false,"CopyOff") end
end)
player:GetAttributeChangedSignal("PracticeStep"):Connect(function()
	if (player:GetAttribute("PracticeStep") or 1)>1 then
		note(1,false,"Gift")
		task.delay(0.13,function() note(1.15,false,"Gift") end)
	end
end)
player:GetAttributeChangedSignal("Eliminated"):Connect(function()
	if not player:GetAttribute("Eliminated") then return end
	show("OUT!")
	note(1,false,"Out")
	task.delay(0.16,function() note(0.85,false,"Out") end)
end)
local function chord(tones: {number})
 for i,pitch in tones do task.delay((i-1)*.115,function() note(pitch) end) end
end
root:WaitForChild("Results").OnClientEvent:Connect(function(list)
 for _,row in list do
  if row.id==player.UserId then
   if row.winner then chord({1,1.26,1.5,2,1.5,2}) note(1,false,"Win") else chord({1,.94,1.18}) end
  end
 end
end)
root:WaitForChild("TrailShop").OnClientEvent:Connect(function(result)
 if result=="Claimed" then chord({1,1.3,1.67,2}) note(1,false,"Gift") burst(Color3.fromRGB(255,189,26)) end
end)
