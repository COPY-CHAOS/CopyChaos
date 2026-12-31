--!strict
-- Everything a player sees about a round: ballot, round card, status, warnings, spectating, results.
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local p=Players.LocalPlayer
local root=game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local cfg=require(root.Shared.MatchConfig)
local m=root:WaitForChild("MatchAction")
local U=require(script.Parent.Style)
local gui=Instance.new("ScreenGui")
gui.Name="Match"
gui.DisplayOrder=4
gui.ResetOnSpawn=false
gui.Parent=p:WaitForChild("PlayerGui")
local function compact(): boolean return gui.AbsoluteSize.Y<510 end
local function variation() return cfg.Variations[m:GetAttribute("Variation") or ""] end

-- Ballot
local vote=U.box(gui,0,0,654,254,U.ink,20)
vote.Name="Ballot"
vote.AnchorPoint=Vector2.new(.5,0)
vote.Position=UDim2.new(.5,0,0,6)
U.stroke(vote,U.cyan,2)
local scale=Instance.new("UIScale",vote)
local status=U.label(vote,"",8,2,492,48,23)
U.button(vote,"Leave","LEAVE",515,8,126,36,U.red,function() m:FireServer("Leave") end)
local cards={}
for i,id in cfg.Maps do
 local b=U.button(vote,id,"",13+(i-1)*212,54,203,160,U.blue,function() m:FireServer("Vote",id) end)
 require(script.Parent.Postcards)(b,i)
 U.label(b,cfg.Names[id],0,107,203,30,22)
 cards[id]=U.label(b,"",0,134,203,24,18,U.gold)
end
local upcoming=U.label(vote,"",10,217,634,34,17,U.cyan)

-- Round card shown while players get ready
local card=U.box(gui,0,0,520,118,U.ink,18)
card.Name="RoundCard"
card.AnchorPoint=Vector2.new(.5,1)
card.Visible=false
U.stroke(card,U.gold,2)
local cardScale=Instance.new("UIScale",card)
local cardTitle=U.label(card,"",10,5,500,40,27,U.gold)
local cardRule=U.label(card,"",16,44,488,68,19)

-- Clock, survivors and event feed
local backing=U.box(gui,0,0,184,64,U.ink,14)
backing.Name="Backing"
backing.BackgroundTransparency=.3
local clock=U.label(gui,"",5,0,220,38,29,U.gold)
clock.Name="Clock"
local alive=U.label(gui,"",5,0,220,24,17,U.cyan)
alive.Name="Alive"
local feed=U.label(gui,"",0,0,250,64,15)
feed.Name="Feed"
feed.TextYAlignment=Enum.TextYAlignment.Top
local alarm=U.label(gui,"",0,0,520,44,30,Color3.fromRGB(255,120,70))
alarm.Name="Alarm"
alarm.AnchorPoint=Vector2.new(.5,.5)
alarm.Position=UDim2.fromScale(.5,.53)

local finish=U.button(gui,"Finish","End test",0,0,110,34,U.red,function() m:FireServer("Finish") end)
finish.Position=UDim2.new(1,-115,.52,0)

-- Practice coach
local coach=U.box(gui,0,0,560,112,U.ink,18)
coach.Name="Coach"
coach.AnchorPoint=Vector2.new(.5,1)
U.stroke(coach,U.cyan,2)
local coachScale=Instance.new("UIScale",coach)
local coachStep=U.label(coach,"",14,4,380,30,18,U.gold)
coachStep.TextXAlignment=Enum.TextXAlignment.Left
local coachText=U.label(coach,"",14,46,532,64,19)
local coachExit=U.button(coach,"LeavePractice","LEAVE",424,5,126,42,U.red,function() m:FireServer("LeavePractice") end)
local lessons={
 "Your target is the Noob. Tap Copy: you will mirror its steps and jumps from where you stand.",
 "You are copying! Tap Copy again to disconnect and take back control.",
 "Now lead. Tap Copy Me, then walk around: the Noob mirrors you.",
 "Orange floor is about to vanish. Watch the bright tile, and never stand on orange in a match!",
 "You are ready! In a match, falling means you are out and can watch the others. Last one standing wins.",
}

-- Spectating
local spectator=U.box(gui,0,0,420,86,U.ink,14)
spectator.Name="Spectator"
spectator.AnchorPoint=Vector2.new(.5,1)
spectator.Position=UDim2.new(.5,0,1,-16)
U.stroke(spectator,U.cyan,2)
local spectatorScale=Instance.new("UIScale",spectator)
local outcome=U.label(spectator,"",8,3,404,30,17,U.gold)
U.button(spectator,"Previous","PREVIOUS",7,38,96,40,U.blue,function() m:FireServer("SpectatePrevious") end)
local watching=U.label(spectator,"",106,38,118,40,15)
U.button(spectator,"Next","NEXT",227,38,86,40,U.blue,function() m:FireServer("SpectateNext") end)
U.button(spectator,"Lobby","LOBBY",319,38,94,40,U.red,function() m:FireServer("SpectateLeave") end)

-- Results
local results
local function close() results.Visible=false p:SetAttribute("ResultsOpen",false) end
results=U.panel(gui,"Results","Round results",600,382,close)
local title=U.label(results,"",20,38,560,42,27,U.gold)
local subtitle=U.label(results,"",20,74,560,22,15,U.cyan)
U.icon(results,"Cup",17,35,60)
local board=Instance.new("ScrollingFrame",results)
board.Name="Board"
board.Position=UDim2.fromOffset(15,100)
board.BackgroundTransparency=1
board.BorderSizePixel=0
board.ScrollBarThickness=5
local breakdown=U.label(results,"",12,0,576,26,16)
breakdown.Name="Breakdown"
local reward=U.label(results,"",12,0,366,46,20,U.green)
reward.Name="Reward"
local again=U.button(results,"PlayAgain","PLAY AGAIN",396,0,186,44,U.green,function()
 close()
 -- The server only takes joins once the intermission is over.
 p:SetAttribute("WantsMatch",true)
end)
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
local function time(seconds) return string.format("%d:%02d",math.floor(seconds/60),seconds%60) end
local function ordinal(place)
 return place..(if place%100>=11 and place%100<=13 then "th" else ({"st","nd","rd"})[place%10] or "th")
end
root:WaitForChild("Results").OnClientEvent:Connect(function(rows,ticket,info)
 receipt=ticket
 serial+=1
 local token=serial
 board:ClearAllChildren()
 board.CanvasSize=UDim2.fromOffset(0,#rows*54)
 local height=math.min(4,#rows)*54+7
 board.Size=UDim2.fromOffset(570,height)
 breakdown.Position=UDim2.fromOffset(12,104+height)
 reward.Position=UDim2.fromOffset(12,132+height)
 again.Position=UDim2.fromOffset(396,132+height)
 results.Size=UDim2.fromOffset(600,190+height)
 board.CanvasPosition=Vector2.zero
 subtitle.Text=info.map.."  •  "..info.variation
 local winners=0
 for _,row in rows do if row.winner then winners+=1 end end
 for i,row in rows do
  local mine=row.id==p.UserId
  local r=U.box(board,2,(i-1)*54,557,49,if row.winner then U.blue else U.ink)
  if mine then U.stroke(r,U.gold,2) end
  U.label(r,if row.winner then "WIN" else ordinal(row.place),0,0,68,49,20,U.gold)
  local name=U.label(r,row.name..(if row.left then "  (left)" else ""),72,0,180,49,18)
  name.TextXAlignment=Enum.TextXAlignment.Left
  name.TextTruncate=Enum.TextTruncate.AtEnd
  U.label(r,time(row.seconds),252,0,60,49,18)
  U.label(r,row.score.." pts",312,0,84,49,18,U.cyan)
  U.label(r,"+"..row.coins.." coins  +"..row.xp.." XP",396,0,160,49,15)
  if mine then
   title.Text=if row.winner and row.survived and winners==1 then "Victory!"
    elseif row.winner and row.survived then "Shared victory!"
    elseif row.winner then "Draw!"
    elseif #rows==1 then "Practice round complete"
    else "You finished "..ordinal(row.place).." of "..#rows
   breakdown.Text="Survival "..row.survivalPoints.."  +  Placement "..row.placePoints
    ..(if info.copyPoints then "  +  Copying "..row.copyPoints else "").."  =  "..row.score.." points"
   payout=if row.coins>0 or row.xp>0 then "You earned  +"..row.coins.." coins  •  +"..row.xp.." XP"
    else "Survive "..cfg.RoundRewards.MinimumSeconds.." seconds to earn rewards"
  end
 end
 showPayout()
 p:SetAttribute("ResultsOpen",true)
 results.Visible=true
 results.Position=UDim2.new(.5,0,.5,48)
 U.tween(results,{Position=UDim2.new(.5,0,.5,10)},.27)
 task.delay(15,function() if token==serial then close() end end)
end)

-- Event feed
local lines={}
local function pushFeed(text)
 table.insert(lines,text)
 if #lines>3 then table.remove(lines,1) end
 feed.Text=table.concat(lines,"\n")
 task.delay(6,function()
  local at=table.find(lines,text)
  if at then table.remove(lines,at) feed.Text=table.concat(lines,"\n") end
 end)
end
root:WaitForChild("MatchNotice").OnClientEvent:Connect(function(message)
 if message.kind~="Out" then return end
 if message.userId==p.UserId then
  outcome.Text=message.reason.."  •  "..ordinal(message.place).." place"
 else
  pushFeed(message.name.." is out  •  "..message.remaining.." left")
 end
end)

local function resize()
 local size=gui.AbsoluteSize
 scale.Scale=math.min(1,(size.X-20)/654,size.Y/404)
 local narrow=math.min(1,(size.X-20)/560,size.Y/480)
 cardScale.Scale=narrow
 coachScale.Scale=narrow
 spectatorScale.Scale=math.min(1,(size.X-20)/420,size.Y/420)
 -- Top centre, except on phones where the Copy panel is up there.
 local small=compact()
 for item,y in {[clock]=if small then 0 else 2,[alive]=if small then 32 else 38,[feed]=if small then 56 else 64} do
  item.AnchorPoint=Vector2.new(if small then 0 else .5,0)
  item.Position=UDim2.new(if small then .56 else .5,0,0,y)
  item.TextXAlignment=if small then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
 end
 backing.AnchorPoint=Vector2.new(if small then 0 else .5,0)
 backing.Position=UDim2.new(if small then .56 else .5,if small then -10 else 0,0,0)
 backing.Size=UDim2.fromOffset(if small then 150 else 184,if small then 58 else 64)
 card.Position=UDim2.new(.5,0,1,if small then -14 else -70)
 finish.Position=if small then UDim2.new(1,-115,0,2) else UDim2.new(1,-115,.52,0)
 coach.Position=UDim2.new(.5,0,1,if small then -10 else -40)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
resize()

local function render()
 local queued=p:GetAttribute("Queued")==true
 local practicing=p:GetAttribute("Practicing")==true
 local active=p:GetAttribute("MatchId")~=nil and not practicing
 local out=p:GetAttribute("Eliminated")==true
 local phase=m:GetAttribute("Phase")
 local seconds=m:GetAttribute("Seconds")
 local rules=variation()
 vote.Visible=queued and not active and not p:GetAttribute("MenuOpen")
 status.Text=(if seconds then "VOTE A MAP     •     " else "WAITING     •     ")..(m:GetAttribute("Summary") or "")
 upcoming.Text=if rules then "NEXT ROUND: "..string.upper(rules.name).."  •  "..rules.rule else ""
 if queued and results.Visible then close() end
 for id,label in cards do
  local count=m:GetAttribute(id) or 0
  local chosen=p:GetAttribute("Vote")==id
  label.Text=(if chosen then "YOUR PICK  •  " else "")..count..(if count==1 then " vote" else " votes")
  label.Parent.Interactable=phase=="Countdown"
  label.Parent.BackgroundColor3=if chosen then U.green else U.blue
 end
 local preparing=active and phase=="Prepare"
 card.Visible=preparing and not out
 if preparing and rules then
  cardTitle.Text=(cfg.Names[m:GetAttribute("Map")] or "").."  •  "..rules.name
  cardRule.Text=rules.rule
 end
 clock.Visible=active and not results.Visible
 alive.Visible=clock.Visible
 backing.Visible=clock.Visible
 feed.Visible=clock.Visible
 alive.Text=(m:GetAttribute("Alive") or 0).." of "..(m:GetAttribute("Total") or 0).." left"
 finish.Visible=active and not out and Run:IsStudio()
 spectator.Visible=out and active
 local step=p:GetAttribute("PracticeStep")
 coach.Visible=practicing and step~=nil and not p:GetAttribute("MenuOpen")
 if coach.Visible then
  local done=step==#lessons
  coachStep.Text=if done then "PRACTICE COMPLETE" else "PRACTICE  "..step.." OF "..(#lessons-1)
  coachText.Text=lessons[step]
  coachExit.Caption.Text=if done then "LOBBY" else "LEAVE"
  coachExit.BackgroundColor3=if done then U.green else U.red
 end
 if p:GetAttribute("WantsMatch") and (phase=="Waiting" or phase=="Countdown") then
  p:SetAttribute("WantsMatch",nil)
  if p:GetAttribute("InCopyChaosLobby") and not queued then m:FireServer("Join") end
 end
end
p:GetAttributeChangedSignal("PracticeFalls"):Connect(function()
 pushFeed("You fell! In a match, that puts you out.")
end)

-- Camera follows the chosen survivor, and always comes back.
local function updateCamera()
 local camera=workspace.CurrentCamera
 if not camera then return end
 local subject=p.Character
 if p:GetAttribute("Eliminated")==true then
  local id=p:GetAttribute("SpectatorTargetUserId")
  local target=if typeof(id)=="number" then Players:GetPlayerByUserId(id) else nil
  watching.Text=if target then "Watching "..target.DisplayName else "Waiting for a survivor"
  subject=if target and target.Character then target.Character else subject
 end
 local humanoid=subject and subject:FindFirstChildOfClass("Humanoid")
 if humanoid and camera.CameraSubject~=humanoid then
  camera.CameraType=Enum.CameraType.Custom
  camera.CameraSubject=humanoid
 end
end

-- Warn when the floor under you is about to go, or a perch is running out.
local ray=RaycastParams.new()
ray.RespectCanCollide=true
local function updateAlarm()
 local text=""
 local character=p.Character
 local part=character and character:FindFirstChild("HumanoidRootPart")
 if part and p:GetAttribute("MatchId")~=nil and p:GetAttribute("Eliminated")~=true then
  local perch=p:GetAttribute("PerchLeft")
  ray.FilterDescendantsInstances={character}
  local hit=workspace:Raycast(part.Position,Vector3.new(0,-9,0),ray)
  if hit and hit.Instance:GetAttribute("Falling") then
   text=if p:GetAttribute("Copying") then "FLOOR FALLING! DISCONNECT!" else "FLOOR FALLING! MOVE!"
  elseif perch then text="BACK TO THE FLOOR!  "..perch end
 end
 if alarm.Text~=text then
  alarm.Text=text
  p:SetAttribute("InDanger",text~="")
 end
end

p.AttributeChanged:Connect(render)
m.AttributeChanged:Connect(render)
render()
while gui.Parent do
 updateCamera()
 updateAlarm()
 local phase=m:GetAttribute("Phase")
 if phase=="Prepare" then clock.Text="GET READY"
 elseif phase=="Active" then
  clock.Text=time(math.max(0,math.ceil((m:GetAttribute("EndsAt") or 0)-workspace:GetServerTimeNow())))
 end
 task.wait(.1)
end
