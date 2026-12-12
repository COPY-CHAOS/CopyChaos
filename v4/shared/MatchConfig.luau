--!strict
return table.freeze({
 Minimum=2, StudioMinimum=1, StudioPractice=true, Capacity=12, Countdown=30, Duration=180,
 Maps={"Arena","NeonCity","SkyIslands"},
 Names={Arena="Classic Arena",NeonCity="Neon City",SkyIslands="Sky Islands"},
 Rewards={
  {label="100 coins",coins=100},
  {label="150 XP",xp=150},
  {label="Wave",emote="Wave",xp=25},
  {label="Aurora trail",trail="Aurora",coins=50},
  {label="300 coins",coins=300},
  {label="Cheer",emote="Cheer",xp=100},
  {label="500 coins + 500 XP",coins=500,xp=500},
 },
})
