--!strict
-- Small layered postcards keep the ballot independent of map streaming.
local U=require(script.Parent.Style)
local function paint(parent,index)
 local hex=Color3.fromHex
 local scene=U.box(parent,4,4,195,106,hex(({"39bff6","21184e","65caff"})[index]),8)
 scene.Name="Preview"
 scene.ClipsDescendants=true
 local sky=Instance.new("UIGradient",scene)
 sky.Rotation=90
 sky.Color=ColorSequence.new(Color3.new(1,1,1),hex(if index==2 then "ef60ff" else "a3d2ff"))
 local function shape(x,y,w,h,c,r,a)
  local piece=U.box(scene,x-w/2,y-h/2,w,h,hex(c),r or 0)
  piece.Rotation=a or 0
  return piece
 end
 local function sun(x,y,size)
  shape(x,y,size*1.46,size*1.46,"fff794",80).BackgroundTransparency=.74
  shape(x,y,size,size,"fff5a6",80)
 end
 local function puff(x,y,s)
  shape(x,y,42*s,10*s,"ffffff",20)
  shape(x-4*s,y-5*s,18*s,18*s,"ffffff",20)
  shape(x+7*s,y-3*s,15*s,12*s,"ffffff",20)
 end
 if index==2 then
  sun(99,31,33)
  for i=0,12 do
   local x=i*16+2
   local h=if math.abs(x-99)<20 then 11 else 20+(i*17)%33
   shape(x,57-h/2,14,h,"101336")
   shape(x,57-h/2,2,h,if i%2==1 then "6cefff" else "ff61e1")
  end
  shape(98,87,196,69,"182452")
  for _,s in {-1,1} do
   for i=0,3 do
    shape(98+s*56,46+i*7,109,3,if i%2==0 then "22ffff" else "ff4fb0",1,-s*9)
   end
   for i=0,2 do shape(98+s*(23+i*35),88,1,45,"5262bd",0,-s*(12+i*12)) end
   local x=98+56*s
   local color=if s==1 then "ff47bb" else "38eaff"
   shape(x,77,29,29,"212342",2).Rotation=s*4
   for _,dir in {-1,1} do
    shape(x,77,31,3,color,1,dir*44)
    shape(x+dir*14,77,2,28,color)
    shape(x,77+dir*14,30,2,color)
   end
  end
  shape(98,89,64,13,"22e7ff",90)
  shape(98,89,54,8,"201651",90)
 elseif index==3 then
  sun(158,22,22)
  puff(33,24,.95)
  puff(163,78,1.2)
  puff(43,92,1.8)
  shape(87,59,86,6,"734733",2,-13)
  for j=0,10 do shape(51+7*j,67-j*1.6,4,9,"e5a360",1,-13) end
  for _,a in {{40,65,59},{137,44,77}} do
   local x,y,w=table.unpack(a)
   for i=1,4 do shape(x,y+i*6,w*(1-i*.19),10,if i%2==1 then "545470" else "353957",3,7*i-12) end
   shape(x,y,w,11,"3f9c38",5)
   shape(x,y-4,w,8,"a8e442",5)
   shape(x-15,y-18,5,23,"924b31")
   shape(x-15,y-26,17,18,"339449",3,-6)
   shape(x-12,y-31,14,10,"88cd4a",2)
  end
  shape(144,24,13,32,"fff4df")
  shape(144,26,13,8,"e63746")
  shape(144,10,19,5,"bb2739",2)
  shape(144,15,9,6,"ffcb35")
  shape(152,74,10,66,"37e0f9",2)
  shape(150,74,3,66,"cdfaff",2)
  puff(152,101,.7)
 else
  sun(146,22,23)
  puff(25,28,.9)
  puff(95,20,.72)
  shape(98,78,196,63,"00a2db")
  for i=0,4 do
   local x=i*43+7
   local y=40+i%3*6
   shape(x,y+5,34,14,"52668b",1,7-i*4)
   shape(x,y-3,34,5,"46b756",1,7-i*4)
  end
  shape(98,87,162,52,"168951",2)
  for i=0,7 do shape(98,65+i*6,162,1,"26a764") end
  for i=-4,4 do shape(98+i*17,86,1,52,"25ae6c",0,-i*5) end
  shape(98,81,164,3,"ffffff",0,-5)
  shape(98,93,23,6,"155044",8).BackgroundTransparency=.26
  for _,s in {-1,1} do
   shape(98+s*4,87,7,12,"9ade45")
   shape(98+s*11,75,6,16,"ffbe22",2,s*-25)
  end
  shape(98,75,16,15,"2473e4")
  shape(98,62,14,13,"ffcd2e",4)
 end
end
return paint
