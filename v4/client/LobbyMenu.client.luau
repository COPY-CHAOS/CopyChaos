--!strict
local players = game:GetService("Players")
local me = players.LocalPlayer
local tween = game:GetService("TweenService")
local shared = game:GetService("ReplicatedStorage"):WaitForChild("CopyChaos")
local match = shared:WaitForChild("MatchAction") :: RemoteEvent
local shop = shared:WaitForChild("TrailShop") :: RemoteEvent
local rgb = Color3.fromRGB
local ink,white,gold = rgb(20,24,38),rgb(255,252,242),rgb(255,187,51)
local palette: {[string]:Color3} = {Aurora=rgb(88,255,149),Lagoon=rgb(0,228,255),Sunset=rgb(255,164,22),Orchid=rgb(199,94,255)}
for k,v in {CopyFX=true,OtherFX=true,Trails=true,HideUI=false,Detail="Auto",Visual="Auto",MusicVolume=.25,SFXVolume=.5} do me:SetAttribute(k,v) end
local function wear(p: Player)
	local function refresh()
		local char = p.Character
		if not char then return end
		local root = char:WaitForChild("HumanoidRootPart",8)
		if not root then return end
		local trail = root:FindFirstChild("Wake") :: Trail?
		local color = palette[p:GetAttribute("EquippedTrail") or ""]
		if not color or not me:GetAttribute("Trails") or (p~=me and not me:GetAttribute("OtherFX")) then
			if trail then trail.Enabled = false end
			return
		end
		if not trail then
			local wake = Instance.new("Trail")
			wake.Name = "Wake"
			local a = Instance.new("Attachment",root)
			local b = Instance.new("Attachment",root)
			a.Position = Vector3.new(-.62,-1.8,.5)
			b.Position = Vector3.new(.62,-1.8,.5)
			wake.Attachment0,wake.Attachment1 = a,b
			wake.WidthScale = NumberSequence.new(1,0)
			wake.Lifetime = .38
			wake.LightEmission = .8
			wake.Parent = root
			trail = wake
		end
		trail.Color = ColorSequence.new(color,white)
		trail.Enabled = true
	end
	p.CharacterAdded:Connect(refresh)
	p:GetAttributeChangedSignal("EquippedTrail"):Connect(refresh)
	local other=me:GetAttributeChangedSignal("OtherFX"):Connect(refresh)
	local conn = me:GetAttributeChangedSignal("Trails"):Connect(refresh)
	p.AncestryChanged:Connect(function() if not p.Parent then conn:Disconnect() other:Disconnect() end end)
	task.spawn(refresh)
end
players.PlayerAdded:Connect(wear)
for _,p in players:GetPlayers() do wear(p) end


local U=require(script.Parent.Style)
local gui=Instance.new("ScreenGui")
gui.Name="Harbor"
gui.ResetOnSpawn=false
gui.DisplayOrder=6
gui.Parent=me.PlayerGui
local left=U.box(gui,10,0,82,283)
local right=U.box(gui,0,0,82,283)
left.Name="Left"
right.Name="Right"
left.AnchorPoint=Vector2.new(0,.5)
right.AnchorPoint=Vector2.new(1,.5)
left.Position=UDim2.new(0,10,.43,0)
right.Position=UDim2.new(1,-10,.43,0)
local wallet=U.box(gui,0,0,212,64,U.ink)
wallet.Position=UDim2.new(.5,0,0,6)
wallet.AnchorPoint=Vector2.new(.5,0)
U.stroke(wallet,U.gold,2)
U.icon(wallet,"Coin",5,4,36)
local cash=U.label(wallet,"",41,1,94,36,23,U.gold)
local level=U.label(wallet,"",133,1,76,36,19,U.cyan)
local rail=U.box(wallet,9,38,194,19,U.blue)
local xp=U.box(rail,0,0,0,19,U.green)
local points=U.label(rail,"",0,0,194,19,15)
for _,obj in {left,right,wallet} do
 local scale=Instance.new("UIScale",obj)
 local function resize()
  local v=gui.AbsoluteSize
  scale.Scale=math.clamp(math.min(v.X/700,v.Y/495),.49,1.1)
 end
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
end
local news=U.label(gui,"",0,0,420,26,17,U.cyan)
news.Name="MatchNews"
news.AnchorPoint=Vector2.new(.5,0)
news.Position=UDim2.new(.5,0,0,76)
local panels,buttons={},{}
local active
local function sync()
 local lobby=me:GetAttribute("InCopyChaosLobby")==true and not me:GetAttribute("Queued")
 left.Visible=lobby and not active and not me:GetAttribute("ResultsOpen")
 wallet.Visible=left.Visible
 right.Visible=not active and not me:GetAttribute("ResultsOpen")
 for key,b in buttons do b.Visible=lobby or key=="Settings" end
 local phase=match:GetAttribute("Phase")
 local ready=phase=="Waiting" or phase=="Countdown"
 local names=require(shared.Shared.MatchConfig).Names
 local people=match:GetAttribute("Summary") or ""
 news.Visible=left.Visible
 news.Text=if phase=="Prepare" or phase=="Active" then "Match live: "..(names[match:GetAttribute("Map")] or "").."  •  "..(match:GetAttribute("Alive") or 0).." still in"
  elseif phase=="Intermission" then "Next match opens in "..(match:GetAttribute("Seconds") or 0).."s"
  elseif phase=="Countdown" then "Match starting!  "..people
  else "Tap PLAY to join the next match"
 buttons.Play.Interactable=ready
 buttons.Play.Title.Text=if ready then "PLAY" else "LIVE"
 cash.Text=tostring(me:GetAttribute("Coins") or 0)
 local score=me:GetAttribute("XP") or 0
 level.Text="Lv. "..(1+math.floor(score/500))
 points.Text=(score%500).." / 500 XP"
 U.tween(xp,{Size=UDim2.fromScale(score%500/500,1)})
end
local function close()
 if active then active.Visible=false active=nil end
 me:SetAttribute("MenuOpen",false)
 if buttons.Play then sync() end
end
local function show(key)
 close()
 active=panels[key]
 active.Visible=true
 me:SetAttribute("MenuOpen",true)
 active.Position=UDim2.new(.5,0,.5,28)
 U.tween(active,{Position=UDim2.new(.5,0,.5,10)})
 sync()
end
panels.Settings=require(script.Parent.Settings)(gui,close)
local colors={rgb(88,172,255),rgb(255,69,95),rgb(67,211,255),rgb(130,124,240),U.green,U.gold}
for i,key in {"Guide","Shop","Clouds","Settings","Play","Daily"} do
 local b=U.button(if i<=3 then left else right,key,"",3,(i-1)%3*96,76,74,colors[i],function()
  if key=="Play" then match:FireServer("Join") else show(key) end
 end)
 U.stroke(b,white,1.6)
 U.icon(b,key,3,-4,70)
 U.label(b,string.upper(key),-12,54,100,31,20).Name="Title"
 buttons[key]=b
end

local rules=require(shared.Shared.MatchConfig)
local guide=U.panel(gui,"Guide","How to play",560,470,close)
panels.Guide=guide
local function line(text,y,h,color)
 local t=U.label(guide,text,25,y,510,h,17,color)
 t.TextXAlignment=Enum.TextXAlignment.Left
end
line("COPY  Pick a nearby player and tap Copy. You mirror their steps and jumps from your own spot. Tap Disconnect to break away.",42,62)
line("SURVIVE  Orange floor is about to drop, and red floor never comes back. Decks and bridges are only safe for "..rules.PerchLimit.." seconds.",106,62)
line("WIN  Last player standing wins. If time runs out, everyone left shares first place.",170,44)
local places=rules.Scoring.PlacePoints
line("POINTS  1 per second survived, plus "..places[1].." / "..places[2].." / "..places[3].." for the top three. In Copy Challenge, moving while you copy a player adds up to "..rules.Variations.CopyChallenge.copyPointCap..". Points become XP, and placing earns coins.",216,82,U.cyan)
U.button(guide,"Practice","PRACTICE WITH THE NOOB",120,306,320,50,U.gold,function()
 close()
 match:FireServer("Practice")
end)
local hint=U.label(guide,"Daily emotes",40,360,480,34,17,U.gold)
for i,name in {"Wave","Cheer"} do
 local b=U.button(guide,name,name,50+(i-1)*235,396,222,50,U.green,function()
  local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
  if not h or not me:GetAttribute("Owns"..name) then return end
  local a=Instance.new("Animation")
  a.AnimationId="rbxassetid://"..(if h.RigType==Enum.HumanoidRigType.R15 then ({507770239,507770677})[i] else ({128777973,129423030})[i])
  local ok=pcall(function()
   local track=h.Animator:LoadAnimation(a)
   track.Priority=Enum.AnimationPriority.Action
   track.Looped=false
   track:Play()
  end)
  a:Destroy()
  if ok then close() else hint.Text="Emote unavailable for this character" end
 end)
 local function refresh()
  b.Interactable=me:GetAttribute("Owns"..name)==true
  b.Caption.Text=if b.Interactable then name else name.." • Day "..i*3
  b.BackgroundColor3=if b.Interactable then U.green else U.blue
 end
 me:GetAttributeChangedSignal("Owns"..name):Connect(refresh)
 refresh()
end
local clouds=U.panel(gui,"Clouds","Cloud Run",460,286,close)
panels.Clouds=clouds
U.icon(clouds,"Clouds",181,37,98)
U.label(clouds,"Start west of the fountain. Land on all 20 clouds in order. Watch the moving pads at 8, 13 and 17!",20,126,420,90,20)
local step=U.label(clouds,"",15,222,430,46,22,U.gold)
local run=U.label(gui,"",0,0,170,32,19,U.cyan)
run.Position=UDim2.new(.5,-85,0,102)
local function progress()
 run.Text="Cloud Run   "..(me:GetAttribute("CloudStep") or 0).." / 20"
 run.Visible=left.Visible and me:GetAttribute("CloudStep")~=nil
 step.Text=(me:GetAttribute("CloudStep") or 0).." / 20    •    100 coins once a day, then 10"
end
progress()
left:GetPropertyChangedSignal("Visible"):Connect(progress)
me:GetAttributeChangedSignal("CloudStep"):Connect(progress)
local store=U.panel(gui,"Shop","Trail shop",490,358,close)
panels.Shop=store
local balance=U.label(store,"",15,38,460,46,22,U.gold)
local actions={}
for i,name in {"Lagoon","Orchid","Sunset","Aurora"} do
 local r=U.box(store,20,88+(i-1)*63,450,54,U.ink)
 r.Name=name.."Row"
 for j=1,3 do
  local streak=U.box(r,10+j*5,8+j*9,48-j*5,6,palette[name])
  streak.Rotation=-21
 end
 U.label(r,name,72,0,170,54,23,palette[name]).TextXAlignment=Enum.TextXAlignment.Left
 actions[name]=U.button(r,name,"Buy",254,6,188,42,U.green,function() shop:FireServer(name) end)
end
local function inventory()
 balance.Text=if me:GetAttribute("Profile")=="Unavailable" then "Saving unavailable" else (me:GetAttribute("Coins") or 0).." coins"
 for name,b in actions do
  local own=me:GetAttribute("Owns"..name)
  local equipped=me:GetAttribute("EquippedTrail")==name
  b.Interactable=own==true or name~="Aurora"
  b.Caption.Text=if equipped then "Unequip" elseif own then "Equip" elseif name=="Aurora" then "Day 4" else "100 coins"
  b.BackgroundColor3=if equipped then U.red elseif own then U.green else U.blue
 end
end
inventory()
local daily=U.panel(gui,"Daily","Daily Rewards",710,362,close)
panels.Daily=daily
local msg=U.label(daily,"",20,40,670,36,19,U.gold)
local scroll=Instance.new("ScrollingFrame",daily)
scroll.Name="Gifts"
scroll.Position=UDim2.fromOffset(17,83)
scroll.Size=UDim2.fromOffset(676,224)
scroll.BackgroundTransparency=1
scroll.BorderSizePixel=0
scroll.CanvasSize=UDim2.fromOffset(1176,0)
scroll.ScrollingDirection=Enum.ScrollingDirection.X
scroll.ScrollBarThickness=7
scroll.ScrollBarImageColor3=U.cyan
local cards={}
for i,prize in require(shared.Shared.MatchConfig).Rewards do
 local c=U.box(scroll,7+167*(i-1),5,155,202,U.blue)
 c.Name="Day"..i
 U.stroke(c,white,2)
 U.shade(c)
 U.label(c,"DAY "..i,0,4,155,31,23,U.gold)
 U.icon(c,if prize.emote then "Play" elseif prize.trail then "Clouds" elseif prize.coins then "Coin" else "Cup",38,34,79)
 U.label(c,prize.label,4,109,147,44,18)
 local b=U.button(c,"Claim"..i,"Claim",10,156,135,37,U.green,function()
  msg.Text="Claiming..."
  shop:FireServer("Claim")
 end)
 cards[i]=b
end
local function dailyState()
 local day=me:GetAttribute("ClaimDay") or 0
 local ready=(me:GetAttribute("ClaimDate") or -1)<math.floor(workspace:GetServerTimeNow()/86400)
 if ready and day==7 then day=0 end
 local state=me:GetAttribute("Profile")
 local enabled=state=="Studio" or state=="Ready"
 msg.Text=if not enabled then "Profile • "..(state or "Loading") elseif ready then "Your gift is ready!" else "Come back after 00:00 UTC"
 for i,b in cards do
  local can=enabled and ready and i==day+1
  b.Interactable=can
  b.Caption.Text=if can then "CLAIM" elseif i<=day then "Claimed" else "Locked"
  b.BackgroundColor3=if can then U.green elseif i<=day then U.blue else rgb(74,87,138)
  b.Parent.BackgroundColor3=if can then rgb(17,177,255) elseif i==7 then rgb(170,81,238) else U.blue
 end
 buttons.Daily.Title.Text=if enabled and ready then "DAILY!" else "DAILY"
end
for i,dir in {-1,1} do
 U.button(daily,"Page"..i,if i==1 then "‹" else "›",if i==1 then 21 else 627,312,62,38,U.blue,function()
  U.tween(scroll,{CanvasPosition=Vector2.new(math.clamp(scroll.CanvasPosition.X+dir*501,0,math.max(0,scroll.AbsoluteCanvasSize.X-scroll.AbsoluteWindowSize.X)),0)})
 end)
end
U.label(daily,"Scroll for all seven gifts",91,313,528,35,18)
dailyState()
task.spawn(function() while gui.Parent do task.wait(10) dailyState() end end)
shop.OnClientEvent:Connect(function(result)
 inventory()
 dailyState()
 if result=="Claimed" then
  msg.Text="Gift collected!"
  local b=cards[me:GetAttribute("ClaimDay")] or cards[1]
  b.Parent.Rotation=-6
  U.tween(b.Parent,{Rotation=0},.4)
 elseif result~="Equipped" and result~="Unequipped" then msg.Text=result balance.Text=result end
end)
me.AttributeChanged:Connect(function(k)
 if k=="ResultsOpen" and me:GetAttribute(k) then close() return end
 if k=="Queued" or k=="InCopyChaosLobby" then close()
 elseif k=="ClaimDay" or k=="ClaimDate" or k=="Profile" then dailyState() inventory()
 elseif k=="ResultsOpen" or k=="XP" or k=="Coins" or k=="EquippedTrail" or k:sub(1,4)=="Owns" then sync() inventory() end
end)
for _,name in {"Phase","Seconds","Alive","Summary"} do match:GetAttributeChangedSignal(name):Connect(sync) end
close()

-- First visit: offer the one-minute practice. Finishing or skipping it is saved.
local welcome=U.panel(gui,"Welcome","Welcome!",500,270,function() close() match:FireServer("SkipTutorial") end)
panels.Welcome=welcome
U.label(welcome,"Copy other players' moves, dodge the falling floor and be the last one standing. Want to try it with the Noob first? It takes about a minute.",30,44,440,110,20)
U.button(welcome,"Start","PRACTICE",30,176,212,58,U.green,function() close() match:FireServer("Practice") end)
U.button(welcome,"Skip","SKIP",258,176,212,58,U.blue,function() close() match:FireServer("SkipTutorial") end)
local offered=false
local function offer()
 local profile=me:GetAttribute("Profile")
 if offered or not profile or profile=="Loading" then return end
 if me:GetAttribute("TutorialDone") then offered=true return end
 if not left.Visible then return end
 offered=true
 show("Welcome")
end
me:GetAttributeChangedSignal("Profile"):Connect(offer)
me:GetAttributeChangedSignal("InCopyChaosLobby"):Connect(offer)
offer()
local market=workspace:WaitForChild("Lobby"):WaitForChild("EchoStage")
for _,v in market:GetChildren() do
 if v.Name=="Gem" then
  local prompt=Instance.new("ProximityPrompt")
  prompt.ActionText="Trail shop"
  prompt.MaxActivationDistance=7
  prompt.RequiresLineOfSight=false
  prompt.Triggered:Connect(function() if gui.Enabled and left.Visible then show("Shop") end end)
  local function available() prompt.Enabled=gui.Enabled and left.Visible end
  gui:GetPropertyChangedSignal("Enabled"):Connect(available)
  left:GetPropertyChangedSignal("Visible"):Connect(available)
  available()
  prompt.Parent=v
 end
end
