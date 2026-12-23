--!strict
-- Numeric practice keys are outside the accepted player protocol range.
export type Target = Player | Model
local Targets = {}
function Targets.id(target: Target): number
	if target:IsA("Player") then return target.UserId end
	return target:GetAttribute("PracticeId")
end
function Targets.sameMatch(player: Player, other: Target): boolean
	if player:GetAttribute("Eliminated") == true or other:GetAttribute("Eliminated") == true then return false end
	local match = player:GetAttribute("MatchId")
	if match then return other:GetAttribute("MatchId") == match end
	-- Legacy ArenaService only, with no lobby membership attributes.
	return player:GetAttribute("InCopyChaosLobby") == nil and other:IsA("Player")
		and other:GetAttribute("InCopyChaosLobby") == nil and other:GetAttribute("MatchId") == nil
end
function Targets.live(target: Target): (Model?, Humanoid?, BasePart?)
	local character: Model?
	if target:IsA("Player") then
		if target.Parent ~= game:GetService("Players") then return nil,nil,nil end
		character = target.Character
	else
		character = target
	end
	if not character or not character:IsDescendantOf(workspace) then return nil,nil,nil end
	local human = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not human or human.Health<=0 or not root or not root:IsA("BasePart") then return nil,nil,nil end
	return character,human,root
end
return Targets
