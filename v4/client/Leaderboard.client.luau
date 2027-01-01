--!strict
-- Lobby panel showing the server-published top 5 wins. Reads attributes from
-- ReplicatedStorage.CopyChaosLeaderboard, which the server refreshes after
-- every round. Lobby only; hidden everywhere else.
local Players = game:GetService("Players")
local p = Players.LocalPlayer
local gui = Instance.new("ScreenGui")
gui.Name = "Leaderboard"
gui.DisplayOrder = 6
gui.ResetOnSpawn = false
gui.Parent = p:WaitForChild("PlayerGui")
local U = require(script.Parent.Style)
local root = game:GetService("ReplicatedStorage")
local feed = root:WaitForChild("CopyChaosLeaderboard", 30)

local panel
local trigger

local function rebuild()
	if not panel or not feed then return end
	local list = panel:FindFirstChild("Board")
	if not list then return end
	for _, child in list:GetChildren() do
		child:Destroy()
	end
	local available = feed:GetAttribute("Available") == true
	local rowHeight = 34
	for i = 1, 5 do
		local name = feed:GetAttribute("Top" .. i .. "Name")
		local wins = feed:GetAttribute("Top" .. i .. "Wins")
		local row = U.box(list, 0, (i - 1) * (rowHeight + 4), 388, rowHeight, U.ink, 8)
		local caption = if not available then "…" elseif name then name else "— no wins yet —"
		U.label(row, i .. ".  " .. caption, 10, 0, 258, rowHeight, 17, if name then U.gold else U.cyan).TextXAlignment = Enum.TextXAlignment.Left
		if wins then
			U.label(row, tostring(wins) .. " wins", 268, 0, 112, rowHeight, 15, U.cyan)
		end
	end
end

local function closePanel()
	if panel then panel.Visible = false end
	refreshView()
end

function refreshView()
	if not trigger or not panel then return end
	local inLobby = p:GetAttribute("InCopyChaosLobby") == true
	trigger.Visible = inLobby and not panel.Visible
	if not inLobby then panel.Visible = false end
end

local function openPanel()
	if panel then panel.Visible = true end
	if trigger then trigger.Visible = false end
	rebuild()
end

panel = U.panel(gui, "WinsPanel", "Top wins", 430, 300, closePanel)
panel.Visible = false
local list = Instance.new("Frame")
list.Name = "Board"
list.Position = UDim2.fromOffset(20, 44)
list.Size = UDim2.fromOffset(390, 234)
list.BackgroundTransparency = 1
list.Parent = panel

if feed then
	feed.AttributeChanged:Connect(rebuild)
end

trigger = U.button(gui, "WinsButton", "TOP WINS", 0, 0, 120, 32, U.gold, openPanel)
trigger.AnchorPoint = Vector2.new(1, 1)
trigger.Position = UDim2.new(1, -16, 1, -16)
trigger.Visible = false

p:GetAttributeChangedSignal("InCopyChaosLobby"):Connect(refreshView)
refreshView()
rebuild()
