-- Client half of the Studio tests. Drives the real character and remotes on command.
local Players = game:GetService("Players")
local Run = game:GetService("RunService")
local root = game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local me = Players.LocalPlayer
local direction = Vector3.zero
local requestId = 1000000
local lastState, lastResults, notices, errors = nil, nil, {}, {}

game:GetService("LogService").MessageOut:Connect(function(text, kind)
	if kind == Enum.MessageType.MessageError and not text:find("rbxassetid") and not text:find("ChatScript") and not text:find("^%[Roblox%]") and #errors < 8 then
		table.insert(errors, text)
	end
end)
root:WaitForChild("Remotes"):WaitForChild("CopyState").OnClientEvent:Connect(function(state) lastState = state end)
root:WaitForChild("Results").OnClientEvent:Connect(function(rows, ticket, info) lastResults = { rows = rows, ticket = ticket, info = info } end)
root:WaitForChild("MatchNotice").OnClientEvent:Connect(function(message) table.insert(notices, message) end)
-- After the default controls have run, so the bot's direction is the one that counts.
Run:BindToRenderStep("TestBot", Enum.RenderPriority.Input.Value + 5, function()
	if direction ~= Vector3.zero then me:Move(direction, false) end
end)
local function human() return me.Character and me.Character:FindFirstChildOfClass("Humanoid") end
local function find(path)
	local item = me.PlayerGui
	for name in path:gmatch("[^/]+") do item = item and item:FindFirstChild(name) end
	return item
end
local commands = {
	ready = function() return true end,
	match = function(...) root.MatchAction:FireServer(...) end,
	copy = function(action, target)
		requestId += 1
		root.Remotes.CopyAction:FireServer(requestId, action, target)
		return requestId
	end,
	shop = function(key) root.TrailShop:FireServer(key) end,
	raw = function(...) root.Remotes.CopyAction:FireServer(...) end,
	sample = function(...) root.Remotes.MovementSample:FireServer(...) end,
	move = function(value) direction = value end,
	run = function(value) me:SetAttribute("Running", value) end,
	jump = function() human().Jump = true end,
	hop = function(offset) me.Character:PivotTo(me.Character:GetPivot() + offset) end,
	reset = function() human().Health = 0 end,
	state = function() return lastState end,
	results = function() local value = lastResults lastResults = nil return value end,
	notices = function() return notices end,
	camera = function()
		local subject = workspace.CurrentCamera.CameraSubject
		return subject and subject.Parent and subject.Parent.Name
	end,
	text = function(path) local item = find(path) return item and item.Text end,
	shown = function(path)
		local item = find(path)
		while item and not item:IsA("PlayerGui") do
			if item:IsA("GuiObject") and not item.Visible or item:IsA("ScreenGui") and not item.Enabled then return false end
			item = item.Parent
		end
		return item ~= nil
	end,
	errors = function() return table.concat(errors, " | "):sub(1, 900) end,
}
game:GetService("ReplicatedStorage"):WaitForChild("TestBot").OnClientInvoke = function(command, ...)
	return commands[command](...)
end
