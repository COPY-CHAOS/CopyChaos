--!strict
-- All coordinates are relative to the island before its runtime translation.
local Gardens = {}
local v = Vector3.new
local rgb = Color3.fromRGB
local slate = rgb(38,51,83)
local pearl = rgb(211,230,249)
local ice = rgb(78,234,229)
local iris = rgb(156,126,255)
local grass = rgb(104,194,85)

function Gardens.build(lobby: Model)
	local scene = Instance.new("Folder")
	scene.Name = "SkyGardens"
	lobby:WaitForChild("QueueZone") -- lobby placement has finished
	local offset = (lobby:WaitForChild("Plaza") :: BasePart).Position-v(0,33,0)
	local function group(name: string): Model
		local model = Instance.new("Model")
		model.Name = name
		model.Parent = scene
		return model
	end
	local function part(parent: Model, name: string, pos: Vector3, size: Vector3, color: Color3, material: Enum.Material?, angle: number?): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = size.Magnitude>7
		p.Size = size
		p.CFrame = CFrame.new(offset+pos)*CFrame.Angles(0,angle or 0,0)
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
	local function puff(parent: Model, name: string, pos: Vector3, size: Vector3, color: Color3): Part
		local p = part(parent,name,pos,size,color)
		p.Shape = Enum.PartType.Ball
		return p
	end
	local function disk(parent: Model, name: string, pos: Vector3, radius: number, height: number, color: Color3, material: Enum.Material)
		local p = part(parent,name,pos,v(height,radius*2,radius*2),color,material)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame *= CFrame.Angles(0,0,math.pi/2)
		return p
	end
	local function stem(parent: Model, from: Vector3, tip: Vector3, width: number)
		local mid = offset+(from+tip)/2
		local p = part(parent,"Bark",from,v((tip-from).Magnitude,width,width),rgb(103,68,52),Enum.Material.Wood)
		p.Shape = Enum.PartType.Cylinder
		p.CFrame = CFrame.lookAt(mid,offset+tip)*CFrame.Angles(0,math.pi/2,0)
	end
	-- A bent trunk with staggered branch fans. Low, broad crowns frame the
	-- terrace while taller wind-shaped trees mark the outer islands.
	local function tree(parent: Model, foot: Vector3, k: number, lean: number, tall: boolean)
		local function at(x: number,y: number,z: number): Vector3
			return foot+v(x*lean,y*(if tall then 1.24 else 1),z)*k
		end
		local fork = at(0.6,4.6,0)
		stem(parent,foot,fork,1.35*k)
		local tops = if tall then {at(-1.8,7,0),at(2.8,9,-1),at(1.4,12,0.5)}
			else {at(-3.1,7.1,0.5),at(3.4,7.6,-1.2),at(0.5,9.6,0)}
		for index,tip in tops do
			stem(parent,fork,tip,(if index==3 then 1 else 0.7)*k)
			local w = k*(if tall then 5.7 else 7.8)*(if index==3 then 1.12 else 1)
			local shade = if index==3 then rgb(50,152,93) else rgb(19,108,90)
			local under = puff(parent,"Crown",tip,v(w,3.8*k,w*0.81),shade)
			under.Material = Enum.Material.Grass
			under.CFrame *= CFrame.Angles(0,index,lean*0.13)
			local sun = puff(parent,if index==3 then "Canopy" else "Leaves",tip+v(-0.4,1.1,0.5)*k,
				v(w*0.89,3.1*k,w*0.77),if index==3 then rgb(155,210,75) else rgb(78,180,87))
			sun.Material = Enum.Material.Grass
			sun.CFrame *= CFrame.Angles(0,index,lean*0.13)
		end
	end
	-- Leave the southern viewing fan open from the promenade to both arenas.
	for i,center in {v(-105,40,-141),v(104,22,-132),v(158,41,12),v(-173,20,34)} do
		local isle = group("Satellite"..i)
		isle:SetAttribute("Drift",i)
		local k = if i%2==0 then 0.74 else 1
		for level=0,2 do
			local w = (19-level*4.5)*k
			disk(isle,"Basalt",center-v(0,4+7*level,0),w,8,if level==1 then rgb(63,76,106) else slate,Enum.Material.Slate)
		end
		disk(isle,"Rim",center-v(0,1.8,0),19.25*k,0.55,ice,Enum.Material.Neon)
		disk(isle,"Grass",center,19.5*k,1.7,grass,Enum.Material.Grass)
		tree(isle,center+v(-9,0.7,1),1.34*k,1,true)
		if i==1 or i==3 then
			local hub = center+v(5,0,0)
			disk(isle,"Observatory",hub+v(0,11,0),8,22,slate,Enum.Material.Metal)
			for level=1,3 do
				disk(isle,"Gallery",hub+v(0,level*7,0),9,1.3,pearl,Enum.Material.Metal)
				disk(isle,"Windows",hub+v(0,level*7-1.4,0),8.2,1.3,iris,Enum.Material.SmoothPlastic)
			end
			puff(isle,"Dome",hub+v(0,22,0),v(15,12,15),rgb(83,137,170)).Material = Enum.Material.Metal
			part(isle,"Aerial",hub+v(0,32,0),v(0.6,12,0.6),pearl)
			puff(isle,"Signal",hub+v(0,38,0),v(1.7,1.7,1.7),ice).Material = Enum.Material.Neon
		end
		local bank = group("Bank"..i)
		bank:SetAttribute("Cloud",i)
		for j=-2,2 do
			local w = 34-6*math.abs(j)
			puff(bank,"Mist",center+v(14*j,-19-2*math.abs(j),21),v(w*1.7,w/2,28),if j<0 then pearl else rgb(244,250,255))
		end
	end
	for i,foot in {v(-44,34,-24),v(-24,34,25),v(33,34,24),v(32,34,-34),v(71,33.5,12),v(76,33.5,-9)} do
		local bed = group("Garden"..i)
		local side = if i%2==1 then 1 else -1
		disk(bed,"Planter",foot,5.7,1.45,slate,Enum.Material.Metal)
		disk(bed,"Porcelain",foot+v(0,0.65,0),5.84,0.32,pearl,Enum.Material.SmoothPlastic)
		disk(bed,"Moss",foot+v(0,0.84,0),5.5,0.42,grass,Enum.Material.Grass)
		tree(bed,foot+v(0,0.95,-1),({1.42,1,1.22,1.54,1.05,0.85})[i],side,i==1 or i==4)
		for j=1,3 do
			local at = foot+v(side*(j-2)*2.6,1.42,if j==2 then -3 else 0.6)
			local bush = puff(bed,"Boxwood",at,v(3.7,2.7,3),if j==1 then rgb(28,133,95) else rgb(88,173,72))
			bush.Material = Enum.Material.Grass
			local rock = part(bed,"Schist",at+v(-1,0,1),v(1.9,1.5,1.7),rgb(100,121,144),Enum.Material.Slate,j)
			rock.CFrame *= CFrame.Angles(0.28,0,j*0.22)
		end
		for j=1,3 do
			local bud = foot+v((j-2)*1.4,1.75,3+math.sin(i+j)*0.6)
			for _,direction in {-1,1} do
				local leaf = puff(bed,"Leaf",bud+v(0.36*direction,-0.38,0),v(0.4,1.55,0.42),rgb(29,132,76))
				leaf.CFrame *= CFrame.Angles(0,0,-direction*0.6)
			end
			local petals = puff(bed,"Bloom",bud,v(1.05,0.56,1),if (i+j)%2==0 then rgb(255,146,81) else rgb(244,117,162))
			petals.CFrame *= CFrame.Angles(0.3,0,0)
			puff(bed,"Pollen",bud+v(0,0.26,0.08),v(0.46,0.2,0.46),rgb(255,229,138))
		end
	end
	for _,sign in {-1,1} do
		local statue = group("Echo"..sign)
		local b = v(17+sign*12.5,34.35,-79)
		local accent = if sign==1 then iris else ice
		part(statue,"Plinth",b+v(0,1,0),v(5,2,5),slate,Enum.Material.Metal,0.4)
		part(statue,"Ring",b+v(0,2,0),v(5,0.2,5),accent,Enum.Material.Neon,0.4)
		part(statue,"Torso",b+v(0,5.7,0),v(2.9,3,1.5),pearl)
		part(statue,"Helmet",b+v(0,8.1,0),v(2.3,2,2),slate)
		part(statue,"Visor",b+v(0,8.2,1),v(2.1,0.45,0.15),accent,Enum.Material.Neon)
		for _,s in {-1,1} do
			local arm = part(statue,"Arm",b+v(s*2,5.9,s*sign*0.55),v(1,3.3,1),accent)
			arm.CFrame *= CFrame.Angles(-s*sign*0.94,0,0)
			local leg = part(statue,"Leg",b+v(s*0.73,3.4,-s*sign*0.6),v(1.3,3,1.4),pearl)
			leg.CFrame *= CFrame.Angles(s*sign*0.45,0,0)
		end
		local light = Instance.new("PointLight")
		light.Range = 11
		light.Brightness = 0.6
		light.Color = accent
		light.Parent = statue:FindFirstChild("Ring")
	end
	local emblem = group("Mirror")
	for _,s in {-1,1} do
		local plate = part(emblem,"Echo",v(17+s*2.3,47,-114),v(5.6,5.6,0.5),if s<0 then ice else iris,Enum.Material.Neon)
		plate.CFrame *= CFrame.Angles(0,0,math.pi/4)
		plate.Transparency = 0.25
	end
	local trails = group("Wayfinding")
	for _,target in {v(17,34.55,-22),v(-32,34.55,4),v(48,34.55,0)} do
		local start = v(0,34.55,0)
		for i=1,5 do
			local at = start:Lerp(target,i/6)
			local dash = part(trails,"Dash",at,v(0.32,0.05,2.1),ice)
			dash.CFrame = CFrame.lookAt(offset+at,offset+target)
		end
	end
	scene.Parent = lobby
	return scene
end
return Gardens
