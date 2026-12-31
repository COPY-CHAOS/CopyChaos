--!strict

local Targets = require(game.ReplicatedStorage.CopyChaos.Shared.CopyTargets)
type Target = Targets.Target

type SelectHandler = (Target) -> ()
type VoidHandler = () -> ()

export type Hud = {
	render: ({ Target }, Target?, string?, number, string?, boolean) -> (),
	onSelect: (SelectHandler) -> (),
	onClear: (VoidHandler) -> (),
	onCopyMe: (VoidHandler) -> (),
	onCopy: (VoidHandler) -> (),
	onDisconnect: (VoidHandler) -> (),
}

local CopyHud = {}

local PANEL_COLOR = Color3.fromRGB(25, 28, 42)
local ROW_COLOR = Color3.fromRGB(43, 49, 70)
local SELECTED_COLOR = Color3.fromRGB(27, 88, 88)
local TEXT_COLOR = Color3.fromRGB(241, 244, 255)
local MUTED_COLOR = Color3.fromRGB(190, 202, 224)
local ACCENT_COLOR = Color3.fromRGB(122, 242, 229)
local DISCONNECT_COLOR = Color3.fromRGB(139, 50, 65)

local function roundCorners(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeLabel(parent: GuiObject, name: string, text: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.Text = text
	label.TextColor3 = color
	label.TextSize = size
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function makeButton(parent: GuiObject, name: string, text: string, color: Color3): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.FredokaOne
	button.Text = text
 local gloss=Instance.new("UIGradient",button)
 gloss.Rotation=90
 gloss.Color=ColorSequence.new(Color3.new(1,1,1),Color3.fromRGB(163,198,252))
	button.TextColor3 = TEXT_COLOR
	button.TextSize = 15
	button.TextTruncate = Enum.TextTruncate.AtEnd
	button.Parent = parent
	roundCorners(button, 8)
	return button
end

function CopyHud.mount(playerGui: PlayerGui): Hud
	local screen = Instance.new("ScreenGui")
	screen.Name = "CopyChaosHUD"
	screen.ResetOnSpawn = false
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local panel = Instance.new("Frame")
	panel.Name = "CopyPanel"
 local edge=Instance.new("UIStroke",panel)
 edge.Color=Color3.fromRGB(49,179,218)
 edge.Thickness=1.5
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 12)
	local compact = Instance.new("UIScale")
	compact.Parent = panel
	panel.Size = UDim2.new(1, -24, 0, 320)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.07
	panel.BorderSizePixel = 0
	panel.Parent = screen
	roundCorners(panel, 12)

	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(340, 320)
	limits.Parent = panel

	local title = makeLabel(panel, "Title", "COPY THE MOVE", 20, TEXT_COLOR)
	title.Font = Enum.Font.FredokaOne
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 28)

	local targetLabel = makeLabel(panel, "CurrentTarget", "Not copying", 14, MUTED_COLOR)
	targetLabel.Position = UDim2.fromOffset(12, 42)
	targetLabel.Size = UDim2.new(1, -24, 0, 24)

	local followerLabel = makeLabel(panel, "FollowerCount", "Followers: 0", 13, MUTED_COLOR)
	followerLabel.Position = UDim2.fromOffset(12, 66)
	followerLabel.Size = UDim2.new(1, -24, 0, 20)

	local copyButton = makeButton(panel, "Copy", "Copy Selected", SELECTED_COLOR)
	copyButton.Position = UDim2.fromOffset(12, 92)
	copyButton.Size = UDim2.new(0.5, -18, 0, 40)

	local copyMe = makeButton(panel, "CopyMe", "Copy Me", SELECTED_COLOR)
	copyMe.Visible = false
	local disconnectButton = makeButton(panel, "Disconnect", "Disconnect", DISCONNECT_COLOR)
	disconnectButton.Position = UDim2.new(0.5, 6, 0, 92)
	disconnectButton.Size = UDim2.new(0.5, -18, 0, 40)
	disconnectButton.Visible = false
	copyMe.Size = disconnectButton.Size
	copyMe.Position = disconnectButton.Position
	disconnectButton:GetPropertyChangedSignal("Position"):Connect(function()
		copyMe.Position = disconnectButton.Position
	end)

	local selectedLabel = makeLabel(panel, "SelectedPlayer", "Select a nearby player", 13, MUTED_COLOR)
	selectedLabel.Position = UDim2.fromOffset(12, 136)
	selectedLabel.Size = UDim2.new(1, -24, 0, 22)

	local clearButton = makeButton(panel, "ClearSelection", "Clear", ROW_COLOR)
	clearButton.AnchorPoint = Vector2.new(1, 0)
	clearButton.Position = UDim2.new(1, -12, 0, 132)
	clearButton.Size = UDim2.fromOffset(58, 30)

	local list = Instance.new("ScrollingFrame")
	list.Name = "PlayerList"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(12, 164)
	list.Size = UDim2.new(1, -24, 1, -194)
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.fromOffset(0, 0)
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarImageColor3 = MUTED_COLOR
	list.ScrollBarThickness = 4
	list.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 5)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list

	local emptyLabel = makeLabel(panel, "Empty", "No players in range", 13, MUTED_COLOR)
	emptyLabel.Position = UDim2.fromOffset(12, 169)
	emptyLabel.Size = UDim2.new(1, -24, 0, 25)

	local noticeLabel = makeLabel(panel, "Notice", "", 12, Color3.fromRGB(255, 183, 112))
	noticeLabel.Position = UDim2.fromOffset(12, 294)
	noticeLabel.Size = UDim2.new(1, -24, 0, 18)

	-- Keep the lower corners available for the touch stick and jump.
	local rowCount = 0
	local touch = game:GetService("UserInputService")
	local function fit()
		local camera = workspace.CurrentCamera
		if not camera then return end
		local size = camera.ViewportSize
		local small = size.Y < 510
		-- Docked on the left so it never hides your own character or the floor ahead. Tablets keep
		-- it at the top, clear of the touch stick.
		local docked = not small and not touch.TouchEnabled
		local visibleRows = math.clamp(rowCount, 1, 3)
		local tall = 200 + visibleRows * 43
		limits.MaxSize = Vector2.new(if docked then 280 else 340, 340)
		compact.Scale = if small then math.clamp((size.Y-142)/204,0.82,0.95) else 1
		panel.AnchorPoint = if small then Vector2.zero elseif docked then Vector2.new(0,0.5) else Vector2.new(0.5,0)
		panel.Position = if small then UDim2.fromOffset(6,4) elseif docked then UDim2.new(0,10,0.6,0) else UDim2.new(0.5,0,0,64)
		panel.Size = UDim2.new(1,-24,0,if small then 204 else tall)
		title.Visible = not small
		targetLabel.Position = UDim2.fromOffset(12,if small then 1 else 42)
		targetLabel.Size = UDim2.new(1,if small then -108 else -24,0,24)
		targetLabel.TextTruncate = Enum.TextTruncate.AtEnd
		followerLabel.Position = if small then UDim2.new(1,-94,0,3) else UDim2.fromOffset(12,66)
		followerLabel.Size = if small then UDim2.fromOffset(90,20) else UDim2.new(1,-24,0,20)
		copyButton.Position = UDim2.fromOffset(12,if small then 27 else 92)
		disconnectButton.Position = UDim2.new(0.5,6,0,if small then 27 else 92)
		selectedLabel.Position = UDim2.fromOffset(12,if small then 72 else 136)
		selectedLabel.Size = UDim2.new(1,-95,0,22)
		selectedLabel.TextTruncate = Enum.TextTruncate.AtEnd
		clearButton.Position = UDim2.new(1,-12,0,if small then 68 else 132)
		clearButton.Size = UDim2.fromOffset(58,if small then 33 else 30)
		list.Position = UDim2.fromOffset(12,if small then 101 else 164)
		list.Size = UDim2.new(1,-24,0,if small then 82 else visibleRows * 43)
		emptyLabel.Position = UDim2.fromOffset(12,if small then 106 else 169)
		noticeLabel.Position = UDim2.fromOffset(12,if small then 184 else tall - 34)
		noticeLabel.Size = UDim2.new(1,-24,0,if small then 18 else 30)
		noticeLabel.TextWrapped = not small
	end
	-- Keyboards run with Shift. Touch players get a toggle beside the jump button.
	local input = game:GetService("UserInputService")
	local me = game:GetService("Players").LocalPlayer
	local runButton = makeButton(panel, "Run", "RUN", ROW_COLOR)
	runButton.Parent = screen
	runButton.AnchorPoint = Vector2.new(1, 1)
	local function showRun()
		local on = me:GetAttribute("Running") == true
		runButton.BackgroundColor3 = if on then SELECTED_COLOR else ROW_COLOR
		runButton.Text = if on then "RUN ON" else "RUN"
		runButton.Visible = input.TouchEnabled and me:GetAttribute("Copying") == nil
	end
	runButton.Activated:Connect(function() me:SetAttribute("Running", not me:GetAttribute("Running")) end)
	me:GetAttributeChangedSignal("Running"):Connect(showRun)
	me:GetAttributeChangedSignal("Copying"):Connect(showRun)
	input:GetPropertyChangedSignal("TouchEnabled"):Connect(showRun)
	showRun()
	local function placeRun()
		local camera = workspace.CurrentCamera
		local small = camera ~= nil and math.min(camera.ViewportSize.X, camera.ViewportSize.Y) <= 500
		runButton.Size = if small then UDim2.fromOffset(66, 56) else UDim2.fromOffset(92, 72)
		-- Directly above the jump button, clear of anything centred at the bottom.
		runButton.Position = if small then UDim2.new(1, -27, 1, -100) else UDim2.new(1, -64, 1, -222)
	end

	local observeViewport = require(script.Parent.ObserveViewport)
	observeViewport(fit)
	observeViewport(placeRun)

	local rows: { [Target]: TextButton? } = {}
	local selectHandler: SelectHandler? = nil
	local clearHandler: VoidHandler? = nil
	local copyHandler: VoidHandler? = nil
	local disconnectHandler: VoidHandler? = nil

	clearButton.Activated:Connect(function()
		if clearHandler then clearHandler() end
	end)
	copyButton.Activated:Connect(function()
		if copyHandler then copyHandler() end
	end)
	disconnectButton.Activated:Connect(function()
		if disconnectHandler then disconnectHandler() end
	end)

	local function render(nearby: { Target }, selected: Target?, currentTargetName: string?, followerCount: number, notice: string?, following: boolean)
		targetLabel.Text = if currentTargetName then "Copying: " .. currentTargetName else "Not copying"
		targetLabel.TextColor3 = if currentTargetName then ACCENT_COLOR else MUTED_COLOR
		followerLabel.Text = string.format("Followers: %d", followerCount)
		local npc = selected ~= nil and selected:IsA("Model")
		copyMe.Visible = npc or following
		copyMe.BackgroundColor3 = if following then DISCONNECT_COLOR else SELECTED_COLOR
		disconnectButton.Visible = currentTargetName ~= nil and not npc
		selectedLabel.Text = if selected then "Selected: " .. selected.Name else "Select a nearby player"
		selectedLabel.TextColor3 = if selected then ACCENT_COLOR else MUTED_COLOR
		copyButton.Text = if npc then "Copy" elseif currentTargetName then "Switch Target" else "Copy Selected"
		copyButton.Active = selected ~= nil
		copyButton.AutoButtonColor = selected ~= nil
		copyButton.BackgroundTransparency = if selected then 0 else 0.45
		clearButton.Visible = selected ~= nil and not npc
		emptyLabel.Visible = #nearby == 0
		noticeLabel.Text = notice or (if following then "Noob copies you. Tap Copy Me to stop" elseif npc and currentTargetName then "Tap Copy again to stop" else "")

		local present: { [Target]: boolean } = {}
		for index, player in nearby do
			present[player] = true
			local row = rows[player]
			if not row then
				row = makeButton(list, "Player_" .. tostring(Targets.id(player)), player.Name, ROW_COLOR)
				row.Size = UDim2.new(1, -6, 0, 38)
				row.Activated:Connect(function()
					if selectHandler then selectHandler(player) end
				end)
				rows[player] = row
			end
			row.Text = player.Name
			row.LayoutOrder = index
			row.BackgroundColor3 = if player == selected then SELECTED_COLOR else ROW_COLOR
		end

		if #nearby ~= rowCount then
			rowCount = #nearby
			fit()
		end
		for player, row in rows do
			if row and not present[player] then
				row:Destroy()
				rows[player] = nil
			end
		end
	end

	screen.Parent = playerGui
	return {
		render = render,
		onSelect = function(handler: SelectHandler) selectHandler = handler end,
		onClear = function(handler: VoidHandler) clearHandler = handler end,
		onCopyMe = function(handler: VoidHandler) copyMe.Activated:Connect(handler) end,
		onCopy = function(handler: VoidHandler) copyHandler = handler end,
		onDisconnect = function(handler: VoidHandler) disconnectHandler = handler end,
	}
end

return CopyHud
