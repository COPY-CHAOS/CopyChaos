--!strict
local player = game:GetService("Players").LocalPlayer
local steps = workspace:WaitForChild("Lobby"):WaitForChild("PracticeSteps")
local function dress(pad: BasePart)
	local number = tonumber(pad.Name:match("^Pad(%d%d)$"))
	if not number or pad:FindFirstChild("Nimbus") then return end
	local w = pad.Size.X
	local function decorate(size: Vector3, frame: CFrame, color: Color3, shape: Enum.PartType): Part
		local item = Instance.new("Part")
		item.Name = "Nimbus"
		item.Size = size
		item.CFrame = pad.CFrame*frame
		item.Color = color
		item.Shape = shape
		item.CanQuery = false
		item.CanCollide = false
		item.CanTouch = false
		item.Massless = true
		item.CastShadow = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = pad
		weld.Part1 = item
		weld.Parent = item
		item.Parent = pad
		return item
	end
	local white = Color3.fromRGB(248,253,255)
	local accent = if number==20 then Color3.fromRGB(255,190,73) elseif number==8 or number==13 or number==17 then Color3.fromRGB(163,121,255) else Color3.fromRGB(36,193,226)
	decorate(Vector3.new(w,3.3,w),CFrame.new(0,-1.5,0),Color3.fromRGB(173,196,246),Enum.PartType.Ball)
	for j=0,5 do
		local angle = math.pi*j/3+number
		local size = w*(0.48+0.07*math.sin(j+number))
		decorate(Vector3.new(size,2.6,size),CFrame.new(math.cos(angle)*(w-size)*0.5,-0.93,math.sin(angle)*(w-size)*0.5),white,Enum.PartType.Ball)
	end
	-- The blue rim is the actual solid pad. Keep the cloud skirt inside its footprint.
	local capColor = pad.Color
	pad.Color = accent
	local face = Instance.new("SurfaceGui")
	face.Face = Enum.NormalId.Top
	face.CanvasSize = Vector2.new(300,300)
	face.Parent = pad
	local digit = Instance.new("TextLabel")
	digit.BackgroundColor3 = capColor
	digit.Position = UDim2.fromOffset(6,6)
	digit.BorderSizePixel = 0
	digit.Size = UDim2.fromOffset(288,288)
	digit.Font = Enum.Font.GothamBlack
	digit.TextColor3 = Color3.fromRGB(61,75,137)
	digit.TextSize = 85
	digit.Text = tostring(number)
	digit.Rotation = 90
	digit.Parent = face
	if number==1 or number==20 then
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromOffset(182,40)
		sign.StudsOffsetWorldSpace = Vector3.yAxis*7
		sign.MaxDistance = 52
		sign.Parent = pad
		local label = digit:Clone()
		label.Text = if number==1 then "CLOUD TRAIL" else "SUMMIT   +100"
		label.Position = UDim2.fromScale(0,0)
		label.Size = UDim2.fromScale(1,1)
		label.TextSize = 17
		label.TextColor3 = white
		label.Rotation = 0
		label.BackgroundTransparency = 0.12
		label.BackgroundColor3 = Color3.fromRGB(37,50,97)
		label.Parent = sign
	end
	if number==20 then
		for i=1,7 do
			local frame = CFrame.new(-4,0,-5)*CFrame.Angles(0,0,-math.pi*(i-1)/6)*CFrame.new(0,6,0)
			local gem = decorate(Vector3.new(2.5,1,1),frame+Vector3.new(4,5,0),accent,Enum.PartType.Block)
			gem.Material = Enum.Material.Neon
		end
	end
end
for _,pad in steps:GetChildren() do if pad:IsA("BasePart") then dress(pad) end end
steps.ChildAdded:Connect(function(pad) if pad:IsA("BasePart") then dress(pad) end end)
local function progress()
	local step = player:GetAttribute("CloudStep")
	local start = steps:FindFirstChild("Pad01")
	local sign = start and start:FindFirstChildOfClass("BillboardGui")
	if sign then sign.Enabled = step==nil end
end
player:GetAttributeChangedSignal("CloudStep"):Connect(progress)
progress()
