--!strict

type SelectionHandler = (Player) -> ()
type ClearHandler = () -> ()

type Hud = {
	render: ({ Player }, Player?) -> (),
	onSelect: (SelectionHandler) -> (),
	onClear: (ClearHandler) -> (),
}

local CopyHud = {}

local PANEL_COLOR = Color3.fromRGB(25, 28, 42)
local ROW_COLOR = Color3.fromRGB(43, 49, 70)
local SELECTED_COLOR = Color3.fromRGB(27, 88, 88)
local TEXT_COLOR = Color3.fromRGB(241, 244, 255)
local MUTED_COLOR = Color3.fromRGB(190, 202, 224)
local ACCENT_COLOR = Color3.fromRGB(122, 242, 229)

local function roundCorners(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function makeLabel(parent: GuiObject, text: string, textSize: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamMedium
	label.Text = text
	label.TextColor3 = color
	label.TextSize = textSize
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function makeButton(parent: GuiObject, text: string): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundColor3 = ROW_COLOR
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamMedium
	button.Text = text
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
	panel.Name = "SelectionPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 12)
	panel.Size = UDim2.new(1, -24, 0, 226)
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.07
	panel.BorderSizePixel = 0
	panel.Parent = screen
	roundCorners(panel, 12)

	local limits = Instance.new("UISizeConstraint")
	limits.MaxSize = Vector2.new(312, 226)
	limits.Parent = panel

	local title = makeLabel(panel, "Nearby players", 20, TEXT_COLOR)
	title.Font = Enum.Font.GothamBold
	title.Position = UDim2.fromOffset(12, 8)
	title.Size = UDim2.new(1, -24, 0, 28)

	local selectedLabel = makeLabel(panel, "No player selected", 14, MUTED_COLOR)
	selectedLabel.Name = "SelectedPlayer"
	selectedLabel.Position = UDim2.fromOffset(12, 43)
	selectedLabel.Size = UDim2.new(1, -88, 0, 34)

	local clearButton = makeButton(panel, "Clear")
	clearButton.Name = "ClearSelection"
	clearButton.AnchorPoint = Vector2.new(1, 0)
	clearButton.Position = UDim2.new(1, -12, 0, 38)
	clearButton.Size = UDim2.fromOffset(64, 44)

	local list = Instance.new("ScrollingFrame")
	list.Name = "PlayerList"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.Position = UDim2.fromOffset(12, 86)
	list.Size = UDim2.new(1, -24, 1, -98)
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

	local emptyLabel = makeLabel(panel, "No players in range", 14, MUTED_COLOR)
	emptyLabel.Position = UDim2.fromOffset(12, 88)
	emptyLabel.Size = UDim2.new(1, -24, 0, 30)

	local rows: { [Player]: TextButton? } = {}
	local selectHandler: SelectionHandler? = nil
	local clearHandler: ClearHandler? = nil
	clearButton.Activated:Connect(function()
		if clearHandler then
			clearHandler()
		end
	end)

	local function render(nearby: { Player }, selected: Player?)
		selectedLabel.Text = if selected then "Selected: " .. selected.Name else "No player selected"
		selectedLabel.TextColor3 = if selected then ACCENT_COLOR else MUTED_COLOR
		clearButton.Visible = selected ~= nil
		emptyLabel.Visible = #nearby == 0

		local present: { [Player]: boolean } = {}
		for index, player in nearby do
			present[player] = true
			local row = rows[player]
			if not row then
				row = makeButton(list, player.Name)
				row.Name = "Player_" .. tostring(player.UserId)
				row.Size = UDim2.new(1, -6, 0, 44)
				row.Activated:Connect(function()
					if selectHandler then
						selectHandler(player)
					end
				end)
				rows[player] = row
			end
			row.LayoutOrder = index
			row.BackgroundColor3 = if player == selected then SELECTED_COLOR else ROW_COLOR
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
		onSelect = function(handler: SelectionHandler)
			selectHandler = handler
		end,
		onClear = function(handler: ClearHandler)
			clearHandler = handler
		end,
	}
end

return CopyHud
