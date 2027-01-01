--!strict
local Zone = {}
function Zone.create(lobby: Model): (Part?, TextLabel?)
	local launch = lobby:WaitForChild("LaunchCourt", 10)
	local mat = if launch then launch:WaitForChild("Mat", 10) else nil
	if not launch or not mat then
		warn("QueueZone: Lobby is missing LaunchCourt.Mat. Match queue disabled. Rebuild the place or restore v4/Lobby.rbxm.")
		return nil, nil
	end
	local width, depth = mat.Size.X-2, mat.Size.Z-2
	local function panel(name: string, x: number, z: number, w: number, d: number, border: boolean): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Size = Vector3.new(w,0.1,d)
		part.CFrame = mat.CFrame * CFrame.new(x,if border then 0.20 else 0.10,z)
		part.Material = if border then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = if border then Color3.fromRGB(45,225,216) else Color3.fromRGB(19,62,84)
		part.Parent = lobby
		return part
	end
	local zone = panel("QueueZone",0,0,width,depth,false)
	for _,sign in {-1,1} do
		panel("QueueSide"..sign,width/2*sign,0,0.3,depth,true)
		panel("QueueEnd"..sign,0,depth/2*sign,width,0.3,true)
	end
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(216,54)
	board.StudsOffsetWorldSpace = Vector3.new(0,9,-depth/2)
	board.MaxDistance = 65
	board.Name = "QueueStatus"
	board.Parent = zone
	local title = Instance.new("TextLabel")
	title.Size = UDim2.fromScale(1,1)
	title.TextColor3 = Color3.new(1,1,1)
	title.BackgroundColor3 = Color3.fromRGB(16,27,55)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 17
	title.Parent = board
	return zone,title
end
return Zone
