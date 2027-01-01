--!strict
local Players=game:GetService("Players")
local Run=game:GetService("RunService")
local root=game.ReplicatedStorage.CopyChaos
local config=require(root.Shared.MatchConfig)
local Coins={}
local accounts={}
local store
local active=0
local memory=Run:IsStudio() and game.PlaceId==0
local storeName=if Run:IsStudio() then "CopyTheMove_Profile_v4_Studio" else "CopyTheMove_Profile_v4"
local function fresh()
 return {balance=0,xp=0,day=0,lastDay=-1,trails={},emotes={},equipped="",receipts={},tutorial=false,cloudDay=-1}
end
-- Older or partly damaged records gain missing fields. Existing values are never replaced.
local function repair(data)
 for key,value in fresh() do
  if type(data[key])~=type(value) then data[key]=value end
 end
 if data.balance~=data.balance or data.balance<0 then data.balance=0 end
 return data
end
local function sync(p,data)
 p:SetAttribute("Coins",data.balance)
 p:SetAttribute("XP",data.xp)
 p:SetAttribute("ClaimDay",data.day)
 p:SetAttribute("ClaimDate",data.lastDay)
 for name in data.trails do p:SetAttribute("Owns"..name,true) end
 for name in data.emotes do p:SetAttribute("Owns"..name,true) end
 p:SetAttribute("EquippedTrail",data.equipped~="" and data.equipped or nil)
 p:SetAttribute("TutorialDone",data.tutorial==true)
 p:SetAttribute("Profile",if memory then "Studio" else "Ready")
end
-- One atomic update for the wallet, inventory and claim receipt. No local clock or client amounts.
local function process(data,action,key,today,amount,xp)
 if action=="Claim" then
  if data.lastDay>=today then return "Already claimed" end
  data.day=data.day%7+1
  data.lastDay=today
  local prize=config.Rewards[data.day]
  if prize.trail then data.trails[prize.trail]=true end
  if prize.emote then data.emotes[prize.emote]=true end
  data.balance+=prize.coins or 0
  data.xp+=prize.xp or 0
  return "Claimed"
 elseif action=="Shop" then
  if not data.trails[key] then
   if key=="Aurora" then return "Unlock on day 4" end
   if data.balance<100 then return "Earn 100 coins first" end
   data.balance-=100
   data.trails[key]=true
  end
  data.equipped=if amount==0 or (amount==nil and data.equipped==key) then "" else key
  return if data.equipped=="" then "Unequipped" else "Equipped"
 elseif action=="Award" then
  if table.find(data.receipts,key) then return "Paid" end
  table.insert(data.receipts,key)
  if #data.receipts>64 then table.remove(data.receipts,1) end
  if amount==nil then
   -- Cloud Run: full reward once per UTC day, so rounds stay the main way to earn.
   local run=config.CloudRun
   local first=data.cloudDay<today
   data.cloudDay=math.max(data.cloudDay,today)
   amount,xp=if first then run.Coins else run.RepeatCoins,if first then run.XP else run.RepeatXP
  end
  data.balance+=math.max(0,amount)
  data.xp+=math.max(0,xp)
 elseif action=="Tutorial" then
  data.tutorial=true
 end
 return "OK"
end
local session=game:GetService("HttpService"):GenerateGUID(false)
local function enqueue(p: Player,action: string,key: string?,amount: number?,xp: number?)
 local a=accounts[p]
 if not a then return end
 table.insert(a.jobs,{action,key,amount,xp})
 if a.busy then return end
 a.busy=true
 active+=1
 task.spawn(function()
  while #a.jobs>0 do
   local job=table.remove(a.jobs,1)
   local result
   local today=math.floor(os.time()/86400)
   local function apply(data)
    data=if type(data)=="table" then repair(data) else fresh()
    result=process(data,job[1],job[2],today,job[3],job[4])
    return data
   end
   local ok,data
   for attempt=1,3 do
    ok,data=pcall(function()
     if memory then return apply(a.data) end
     store=store or game:GetService("DataStoreService"):GetDataStore(storeName)
     return store:UpdateAsync("player_"..p.UserId,apply)
    end)
    if ok then break end
    if attempt<3 then task.wait(attempt*2) end
   end
   if ok then
    a.data=data
    if p.Parent==Players then sync(p,data) end
   else
    warn("Profile transaction unavailable",job[1],data)
    if p.Parent==Players then p:SetAttribute("Profile","Unavailable") end
    -- Earned rewards are submitted again: receipts stop one from paying twice, even if an attempt that
    -- reported an error was in fact saved. Anything else only needs the profile to be read again.
    if job[1]=="Award" or job[1]=="Tutorial" then table.insert(a.owed,job) end
    if not a.retry then
     a.retry=true
     task.delay(30,function()
      a.retry=false
      if accounts[p]~=a then return end
      local owed=a.owed
      a.owed={}
      if #owed==0 then enqueue(p,"Open") end
      for _,late in owed do enqueue(p,table.unpack(late,1,4)) end
     end)
    end
   end
   if p.Parent==Players and job[1]=="Award" and string.sub(job[2],#session+1,#session+5)=="Round" then
    p:SetAttribute("RoundReceipt",if ok then job[2] else "Failed")
   end
   if p.Parent==Players and (job[1]=="Claim" or job[1]=="Shop" or job[1]=="Award" and not ok) then
    root.TrailShop:FireClient(p,if ok then result else "Save unavailable")
   end
  end
  a.busy=false
  active-=1
 end)
end
local function open(p)
 if accounts[p] then return end
 accounts[p]={jobs={},last={},time=-10,owed={},retry=false,shopped=0,shopWindow=0}
 p:SetAttribute("Profile","Loading")
 enqueue(p,"Open")
end
function Coins.start()
 local remote=Instance.new("RemoteEvent")
 remote.Name="TrailShop"
 remote.OnServerEvent:Connect(function(p,key)
  local a=accounts[p]
  if not a or not p:GetAttribute("InCopyChaosLobby") or p:GetAttribute("Queued") then return end
  if os.clock()-a.time<.65 or a.busy then
   if os.clock()-(a.notice or -10)>.6 then remote:FireClient(p,"Please try again shortly") a.notice=os.clock() end
   return
  end
  a.time=os.clock()
  if key=="Claim" then
   if a.data and a.data.lastDay>=math.floor(os.time()/86400) then remote:FireClient(p,"Already claimed") return end
   enqueue(p,"Claim")
  elseif type(key)=="string" and table.find({"Lagoon","Sunset","Orchid","Aurora"},key) then
   -- Refuse what cannot succeed without spending a DataStore request on it.
   local data=a.data
   if data and not data.trails[key] then
    if key=="Aurora" then remote:FireClient(p,"Unlock on day 4") return end
    if data.balance<100 then remote:FireClient(p,"Earn 100 coins first") return end
   end
   if os.clock()-a.shopWindow>60 then a.shopWindow,a.shopped=os.clock(),0 end
   a.shopped+=1
   if a.shopped>12 then remote:FireClient(p,"Please try again in a minute") return end
   enqueue(p,"Shop",key,if a.data and a.data.equipped==key then 0 else 1)
  end
 end)
 remote.Parent=root
 Players.PlayerAdded:Connect(open)
 Players.PlayerRemoving:Connect(function(p)
  local a=accounts[p]
  if a then
   -- Last chance to save rewards that were waiting for a retry. The job outlives the player.
   local owed=a.owed
   a.owed={}
   for _,late in owed do enqueue(p,table.unpack(late,1,4)) end
  end
  accounts[p]=nil
 end)
 for _,p in Players:GetPlayers() do open(p) end
 game:BindToClose(function()
  local limit=os.clock()+25
  while active>0 and os.clock()<limit do task.wait(.15) end
 end)
end
function Coins.award(p,kind,receipt,amount,xp)
 local a=accounts[p]
 if not a or p.Parent~=Players or receipt%1~=0 or receipt<=(a.last[kind] or 0) then return false end
 if kind=="Parkour" then amount,xp=nil,nil elseif kind~="Round" and kind~="CoinRing" then return false end
 a.last[kind]=receipt
 local ticket=session..kind..receipt
 if kind=="Round" then p:SetAttribute("RoundReceipt","Pending") end
 enqueue(p,"Award",ticket,amount,xp)
 return ticket
end
function Coins.completeTutorial(p)
 local a=accounts[p]
 if not a or p:GetAttribute("TutorialDone") then return end
 p:SetAttribute("TutorialDone",true)
 enqueue(p,"Tutorial")
end
if Run:IsStudio() then Coins.repairProfile=repair Coins.inspectTransaction=process Coins.sampleProfile=fresh end
return Coins
