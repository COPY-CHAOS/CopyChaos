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
local virtual = game:GetService("UserInputService"):CreateVirtualInput()
virtual.ScreenInsets = Enum.ScreenInsets.None
local commands = {
	-- Presses a visible button exactly as a finger or mouse would. Returns why it could not.
	tap = function(path)
		local item = find(path)
		if not item then return "no " .. path end
		local at = item
		while at and not at:IsA("PlayerGui") do
			if at:IsA("GuiObject") and not at.Visible or at:IsA("ScreenGui") and not at.Enabled then return path .. " is hidden by " .. at.Name end
			at = at.Parent
		end
		local screen = item:FindFirstAncestorOfClass("ScreenGui")
		local inset = if screen.IgnoreGuiInset then Vector2.zero else game:GetService("GuiService"):GetGuiInset()
		local position = item.AbsolutePosition + item.AbsoluteSize / 2 + inset
		if game:GetService("UserInputService").TouchEnabled then
			virtual:SendTouch(7, Enum.UserInputState.Begin, position)
			task.wait(0.08)
			virtual:SendTouch(7, Enum.UserInputState.End, position)
		else
			virtual:SendMousePosition(position)
			task.wait(0.05)
			virtual:SendMouseButton(position, Enum.UserInputType.MouseButton1, true, 0)
			task.wait(0.08)
			virtual:SendMouseButton(position, Enum.UserInputType.MouseButton1, false, 0)
		end
		return nil
	end,
	key = function(name, down) virtual:SendKey(down, Enum.KeyCode[name], false) end,
	attribute = function(name) return me:GetAttribute(name) end,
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
	textof = function(path) -- All text inside a panel.
		local item, parts = find(path), {}
		for _, child in if item then item:GetDescendants() else {} do if child:IsA("TextLabel") then table.insert(parts, child.Text) end end
		return table.concat(parts, "\n")
	end,
	shown = function(path)
		local item = find(path)
		while item and not item:IsA("PlayerGui") do
			if item:IsA("GuiObject") and not item.Visible or item:IsA("ScreenGui") and not item.Enabled then return false end
			item = item.Parent
		end
		return item ~= nil
	end,
	-- Everything a player can read or tap: overlaps, off-screen parts and tiny touch targets.
	layout = function()
		local size = workspace.CurrentCamera.ViewportSize
		local buttons, problems = {}, {}
		local function visible(item)
			while item and not item:IsA("PlayerGui") do
				if item:IsA("GuiObject") and not item.Visible or item:IsA("ScreenGui") and not item.Enabled then return false end
				item = item.Parent
			end
			return true
		end
		local inset = game:GetService("GuiService"):GetGuiInset()
		local function box(item)
			local screen = item:FindFirstAncestorOfClass("ScreenGui")
			local shift = if screen and screen.IgnoreGuiInset then Vector2.zero else inset
			local at = item.AbsolutePosition + shift
			return { item = item, x = at.X, y = at.Y, right = at.X + item.AbsoluteSize.X, bottom = at.Y + item.AbsoluteSize.Y }
		end
		local function clipped(item)
			return item:FindFirstAncestorOfClass("ScrollingFrame") ~= nil
		end
		for _, item in me.PlayerGui:GetDescendants() do
			if item:IsA("GuiButton") and item.Active and visible(item) and not clipped(item) and item.AbsoluteSize.X > 0
				and item.AbsoluteSize.X < size.X * 0.8 and item.Name ~= "DynamicThumbstickFrame" then
				local b = box(item)
				table.insert(buttons, b)
				if b.x < -2 or b.y < -2 or b.right > size.X + 2 or b.bottom > size.Y + 2 then table.insert(problems, item:GetFullName() .. " off screen") end
				if math.min(item.AbsoluteSize.X, item.AbsoluteSize.Y) < 24 then table.insert(problems, `{item:GetFullName()} only {math.floor(item.AbsoluteSize.X)}x{math.floor(item.AbsoluteSize.Y)}`) end
			end
		end
		for i, first in buttons do
			for j = i + 1, #buttons do
				local second = buttons[j]
				local w = math.min(first.right, second.right) - math.max(first.x, second.x)
				local h = math.min(first.bottom, second.bottom) - math.max(first.y, second.y)
				-- An open lobby menu is drawn over the touch controls on purpose.
				local menu = first.item:IsDescendantOf(me.PlayerGui.Harbor) ~= second.item:IsDescendantOf(me.PlayerGui.Harbor)
				if w > 3 and h > 3 and not menu and not first.item:IsDescendantOf(second.item) and not second.item:IsDescendantOf(first.item) then
					table.insert(problems, first.item:GetFullName() .. " overlaps " .. second.item:GetFullName())
				end
			end
		end
		for index, text in problems do problems[index] = text:gsub("Players%.[^.]+%.PlayerGui%.", "") end
		return { problems = problems, buttons = #buttons, size = `{math.floor(size.X)}x{math.floor(size.Y)}`, touch = game:GetService("UserInputService").TouchEnabled }
	end,
	open = function(name) -- Show a lobby panel the way its button does.
		local panel = me.PlayerGui.Harbor:FindFirstChild(name)
		for _, other in me.PlayerGui.Harbor:GetChildren() do if other:IsA("Frame") and other ~= panel and other:FindFirstChild("Close") then other.Visible = false end end
		if panel then panel.Visible = true end
		me.PlayerGui.Harbor.Left.Visible = panel == nil
		me.PlayerGui.Harbor.Right.Visible = panel == nil
	end,
	-- Plays by itself: walks about, and leaves falling floor after a human-like delay.
	autoplay = function(reaction)
		task.spawn(function()
			local seenAt, goal, wander = nil, nil, 0
			while me:GetAttribute("MatchId") and not me:GetAttribute("Eliminated") do
				local map = workspace:FindFirstChild(root.MatchAction:GetAttribute("Map") or "")
				local folder = map and map:FindFirstChild("HazardFloorSegments")
				local part = me.Character and me.Character:FindFirstChild("HumanoidRootPart")
				if folder and part then
					local now, best, near = os.clock(), nil, nil
					local safe = {}
					for _, cell in folder:GetChildren() do
						if cell.Name ~= "FloorCell" then continue end
						local offset = (cell.Position - part.Position) * Vector3.new(1, 0, 1)
						if math.abs(offset.X) <= cell.Size.X / 2 and math.abs(offset.Z) <= cell.Size.Z / 2 then near = cell end
						if cell.CanCollide and not cell:GetAttribute("Falling") then
							table.insert(safe, cell)
							if not best or offset.Magnitude < best[2] then best = { cell, offset.Magnitude } end
						end
					end
					local danger = not near or near:GetAttribute("Falling") or not near.CanCollide
					if danger then
						seenAt = seenAt or now
						if best and now - seenAt >= reaction then goal = best[1].Position end
					else
						seenAt = nil
						-- Drift to a neighbouring safe cell every few seconds, as people do.
						if now > wander then
							wander = now + 1.5 + math.random() * 3
							local nearby = {}
							for _, cell in safe do if (cell.Position - part.Position).Magnitude < 14 then table.insert(nearby, cell) end end
							goal = if #nearby > 0 then nearby[math.random(#nearby)].Position else nil
						end
					end
					local step = if goal then (goal - part.Position) * Vector3.new(1, 0, 1) else Vector3.zero
					-- Do not stroll into a hole on the way.
					local ahead = if step.Magnitude > 1.2 then step.Unit else Vector3.zero
					direction = ahead
					if ahead ~= Vector3.zero then
						for _, cell in folder:GetChildren() do
							local offset = (cell.Position - (part.Position + ahead * 5)) * Vector3.new(1, 0, 1)
							if cell.Name == "FloorCell" and not cell.CanCollide and math.abs(offset.X) < cell.Size.X / 2 and math.abs(offset.Z) < cell.Size.Z / 2 then
								if danger then human().Jump = true else direction = Vector3.zero goal = nil end
								break
							end
						end
					end
				end
				task.wait(0.05)
			end
			direction = Vector3.zero
		end)
	end,
	controls = function(on)
		local controls = require(me.PlayerScripts:WaitForChild("PlayerModule")):GetControls()
		if on then controls:Enable() else controls:Disable() end
	end,
	errors = function() return table.concat(errors, " | "):sub(1, 900) end,
}
game:GetService("ReplicatedStorage"):WaitForChild("TestBot").OnClientInvoke = function(command, ...)
	return commands[command](...)
end
