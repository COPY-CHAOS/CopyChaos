--!strict
-- Authored relative to the playing surface. Only marked pieces participate in physics.
local Worlds = {}
local V,CF,A=Vector3.new,CFrame.new,CFrame.Angles
local pi=math.pi
local function model(parent:Instance?,name:string)
 local o=Instance.new("Model")
 o.Name=name
 o.Parent=parent
 return o
end
local function part(parent:Instance,name:string,size:Vector3,cf:CFrame,color:string,mat:Enum.Material?,solid:boolean?,shape:Enum.PartType?)
 local p=Instance.new("Part")
 p.Name=name
 p.Anchored=true
 p.Size=size
 p.CFrame=cf
 p.Color=Color3.fromHex(color)
 p.Material=mat or Enum.Material.SmoothPlastic
 p.CanCollide=solid==true
 p.CanQuery=p.CanCollide
 p.CanTouch=false
 p.CastShadow=p.Material~=Enum.Material.Neon and size.Magnitude>5
 p.Shape=shape or Enum.PartType.Block
 p.Parent=parent
 return p
end
local glow,steel,rock,grass,wood=Enum.Material.Neon,Enum.Material.Metal,Enum.Material.Slate,Enum.Material.Grass,Enum.Material.WoodPlanks
local function disc(m:Instance,n:string,cf:CFrame,r:number,h:number,c:string,mat:Enum.Material?,solid:boolean?)
 return part(m,n,V(h,r*2,r*2),cf*A(0,0,pi/2),c,mat,solid,Enum.PartType.Cylinder)
end
local function sign(m:Instance,cf:CFrame,word:string,c:string,w:number)
 local p=part(m,"Sign",V(w,4,.4),cf,"141537",steel)
 local g=Instance.new("SurfaceGui",p)
 g.Face=Enum.NormalId.Back
 g.LightInfluence=0
 g.CanvasSize=Vector2.new(900,150)
 local t=Instance.new("TextLabel",g)
 t.Size=UDim2.fromScale(1,1)
 t.Text=word
 t.TextScaled=true
 t.BackgroundTransparency=1
 t.Font=Enum.Font.FredokaOne
 t.TextColor3=Color3.fromHex(c)
 t.TextStrokeTransparency=.25
end
local function venue(id:string)
 local m=model(nil,id)
 local p=part(m,"Platform",V(132,5,116),CF(0,-2.5,0),if id=="NeonCity" then "273051" else "73b843",if id=="NeonCity" then steel else grass,true)
 m.PrimaryPart=p
 Instance.new("Folder",m).Name="Hazards"
 local pads=Instance.new("Folder",m)
 pads.Name="SpawnPoints"
 for i=1,12 do
  local pad=Instance.new("SpawnLocation")
  pad.Name=string.format("Spawn%02d",i)
  pad.Anchored=true
  pad.Size=V(4,.1,4)
  pad.CFrame=CF(({8,-8,23,-23})[(i-1)%4+1],.08,({0,16,-16})[math.ceil(i/4)])
  pad.Neutral=true
  pad.Enabled=true
  pad.Duration=0
  pad.Transparency=1
  pad.CanCollide=false
  pad.CanTouch=false
  pad.Parent=pads
 end
 return m,model(m,"Scenery")
end
local function prop(d:Model,n:string,cf:CFrame,size:number): Model?
 local lobby=workspace:FindFirstChild("Lobby")
 local art=lobby and lobby:FindFirstChild("HarborArt")
 local original=art and art:FindFirstChild(n)
 if not original or not original:IsA("Model") then return nil end
 local c=original:Clone()
 c:ScaleTo(c:GetScale()*size)
 c:PivotTo(cf)
 for _,v in c:GetDescendants() do
  if v:IsA("BasePart") then
   v.Anchored=true
   v.CanCollide=false
   v.CanTouch=false
   v.CanQuery=false
  end
 end
 c.Parent=d
 return c
end
local function stadium()
 local m,d=venue("NeonCity")
 local cyan,pink="32daf9","ff42cd"
 local fans={"ff627b","42f6d1","fac330","8e5aff","fc50f1","2985fb"}
 local rand=Random.new(44)
 for i=0,3 do
  local cf=A(0,pi*i/2,0)*CF(0,0,if i%2==0 then -58 else -66)
  local c=if i%2==0 then cyan else pink
  local span=if i%2==0 then 132 else 116
  part(m,"Barrier",V(span,5,2),cf*CF(0,2,-1),"1f2147",steel,true)
  part(m,"Track",V(span,.35,.36),cf*CF(0,4.5,.1),c,glow)
  for j=1,5 do
   part(d,"Grandstand",V(span,4,5),cf*CF(0,3+j*3,-j*4),"343967",steel)
   part(d,"Strip",V(span,.18,.28),cf*CF(0,4.9+j*3,-j*4+2.55),c,glow)
   for k=-18,18 do
    if k%9==0 then continue end
    local x=k*(span/38)
    local h=rand:NextNumber(1.3,2.6)
    local a=cf*CF(x,5+j*3+h/2,-j*4)*A(0,0,rand:NextNumber(-.18,.18))
    part(d,"Fan",V(1.55,h,1),a,fans[rand:NextInteger(1,#fans)])
    part(d,"Head",V(1.12,1.1,1.12),a*CF(0,h/2+.52,0),if k%3==0 then "ffce7c" else "f7ac65")
    if k%4==0 then part(d,"Lightstick",V(.3,2.8,.3),a*CF(1.05,1,0)*A(0,0,-.35),c,glow) end
   end
  end
  for j=-2,2 do
   local a=cf*CF(j*span*.235,13,-11)*A(.64,0,0)
   part(d,"Truss",V(2.4,31,3),a,"555e82",steel)
   part(d,"Rail",V(.38,31,.25),a*CF(0,0,1.55),c,glow)
   local tower=cf*CF(j*32,0,-68)
   local height=rand:NextInteger(45,92)
   part(d,"Spire",V(23,height,23),tower*CF(0,height/2,0),"1a2247",steel)
   for y=26,height,7 do part(d,"Floor",V(23.2,.3,23.2),tower*CF(0,y,0),c,glow) end
   disc(d,"Halo",tower*CF(0,height+1,0),10,.42,c,glow)
  end
  for _,s in {-1,1} do
   local palm=prop(d,"Quay palm",cf*CF(s*span*.42,24,-21),1.25)
   if palm then
    for _,v in palm:GetDescendants() do
     if v:IsA("MeshPart") then
      v.TextureID=""
      v.Material=Enum.Material.Neon
      v.Color=Color3.fromHex(if v.Size.Y>v.Size.X*2 then "6d3caa" else c)
      v.CastShadow=false
     end
    end
   end
   local screen=cf*CF(s*span*.235,23,-13)
   part(d,"Screen",V(15,9,1),screen,"0b143c",steel)
   for k=-1,1 do
    for _,t in {-1,1} do
     part(d,"Chevron",V(.53,4,.3),screen*CF(k*3,t*1.45,.6)*A(0,0,t*s*.7),c,glow)
    end
   end
  end
  part(d,"Roof",V(span,2,11),cf*CF(0,25,-21),"131735",steel)
  sign(d,cf*CF(0,24,-14),if i%2==0 then "COPY THE MOVE" else "NEON CITY",c,32)
  for _,side in {-1,1} do
   local a=cf*CF(side*38,0,0)
   part(m,"Deck",V(20,5,12),a*CF(0,2.5,7),"38446f",steel,true)
   part(m,"Ramp",V(16,.6,17),a*CF(0,2.3,21)*A(math.atan(5/16),0,0),"627294",Enum.Material.DiamondPlate,true)
   for _,s in {-1,1} do part(m,"Guide",V(.35,.12,17),a*CF(0,2.3,21)*A(math.atan(5/16),0,0)*CF(s*7.65,.34,0),c,glow) end
   local crate=cf*CF(side*24,3.5,23)
   part(m,"Cargo",V(8,7,8),crate,"323955",Enum.Material.DiamondPlate,true)
   for k=0,3 do
    local face=crate*A(0,k*pi/2,0)*CF(0,0,4.04)
    for _,s in {-1,1} do
     part(m,"Cross",V(8.2,.35,.12),face*A(0,0,s*.69),c,glow)
     part(m,"Frame",V(8,.32,.28),face*CF(0,s*3.38,0),"97a1c9",steel)
    end
   end
  end
 end
 for i=-5,5 do
  part(m,"Grid",V(.06,.025,115),CF(i*12,.015,0),"525580")
  if math.abs(i)<5 then part(m,"Grid",V(131,.025,.06),CF(0,.015,i*12),"525580") end
 end
 for i,r in {13,12.6,10,9.7} do disc(m,"Center",CF(0,.04+i*.018,0),r,.025,if i==1 then cyan elseif i==3 then pink else "222853",if i%2==1 then glow else steel) end
 return m
end
local function sky()
 local m,d=venue("SkyIslands")
 local function tree(x:number,y:number,z:number,h:number)
  local cf=CF(x,y,z)
  part(d,"Cedar",V(1.8,h,1.8),cf*CF(0,h/2,0),"804b36",wood)
  for k=-1,1 do part(d,"Leaves",V(h*.8,h*.66,h*.8),cf*CF(k*h*.39,h*(1.12-.22*math.abs(k)),k*1.3)*A(.04,k*.37,.13*k),({"43863e","90d746","60b644"})[k+2],grass) end
 end
 local function isle(x:number,y:number,z:number,r:number,solid:boolean)
  local a=CF(x,y,z)
  disc(if solid then m else d,"Meadow",a*CF(0,-1.5,0),r,3,"76c644",grass,solid)
  for j=0,3 do
   local radius=r*(1-j*.19)
   part(d,"Crag",V(radius*1.45,r*.48,radius*1.45),a*CF(0,-3-r*.19-j*r*.32,0)*A(.05,.55*j,.09),if j%2==0 then "57637d" else "404c67",rock)
  end
  for k=1,8 do
   part(d,"Spur",V(r*.39,r*.82,r*.4),a*A(0,k*pi/4,0)*CF(0,-r*.52,-r*.68)*A(-.32,.21,0),"62708a",rock)
  end
 end
 for i=-1,1 do for j=-1,1 do
  isle(43*i,-2,38*j,29,false)
 end end
 for i=0,3 do
  local rot=A(0,i*pi/2,0)
  local edge=if i%2==0 then 58 else 66
  local center=edge+58
  local pos=(rot*CF(0,0,-center)).Position
  isle(pos.X,0,pos.Z,25,true)
  local a=rot*CF(0,0,-edge)
  for j=0,17 do
   part(m,"Plank",V(13,.65,2.02),a*CF(0,-.31,-j*2),if j%2==1 then "92583d" else "b97a4d",wood,true)
   if j%4==0 then for _,s in {-1,1} do part(m,"Post",V(.65,3.2,.65),a*CF(s*6,1.5,-j*2),"684438",wood,true) end end
  end
  for _,s in {-1,1} do
   part(m,"Handrail",V(.42,.42,34),a*CF(s*6,2.9,-16),"dfa957",wood,true)
   local b=rot*CF(s*16,0,-center)
   tree(b.X,0,b.Z,11)
   local fall=a*CF(s*27,-28,0)
   for j=-1,1 do
    local water=part(d,"Waterfall",V(2.5,55,.72),fall*CF(2.5*j,0,-1),if j==0 then "8ae5ff" else "3bbee4",glow)
    water.Transparency=.32
   end
  end
  for _,s in {-1,1} do
   for j=0,5 do
    local t=(j-2.5)*.38
    part(d,"Brace",V(.9,1,6.9),a*CF(s*5,-12+10*math.cos(t),-16-17*math.sin(t))*A(-t*.58,0,0),"734632",wood)
   end
   for j=-1,1 do
    local rim=rot*CF(s*(12+j*3),0,-center+10+j*2)
    prop(d,"Rosemary",rim,.6)
    part(d,"Stone",V(3,3,3),rim*CF(1,.3,2)*A(j,.3,.6),"7c8891",rock)
   end
  end
  local arch=rot*CF(0,0,-center-8)
  if i==0 then
   for j=0,5 do disc(m,"Beacon tower",arch*CF(0,3+6*j,0),7.6-j*.6,6,if j%2==0 then "fff4d6" else "df453b",Enum.Material.Concrete,true) end
   disc(d,"Gallery",arch*CF(0,36.6,0),6.4,1.2,"293959",steel)
   disc(d,"Beacon",arch*CF(0,40,0),4.3,6,"ffdc74",glow)
   for k=1,8 do part(d,"Frame",V(.4,6,.4),arch*A(0,pi*k/4,0)*CF(0,40,-4.4),"313351") end
   for j=0,4 do disc(d,"Roof",arch*CF(0,43+j,0),6-j,1,"b23e3b") end
  else
   for _,s in {-1,1} do
    for j=0,3 do part(m,"Ruin",V(4,4,5),arch*CF(8*s,j*4+2,0)*A(0,j*.04,0),"b4b0a5",Enum.Material.Limestone,true) end
   end
   part(m,"Lintel",V(22,3,6),arch*CF(0,17,0),"dad5b7",Enum.Material.Limestone,true)
   part(d,"Moss",V(22.2,.8,6.2),arch*CF(0,18.8,0),"70ac36",grass)
  end
  local far=rot*CF(146,25,-138)
  isle(far.X,far.Y,far.Z,26,false)
  tree(far.X,far.Y,far.Z,14)
  local ship=rot*CF(84,45,-136)*A(0,.58,0)
  part(d,"Gondola",V(28,6,10),ship,"814931",wood,false,Enum.PartType.Ball)
  part(d,"Keel",V(22,1,9),ship*CF(0,2,0),"e3ac50",wood)
  part(d,"Airship",V(42,16,16),ship*CF(0,19,0),if i%2==0 then "ffb745" else "ff7464",Enum.Material.Fabric,false,Enum.PartType.Ball)
  for j=-1,1 do
   part(d,"Band",V(1.6,16.3,16.3),ship*CF(j*9,19,0),"fff1cb",Enum.Material.Fabric,false,Enum.PartType.Cylinder)
   for _,s in {-1,1} do part(d,"Rigging",V(.2,14,.2),ship*CF(j*9,8,s*4),"664c42") end
  end
 end
 for _,x in {-53,53} do for _,z in {-45,45} do
  tree(x,0,z,13)
  tree(x+7,0,z-5,8)
  for j=1,5 do part(d,"Boulder",V(4,3,5),CF(x-j*1.5,1,z+j)*A(j,j*.6,.2),"7b8792",rock) end
 end end
 for i=1,24 do
  local cf=A(0,i*math.pi/12,0)*CF(0,-46+math.sin(i)*9,-175)
  for j=-1,1 do part(d,"Mist",V(86,24-math.abs(j)*9,68),cf*CF(j*30,-j*j*3,0),"f9fbff",nil,false,Enum.PartType.Ball) end
 end
 return m
end
local function harbor()
 local lobby=workspace:FindFirstChild("Lobby")
 if not lobby or lobby:FindFirstChild("PromenadeV4") then return end
 local d=model(lobby,"PromenadeV4")
 local function decorate(n:string,cf:CFrame,size:number)
  prop(d,n,cf,size)
 end
 -- A lower public quay on the east face, with two approaches back to the square.
 part(d,"Marina",V(42,5,80),CF(166,31.5,-196),"b59a85",wood,true)
 for _,z in {-225,-170} do
  part(d,"Jetty",V(36,2,12),CF(204,33,z),"a37151",wood,true)
  for j=0,4 do for _,s in {-1,1} do
   disc(d,"Pile",CF(189+j*8,30,z+s*5.7),.65,12,"71432d",wood,true)
   disc(d,"Binding",CF(189+j*8,35,z+s*5.7),.7,.6,"ffdc93")
  end end
 end
 for j=0,2 do
  local a=CF(176,34,-220+j*22)*A(0,-pi/2,0)
  local c=({"ea6048","178aac","cb4070"})[j+1]
  part(d,"Kiosk",V(16,9,9),a*CF(0,4.5,0),c,Enum.Material.Brick,true)
  part(d,"Window",V(14,5,.35),a*CF(0,5,4.55),"243553")
  part(d,"Counter",V(15,.55,3),a*CF(0,2.9,5),"ffda96",wood,true)
  part(d,"Fascia",V(17,1.3,10),a*CF(0,9,0),"fff3d3",wood)
  part(d,"Cornice",V(17.6,.5,10.5),a*CF(0,9.8,0),c,wood)
  for _,s in {-1,1} do
   part(d,"Pilaster",V(.7,9,.6),a*CF(s*7.4,4.5,4.6),"ffebc8",wood)
   decorate("Harbor lantern",a*CF(s*7,0,7),.59)
  end
  decorate("Striped shop canopy",a*CF(0,8,5)*A(0,pi/2,0),.83)
  sign(d,a*CF(0,11,3),({"SUNSET CAFE","MARINA","BLOOM"})[j+1],"ffe6a8",15)
  for i=-1,1 do decorate(if j==2 then "Rosemary" else "Victory bronze",a*CF(i*4,3.2,5),.55) end
 end
 for _,z in {-227,-203,-183,-163} do
  decorate("Quay palm",CF(184,34,z),1.05)
  decorate("Harbor lantern",CF(149,34,z),.86)
 end
 for _,x in {50,90} do
  for _,z in {-207,-184} do
   local a=CF(x,34.15,z)
   disc(d,"Garden rim",a*CF(0,.45,0),3.8,.85,"ebdabb",Enum.Material.Marble,true)
   disc(d,"Garden",a*CF(0,.9,0),3.5,.25,"6db443",grass)
   decorate("Seaside laurel",a*CF(0,1,0),.7)
   for j=1,6 do decorate("Rosemary",a*A(0,j*pi/3,0)*CF(0,1,2.55),.54) end
  end
 end
 for j=0,2 do
  decorate("Teak bench",CF(154,34,-213+j*19)*A(0,math.rad(132),0),.95)
  decorate("Cafe table",CF(160,34,-213+j*19),.9)
 end
 for j=0,12 do
  part(d,"Paving",V(6,.06,2.4),CF(87,34.18,-182-3.6*j),"dfcec1",Enum.Material.Concrete)
 end
end
function Worlds.build()
 local folder=game.ServerStorage:WaitForChild("CopyChaosArenaTemplates")
 if folder:FindFirstChild("NeonCity") then return end
 harbor()
 stadium().Parent=folder
 sky().Parent=folder
end
return Worlds
