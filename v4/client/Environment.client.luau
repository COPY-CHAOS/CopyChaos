--!strict
local player = game:GetService("Players").LocalPlayer
local light = game:GetService("Lighting")
local lobby = workspace:WaitForChild("Lobby")
local stage = lobby:WaitForChild("EchoStage")
local basin = lobby:WaitForChild("Cascade")
local air = light:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere",light)
air.Color = Color3.fromRGB(184,222,255)
air.Decay = Color3.fromRGB(122,174,237)
air.Haze = 0.68
local bloom = Instance.new("BloomEffect",light)
bloom.Intensity = 0.18
bloom.Size = 20
bloom.Threshold = 1.45
local grade = Instance.new("ColorCorrectionEffect",light)
grade.Saturation = 0.12
grade.Contrast = 0.045
local clouds = Instance.new("Clouds",workspace.Terrain)
clouds.Cover = 0.44
clouds.Density = 0.58
light.GlobalShadows = true
light.Brightness = 2.35
light.OutdoorAmbient = Color3.fromRGB(142,157,181)
light.Ambient = Color3.fromRGB(101,104,134)
local motions: {(number)->()} = {}
for _,rig in stage:GetChildren() do
	if rig:IsA("Model") then
		local index = tonumber(rig.Name:sub(-1)) or 0
		local origin = rig:GetPivot()
		for _,limb in rig:GetChildren() do
			if not limb:IsA("BasePart") then continue end
			local base = limb.CFrame
			local side = math.sign(base.X-origin.X)
			local swing = if limb.Name=="Arm" then 1 elseif limb.Name=="Boot" then -1 else 0
			table.insert(motions,function(t)
				local beat = t*4.4-index%2*1.15
				local jump = if index>=2 then math.max(0,math.sin(beat*.52))*2.3 else 0
				local turn = side*swing*math.sin(beat)*.89
				limb.CFrame = base*CFrame.new(0,1+jump+.18*math.abs(math.sin(beat)),0)
					*CFrame.Angles(turn,0,0)*CFrame.new(0,-1,0)
			end)
		end
	elseif rig:IsA("BasePart") and rig.Name=="Gem" then
		local cf = rig.CFrame
		table.insert(motions,function(t)
			rig.CFrame = CFrame.new(cf.Position+Vector3.yAxis*math.sin(t*2+cf.X)*.45)*CFrame.Angles(0,t,0)*cf.Rotation
		end)
	end
end
local spray = Instance.new("ParticleEmitter")
spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
spray.Lifetime = NumberRange.new(.55,.86)
spray.Acceleration = Vector3.new(0,-32,0)
spray.Speed = NumberRange.new(6,10)
spray.SpreadAngle = Vector2.new(38,38)
spray.Rate = 38
spray.Size = NumberSequence.new(.36,0)
spray.LightEmission = .8
spray.Parent = basin:WaitForChild("Crown")
local match=game.ReplicatedStorage.CopyChaos:WaitForChild("MatchAction")
local function low()
 local detail=player:GetAttribute("Detail")
 return detail=="Low" or (detail=="Auto" and game:GetService("UserInputService").TouchEnabled)
end
local extras: {[string]:boolean}={Lightstick=true,Spur=true,Floor=true,Strip=true,Porthole=true,Brace=true,Boulder=true}
local function scenery(v: Instance)
 if v:IsA("BasePart") and not v.CanCollide and extras[v.Name] and v:FindFirstAncestor("Scenery") then
  v.LocalTransparencyModifier=if low() then 1 else 0
 end
end
workspace.DescendantAdded:Connect(scenery)
local function update()
	local here = player:GetAttribute("InCopyChaosLobby")~=false
	local effects = not player:GetAttribute("ReducedFX")
	bloom.Enabled = effects
	spray.Enabled = here and effects
	air.Density = if here then .27 else .18
	local id=match:GetAttribute("Map")
 local neon=not here and id=="NeonCity"
 local sky=not here and id=="SkyIslands"
 light.ClockTime=if here then 14.6 elseif neon then 20.4 elseif sky then 15.65 else 12.7
 light.Ambient=if neon then Color3.fromRGB(111,100,173) else Color3.fromRGB(101,104,134)
 air.Color=if neon then Color3.fromRGB(117,87,209) elseif sky then Color3.fromRGB(255,223,212) else Color3.fromRGB(184,222,255)
 bloom.Intensity=if neon then .58 else .18
 local arena=id and workspace:FindFirstChild(id)
 if arena then for _,v in arena:GetDescendants() do scenery(v) end end
 local simple=low()
	for _,v in lobby:GetDescendants() do
		if v:IsA("BasePart") then v.LocalTransparencyModifier = if not here or (simple and not v.CanCollide and (v.Name=="Binding" or v.Name=="Paving" or v:FindFirstAncestor("Rosemary")) and v:FindFirstAncestor("PromenadeV4")) then 1 else 0
		elseif v:IsA("SurfaceGui") or v:IsA("BillboardGui") then
			if v.Parent and v.Parent.Name~="Pad01" then v.Enabled = here and not player:GetAttribute("HideUI") end
		elseif v:IsA("Beam") and v:IsDescendantOf(basin.Parent.HarborArt) then v.Enabled = here and effects
		elseif v:IsA("ParticleEmitter") then v.Enabled = here and effects end
	end
end
player:GetAttributeChangedSignal("InCopyChaosLobby"):Connect(update)
player:GetAttributeChangedSignal("ReducedFX"):Connect(update)
player:GetAttributeChangedSignal("Detail"):Connect(update)
player:GetAttributeChangedSignal("HideUI"):Connect(function() task.defer(update) end)
match:GetAttributeChangedSignal("Map"):Connect(update)
update()
local elapsed = 0
game:GetService("RunService").Heartbeat:Connect(function(dt)
	elapsed += dt
	if elapsed<1/30 then return end
	elapsed = 0
	if not player:GetAttribute("InCopyChaosLobby") or player:GetAttribute("ReducedFX") then return end
	local t = os.clock()
	for _,move in motions do move(t) end
end)
