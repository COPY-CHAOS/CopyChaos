--!strict
local me=game.Players.LocalPlayer
local gui=me:WaitForChild("PlayerGui")
local U=require(script.Parent.Style)
local restore=Instance.new("ScreenGui")
restore.Name="RestoreUI"
restore.DisplayOrder=80
restore.ResetOnSpawn=false
restore.Enabled=false
restore.Parent=gui
local toggle=U.button(restore,"ShowUI","Show UI",0,0,119,42,U.blue,function() me:SetAttribute("HideUI",false) end)
toggle.AnchorPoint=Vector2.new(.5,0)
toggle.Position=UDim2.new(.5,0,0,8)
local saved={}
local function screen(s)
 if not s:IsA("ScreenGui") or s==restore or s.Name=="TouchGui" or s.Name=="Freecam" then return end
 if s.Name=="CopyChaosHUD" then
  s.Enabled=not restore.Enabled and not me:GetAttribute("InCopyChaosLobby")
   and not me:GetAttribute("Eliminated") and not me:GetAttribute("MenuOpen")
 elseif restore.Enabled then
  if saved[s]==nil then saved[s]=s.Enabled end
  s.Enabled=false
 elseif saved[s]~=nil then
  s.Enabled=saved[s]
  saved[s]=nil
 end
end
local world={}
local function suppress(v)
 if not restore.Enabled or world[v] or not (v:IsA("BillboardGui") or v:IsA("SurfaceGui") or v:IsA("ProximityPrompt")) then return end
 local record={enabled=v.Enabled}
 world[v]=record
 record.conn=v:GetPropertyChangedSignal("Enabled"):Connect(function()
  if v.Enabled then record.enabled=true v.Enabled=false end
 end)
 v.Enabled=false
end
local function update()
 restore.Enabled=me:GetAttribute("HideUI")==true
 if restore.Enabled then
  for _,v in workspace:GetDescendants() do suppress(v) end
 else
  for v,r in world do
   r.conn:Disconnect()
   if v.Parent then v.Enabled=r.enabled end
  end
  table.clear(world)
 end
 for _,s in gui:GetChildren() do screen(s) end
end
workspace.DescendantAdded:Connect(suppress)
gui.ChildAdded:Connect(screen)
me:GetAttributeChangedSignal("HideUI"):Connect(update)
for _,k in {"InCopyChaosLobby","MenuOpen","Eliminated"} do
 me:GetAttributeChangedSignal(k):Connect(function()
  local s=gui:FindFirstChild("CopyChaosHUD")
  if s then screen(s) end
 end)
end
update()
local links=workspace:WaitForChild("CopyChaosConnections")
local function effects()
 local copy=me:GetAttribute("CopyFX")~=false
 local sel=workspace:FindFirstChild("CopyChaosSelection")
 if sel then
  sel.FillTransparency=if copy then .68 else 1
  sel.OutlineTransparency=if copy then 0 else 1
 end
 for _,beam in links:GetChildren() do
  if beam:IsA("Beam") then
   beam.Enabled=copy and (beam.Name=="CopyLine_"..me.UserId or me:GetAttribute("OtherFX")~=false)
  end
 end
end
links.ChildAdded:Connect(effects)
me:GetAttributeChangedSignal("CopyFX"):Connect(effects)
me:GetAttributeChangedSignal("OtherFX"):Connect(effects)
effects()
