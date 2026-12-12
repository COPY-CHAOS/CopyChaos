--!strict
local me=game.Players.LocalPlayer
local input=game:GetService("UserInputService")
local U=require(script.Parent.Style)
local rgb=Color3.fromRGB
local function set(key,val) me:SetAttribute(key,val) end
return function(gui,close)
 local panel=U.panel(gui,"Settings","Settings",580,462,close)
 U.icon(panel,"Settings",163,-20,44)
 for _,side in {-1,1} do
  for j=0,2 do
   local wing=U.box(panel,290+side*(159-j*4)-13,-19+j*15,26-j*3,12,U.cyan,5)
   wing.Rotation=-side*15
   U.shade(wing)
  end
 end
 local function symbol(r,i)
  local function mark(x,y,w,h,c,a)
   local v=U.box(r,x,y,w,h,c,math.min(w,h)/2)
   v.Rotation=a or 0
   return v
  end
  local white=Color3.new(1,1,1)
  if i==1 then
   for j=0,1 do
    mark(12+14*j,21-4*j,12,9,white,-20)
    mark(20+14*j,10-4*j,4,16,white)
   end
   mark(20,7,18,5,white,-14)
  elseif i==2 then
   mark(12,16,11,13,white)
   mark(20,11,7,23,white)
   for k=-1,1 do mark(30,21+k*8,10,3,U.cyan,-k*32) end
  elseif i==3 or i==8 then
   for _,v in {{23,22,20},{38,13,10},{36,32,8}} do
    local x,y,s=table.unpack(v)
    local c=if i==3 then U.gold else U.cyan
    mark(x-s/2,y-2,s,4,c)
    mark(x-2,y-s/2,4,s,c)
    mark(x-3,y-3,6,6,white,45)
   end
  elseif i==4 then
   for j=-1,1 do
    local x=28+j*11
    local c=if j==0 then white else U.cyan
    mark(x-5,10+math.abs(j)*4,10,10,c)
    mark(x-6,21+math.abs(j)*3,12,12,c)
   end
  elseif i==5 then
   for j=0,2 do mark(11+j*3,14+j*7,22,3,rgb(193,134,255),-34) end
   mark(29,10,14,14,white)
   mark(31,12,10,10,rgb(191,104,255))
  elseif i==6 then
   local display=U.box(r,14,10,29,21,U.blue,3)
   U.stroke(display,white,2)
   mark(27,32,3,5,white)
   mark(20,36,17,2,white)
  else U.icon(r,"Clouds",12,5,34) end
 end
 local rows={{"Music","MusicVolume","Music"},{"SFX","SFXVolume","SFX"},{"Copy Effects","CopyFX","Play"},{"Other Players Effects","OtherFX","Cup"},{"Player Trails","Trails","Clouds"},{"Hide UI","HideUI","Guide"},{"Map Detail","Detail","Clouds"},{"Visual Effects","Visual","Daily"}}
 local dragging
 local function slide(point)
  if not dragging then return end
  local f=dragging.bar
  local val=math.clamp((point.X-f.AbsolutePosition.X)/f.AbsoluteSize.X,0,1)
  set(dragging.key,math.round(val*100)/100)
 end
 input.InputChanged:Connect(function(i)
  if dragging and (i==dragging.touch or (not dragging.touch and i.UserInputType==Enum.UserInputType.MouseMovement)) then slide(i.Position) end
 end)
 input.InputEnded:Connect(function(i)
  if dragging and (i==dragging.touch or i.UserInputType==Enum.UserInputType.MouseButton1) then dragging=nil end
 end)
 for i,row in rows do
  local title,key=table.unpack(row)
  local r=U.box(panel,20,45+(i-1)*51,540,45,rgb(11,26,72),20)
  U.stroke(r,rgb(45,79,159),1.5)
  r.Name="Row"..key
  symbol(r,i)
  U.label(r,title,57,0,293,45,21).TextXAlignment=Enum.TextXAlignment.Left
  if i<3 then
   local bar=U.box(r,215,16,233,13,rgb(46,62,114))
   U.stroke(bar,U.ink,2)
   local fill=U.box(bar,0,0,233,13,U.cyan)
   local dot=U.box(bar,0,0,24,24,rgb(255,255,255))
   dot.AnchorPoint=Vector2.new(.5,.5)
   local value=U.label(r,"",460,0,74,45,19)
   local hit=U.button(r,key,"",203,0,257,45,nil,function() end)
   hit.InputBegan:Connect(function(a)
    if a.UserInputType==Enum.UserInputType.MouseButton1 or a.UserInputType==Enum.UserInputType.Touch then
     dragging={key=key,bar=bar,touch=if a.UserInputType==Enum.UserInputType.Touch then a else nil}
     slide(a.Position)
    end
   end)
   local function refresh()
    local v=me:GetAttribute(key) or .5
    value.Text=math.round(v*100).."%"
    fill.Size=UDim2.fromScale(v,1)
    dot.Position=UDim2.fromScale(v,.5)
   end
   me:GetAttributeChangedSignal(key):Connect(refresh)
   refresh()
  else
   local modes={"Auto","High","Low"}
   local b=U.button(r,key,"",402,5,126,35,U.blue,function()
    local v=me:GetAttribute(key)
    if i>=7 then set(key,modes[(table.find(modes,v) or 1)%3+1])
    elseif key=="HideUI" then close() set(key,true)
    else set(key,not v) end
   end)
   local text=U.label(b,"",0,0,126,35,19)
   local knob=U.box(b,0,4,27,27,Color3.new(1,1,1),15)
   local function refresh()
    local v=me:GetAttribute(key)
    knob.Visible=i<7
    if i>=7 then
     text.Text=v.."   >"
     if key=="Visual" then set("ReducedFX",v=="Low" or (v=="Auto" and input.TouchEnabled)) end
    else
     text.Text=if v then "ON" else "OFF"
     text.Position=UDim2.fromOffset(if v then -14 else 14,0)
     U.tween(b,{BackgroundColor3=if v then U.green else U.red})
     U.tween(knob,{Position=UDim2.fromOffset(if v then 95 else 4,4)})
    end
   end
   me:GetAttributeChangedSignal(key):Connect(refresh)
   refresh()
  end
 end
 return panel
end
