--!strict
local p=game.Players.LocalPlayer
local root=game.ReplicatedStorage:WaitForChild("CopyChaos")
local cfg=require(root.Shared.MatchConfig)
local m=root:WaitForChild("MatchAction")
local U=require(script.Parent.Style)
local gui=Instance.new("ScreenGui")
gui.Name="Match"
gui.DisplayOrder=4
gui.ResetOnSpawn=false
gui.Parent=p:WaitForChild("PlayerGui")
local vote=U.box(gui,0,0,654,228,U.ink,20)
vote.Name="Ballot"
vote.AnchorPoint=Vector2.new(.5,0)
vote.Position=UDim2.new(.5,0,0,6)
U.stroke(vote,U.cyan,2)
local scale=Instance.new("UIScale",vote)
local function resize()
 scale.Scale=math.min(1,(gui.AbsoluteSize.X-20)/654,gui.AbsoluteSize.Y/404)
end
resize()
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
local status=U.label(vote,"",8,2,492,48,23)
U.button(vote,"Leave","LEAVE",515,8,126,36,U.red,function() m:FireServer("Leave") end)
local cards={}
for i,id in cfg.Maps do
 local b=U.button(vote,id,"",13+(i-1)*212,54,203,160,U.blue,function() m:FireServer("Vote",id) end)
 require(script.Parent.Postcards)(b,i)
 U.label(b,cfg.Names[id],0,107,203,30,22)
 cards[id]=U.label(b,"",0,134,203,24,18,U.gold)
end
local finish=U.button(gui,"Finish","End test",0,0,110,34,U.red,function() m:FireServer("Finish") end)
finish.Position=UDim2.new(1,-115,.52,0)
local clock=U.label(gui,"",5,0,142,35,23,U.gold)
clock.Position=UDim2.new(0,4,0,0)
local spectator=U.box(gui,0,0,330,58,U.ink,14)
spectator.AnchorPoint=Vector2.new(.5,1)
spectator.Position=UDim2.new(.5,0,1,-16)
U.stroke(spectator,U.cyan,2)
local previous=U.button(spectator,"Previous","PREVIOUS",7,9,105,40,U.blue,function() m:FireServer("SpectatePrevious") end)
local watching=U.label(spectator,"Watching players",116,8,98,42,15,U.gold)
watching.TextWrapped=true
local nextButton=U.button(spectator,"Next","NEXT",218,9,105,40,U.blue,function() m:FireServer("SpectateNext") end)
local results
local function close() results.Visible=false p:SetAttribute("ResultsOpen",false) end
results=U.panel(gui,"Results","Round results",600,382,close)
local title=U.label(results,"",20,42,560,52,27,U.gold)
U.icon(results,"Cup",17,35,60)
local board=Instance.new("ScrollingFrame",results)
board.Size=UDim2.fromOffset(570,223)
board.Position=UDim2.fromOffset(15,94)
board.BackgroundTransparency=1
board.BorderSizePixel=0
board.ScrollBarThickness=5
local reward=U.label(results,"",12,323,576,51,22,U.green)
local serial=0
local receipt
local payout=""
local function showPayout()
 local state=p:GetAttribute("RoundReceipt")
 if not receipt or state==receipt then
  reward.Text=payout
  reward.TextColor3=U.green
 elseif state=="Failed" then
  reward.Text="Save unavailable • reward unconfirmed"
  reward.TextColor3=U.red
 else
  reward.Text="Saving rewards..."
  reward.TextColor3=U.gold
 end
end
p:GetAttributeChangedSignal("RoundReceipt"):Connect(showPayout)
root:WaitForChild("Results").OnClientEvent:Connect(function(rows,ticket)
 receipt=ticket
 serial+=1
 local token=serial
 board:ClearAllChildren()
 board.CanvasSize=UDim2.fromOffset(0,#rows*54)
 local height=math.min(4,#rows)*54+7
 board.Size=UDim2.fromOffset(570,height)
 reward.Position=UDim2.fromOffset(12,100+height)
 results.Size=UDim2.fromOffset(600,159+height)
 board.CanvasPosition=Vector2.zero
 title.Text="Round complete"
 reward.Text=""
 for i,row in rows do
  local r=U.box(board,2,(i-1)*54,557,49,if row.winner then U.blue else U.ink)
  U.label(r,if row.winner then "WIN" else "#"..i,0,0,68,49,20,U.gold)
  U.label(r,row.name,72,0,203,49,19).TextXAlignment=Enum.TextXAlignment.Left
  U.label(r,row.score.." pts",276,0,96,49,20,U.cyan)
  U.label(r,"+"..row.coins.." coins  +"..row.xp.." XP",371,0,185,49,16)
  if row.id==p.UserId then
   title.Text=if row.winner then "Victory!" else "Round complete"
   payout="You earned  +"..row.coins.." coins  •  +"..row.xp.." XP"
  end
 end
 showPayout()
 p:SetAttribute("ResultsOpen",true)
 results.Visible=true
 results.Position=UDim2.new(.5,0,.5,48)
 U.tween(results,{Position=UDim2.new(.5,0,.5,10)},.27)
 task.delay(12,function() if token==serial then close() end end)
end)
local function render()
 local queued=p:GetAttribute("Queued")==true
 local active=p:GetAttribute("MatchId")~=nil
	local isSpectator=p:GetAttribute("Eliminated")==true
 local seconds=m:GetAttribute("Seconds")
	vote.Visible=queued and not active and not isSpectator and not p:GetAttribute("MenuOpen") and (not seconds or seconds>3)
 status.Text=(if seconds then "VOTE A MAP     •     " else "WAITING     •     ")..(m:GetAttribute("Summary") or "")
 if queued and results.Visible then close() end
 for id,label in cards do
  local count=m:GetAttribute(id) or 0
  local chosen=p:GetAttribute("Vote")==id
  label.Text=(if chosen then "YOUR PICK  •  " else "")..count..(if count==1 then " vote" else " votes")
  label.Parent.Interactable=m:GetAttribute("Phase")=="Countdown"
  label.Parent.BackgroundColor3=if chosen then U.green else U.blue
 end
	finish.Visible=active and not isSpectator and game:GetService("RunService"):IsStudio()
	clock.Visible=active and not isSpectator
	spectator.Visible=isSpectator
	local targetId=p:GetAttribute("SpectatorTargetUserId")
	local target=if typeof(targetId)=="number" then game.Players:GetPlayerByUserId(targetId) else nil
	local humanoid=target and target.Character and target.Character:FindFirstChildOfClass("Humanoid")
	local camera=workspace.CurrentCamera
	if isSpectator then
		watching.Text=if target then "Watching "..target.DisplayName else "Waiting for survivor"
		if camera and humanoid then camera.CameraType=Enum.CameraType.Custom; camera.CameraSubject=humanoid end
	elseif camera and p.Character then
		local ownHumanoid=p.Character:FindFirstChildOfClass("Humanoid")
		if ownHumanoid then camera.CameraType=Enum.CameraType.Custom; camera.CameraSubject=ownHumanoid end
	end
end
p.AttributeChanged:Connect(render)
m.AttributeChanged:Connect(render)
render()
while gui.Parent do
	render()
 clock.Position=if gui.AbsoluteSize.Y<510 then UDim2.new(.62,0,0,0) else UDim2.new(0,4,0,0)
 local left=math.max(0,math.ceil((m:GetAttribute("EndsAt") or 0)-workspace:GetServerTimeNow()))
 clock.Text=string.format("%d:%02d",math.floor(left/60),left%60)
 task.wait(.25)
end
