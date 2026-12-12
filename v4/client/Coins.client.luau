--!strict
local player = game:GetService("Players").LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Wallet"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5
gui.Parent = player:WaitForChild("PlayerGui")
local label = Instance.new("TextLabel")
label.Name = "Balance"
label.Size = UDim2.fromOffset(88,32)
label.AnchorPoint = Vector2.new(0,0)
label.Position = UDim2.fromOffset(8,8)
label.BackgroundColor3 = Color3.fromRGB(19,29,57)
label.TextColor3 = Color3.fromRGB(255,203,84)
label.Font = Enum.Font.GothamBold
label.TextSize = 13
Instance.new("UICorner",label)
label.Parent = gui
local reward = label:Clone()
reward.Name = "Reward"
reward.AnchorPoint = Vector2.new(0.5,0)
reward.Size = UDim2.fromOffset(214,58)
reward.Text = "       +100 COINS"
reward.Visible = false
reward.Parent = gui
local badge = Instance.new("ImageLabel")
badge.Image = "rbxassetid://77390541589480"
badge.BackgroundTransparency = 1
badge.Position = UDim2.fromOffset(6,3)
badge.Size = UDim2.fromOffset(52,52)
badge.Parent = reward
local before = player:GetAttribute("Coins") or 0
local function update()
	local coins = player:GetAttribute("Coins") or 0
	label.Text = tostring(coins).." COINS"
	label.Visible = false
	if coins-before==100 then
		if not player:GetAttribute("ReducedFX") then
			label.TextSize = 16
			game:GetService("TweenService"):Create(label,TweenInfo.new(0.32),{TextSize=13}):Play()
		end
		reward.Visible = true
		reward.Position = UDim2.fromScale(0.5,if player:GetAttribute("ReducedFX") then 0.2 else 0.3)
		game:GetService("TweenService"):Create(reward,TweenInfo.new(0.4),{Position=UDim2.fromScale(0.5,0.2)}):Play()
		task.delay(2.5,function() reward.Visible = false end)
	end
	before = coins
end
player.AttributeChanged:Connect(update)
update()
