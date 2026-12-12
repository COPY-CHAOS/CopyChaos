--!strict
local UI={}
local rgb=Color3.fromRGB
local off=UDim2.fromOffset
UI.ink=rgb(7,15,50)
UI.cyan=rgb(48,226,255)
UI.gold=rgb(255,198,41)
UI.blue=rgb(22,72,175)
UI.red=rgb(241,43,64)
UI.green=rgb(23,204,84)
UI.art={Guide="89449103754912",Clouds="73884669830228",Play="113827104999301",Shop="102981098040849",Settings="112392166590033",Coin="111131940743561",Daily="133410477684425",Cup="130740367008336",Music="170813352",SFX="6824924955"}
function UI.tween(o,props,d)
 if game.Players.LocalPlayer:GetAttribute("ReducedFX") then for k,v in props do o[k]=v end return end
 game:GetService("TweenService"):Create(o,TweenInfo.new(d or .17,Enum.EasingStyle.Quad),props):Play()
end
function UI.stroke(o,c,n)
 local u=Instance.new("UIStroke",o)
 u.Color=c u.Thickness=n u.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
 return u
end
function UI.shade(o)
 local g=Instance.new("UIGradient",o)
 g.Color=ColorSequence.new({ColorSequenceKeypoint.new(0,rgb(255,255,255)),ColorSequenceKeypoint.new(.49,rgb(222,242,255)),ColorSequenceKeypoint.new(.51,rgb(198,217,250)),ColorSequenceKeypoint.new(1,rgb(158,185,230))})
 g.Rotation=90
end
function UI.box(p,x,y,w,h,c,r)
 local f=Instance.new("Frame")
 f.Position=off(x,y) f.Size=off(w,h) f.BorderSizePixel=0
 f.BackgroundColor3=c or UI.ink
 if not c then f.BackgroundTransparency=1 end
 Instance.new("UICorner",f).CornerRadius=UDim.new(0,r or 12)
 f.Parent=p
 return f
end
function UI.label(p,text,x,y,w,h,size,c)
 local t=Instance.new("TextLabel")
 t.BackgroundTransparency=1 t.Size=off(w,h) t.Position=off(x,y)
 t.Font=Enum.Font.FredokaOne t.TextColor3=c or Color3.new(1,1,1)
 t.TextSize=size t.Text=text t.TextWrapped=true
 local edge=Instance.new("UIStroke",t) edge.Thickness=math.clamp(size*.095,1,3) edge.Color=UI.ink
 t.Parent=p
 return t
end
function UI.button(p,name,text,x,y,w,h,c,fn)
 local b=Instance.new("TextButton")
 b.Name=name b.Text="" b.Position=off(x,y) b.Size=off(w,h)
 b.BackgroundColor3=c or UI.ink b.AutoButtonColor=false b.BorderSizePixel=0
 Instance.new("UICorner",b).CornerRadius=UDim.new(0,math.min(13,h/2))
 if c then UI.stroke(b,UI.ink,3) UI.shade(b) else b.BackgroundTransparency=1 end
 b.Parent=p
 if text~="" then UI.label(b,text,0,0,w,h,math.min(23,h*.57)).Name="Caption" end
 b.Activated:Connect(fn)
 return b
end
function UI.icon(p,key,x,y,size)
 local frame=UI.box(p,x,y,size,size)
 frame.ClipsDescendants=true
 local im=Instance.new("ImageLabel",frame)
 im.Name=key im.BackgroundTransparency=1 im.ScaleType=Enum.ScaleType.Fit
 im.Image="rbxassetid://"..UI.art[key]
 im.Size=UDim2.fromScale(1,1)
 if key=="Settings" then im.Size=UDim2.fromScale(1.24,1.24) im.Position=UDim2.fromScale(-.12,0) end
 return im
end
function UI.adapt(gui,f,w,h)
 local s=Instance.new("UIScale",f)
 local function resize()
  local v=gui.AbsoluteSize
  s.Scale=math.max(.25,math.min(1.12,(v.X-24)/w,(v.Y-22)/h))
 end
 gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
 return s
end
function UI.panel(gui,name,title,w,h,close)
 local f=UI.box(gui,0,0,w,h,rgb(15,30,87),24)
 f.Name=name f.AnchorPoint=Vector2.new(.5,.5) f.Position=UDim2.new(.5,0,.5,10)
 UI.stroke(f,UI.ink,7) UI.stroke(f,UI.cyan,3)
 local badge=UI.box(f,w/2-137,-27,274,58,rgb(21,171,255),16)
 UI.shade(badge) UI.stroke(badge,UI.ink,4) UI.stroke(badge,UI.cyan,2)
 UI.label(badge,title,4,0,266,58,32)
 UI.button(f,"Close","x",w-46,-12,52,48,UI.red,close)
 UI.adapt(gui,f,w+12,h+62)
 f.Visible=false
 return f
end
return UI
