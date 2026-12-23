-- One arena per session: hazards really open, close and move; a player really falls; the round really ends.
local T = require(script.Parent.TestLibrary)
T.run(function()
	local players = T.players(2)
	local one, two = players[1], players[2]
	local match = T.match()
	local Match = require(game.ServerScriptService.CopyChaos.MatchService)
	local ray = RaycastParams.new()
	ray.RespectCanCollide = true
	for _, map in { game:GetService("StudioTestService"):GetTestArgs().map } do
		local function check(name, ok, detail) return T.check(map .. ": " .. name, ok, detail) end
		if not check("round starts on the voted map", T.launch(players, map) and match:GetAttribute("Map") == map, match:GetAttribute("Phase")) then continue end
		local round = Match.inspect()
		local arena = round.arena.Model
		task.wait(0.6)
		check("players stand on separate pads", (T.root(one).Position - T.root(two).Position).Magnitude > 5)
		local lift = T.root(one):FindFirstChild("SkyLift")
		check("low gravity only on Sky Islands", (lift ~= nil) == (map == "SkyIslands"))
		T.phase("Active", 8)
		local platform = arena.Hazards.MovingPlatform01.Platform
		local rotor = arena.Hazards.RotatingObstacle01.Rotor
		local tiles = arena.Hazards.DisappearingTiles:GetChildren()
		local platformStart, rotorStart = platform.Position, rotor.CFrame.LookVector
		local platformTravel, platformDrift, rotorTurned, tileGone, tileBack = 0, 0, false, nil, false
		local falling, openSolid, openSeen, restored, opened = nil, 0, 0, false, {}
		-- Keep both players safe on the floor's middle cell while watching.
		local cells = arena.HazardFloorSegments:GetChildren()
		local began = os.clock()
		while os.clock() - began < 10 do
			platformTravel = math.max(platformTravel, (platform.Position - platformStart).Magnitude)
			platformDrift = math.max(platformDrift, math.abs(platform.Position.Y - platformStart.Y))
			if rotor.CFrame.LookVector:Dot(rotorStart) < 0 then rotorTurned = true end
			for _, tile in tiles do
				if not tile.CanCollide then tileGone = tile elseif tile == tileGone then tileBack = true end
			end
			for _, cell in cells do
				if cell.Name == "FloorCell" and not cell.CanCollide and not opened[cell] then
					opened[cell] = true
					openSeen += 1
					ray.FilterDescendantsInstances = { one.Character, two.Character }
					-- From just under the surface: a visible ramp or crate above the gap is fine.
					local hit = workspace:Raycast(cell.Position + Vector3.yAxis * (cell.Size.Y / 2 - 0.6), -Vector3.yAxis * 40, ray)
					if hit then openSolid += 1 T.note(map .. " gap blocked by " .. hit.Instance:GetFullName()) end
				elseif opened[cell] and cell.CanCollide and cell.Transparency < 1 then
					restored = true
				end
			end
			for _, player in players do -- Step off anything that is about to fall.
				local part = T.root(player)
				local under = part and workspace:Raycast(part.Position, -Vector3.yAxis * 9, ray)
				if under and under.Instance:GetAttribute("Falling") then
					for _, cell in cells do
						if cell.Name == "FloorCell" and cell.CanCollide and not cell:GetAttribute("Falling")
							and (cell.Position - part.Position).Magnitude < 40 then
							player.Character:PivotTo(CFrame.new(cell.Position + Vector3.yAxis * (cell.Size.Y / 2 + 4)))
							break
						end
					end
				end
			end
			task.wait(0.05)
		end
		check("floor cells open", openSeen > 0)
		check("open gaps have nothing solid in them", openSolid == 0, openSolid)
		check("floor cells come back", restored)
		check("corner tiles vanish and return", tileGone ~= nil and tileBack)
		check("moving platform travels level", platformTravel > 3 and platformDrift < 0.5, platformTravel .. "/" .. platformDrift)
		check("rotor turns", rotorTurned)
		check("nobody out by accident", match:GetAttribute("Alive") == 2, match:GetAttribute("Alive"))
		-- Stand player one on a cell that is about to drop and let physics do the rest.
		falling = T.wait(9, function()
			for _, cell in cells do if cell:GetAttribute("Falling") then return cell end end
			return nil
		end)
		if check("a warning shows before a drop", falling ~= nil) then
			one.Character:PivotTo(CFrame.new(falling.Position + Vector3.yAxis * (falling.Size.Y / 2 + 4)))
			check("standing on dropped floor ends in elimination", T.wait(8, function() return one:GetAttribute("Eliminated") or one:GetAttribute("InCopyChaosLobby") end))
		end
		check("last survivor ends the round", T.phase("Intermission", 4))
		task.wait(0.4)
		local shown = T.bot(two, "results")
		local rows = shown and shown.rows or {}
		check("survivor wins, other places second", #rows == 2 and rows[1].id == two.UserId and rows[1].winner and rows[2].place == 2)
		check("eliminated player also gets results", T.bot(one, "results") ~= nil)
		check("both are back in the lobby", one:GetAttribute("InCopyChaosLobby") and two:GetAttribute("InCopyChaosLobby")
			and not one:GetAttribute("MatchId") and not one:GetAttribute("Eliminated") and not T.root(one).Anchored)
		check("normal gravity after the round", not T.root(two):FindFirstChild("SkyLift", true) and workspace.Gravity > 196 and workspace.Gravity < 197)
		check("arena cleaned up", if map == "Arena" then arena.Platform.CanCollide and arena.Platform.Transparency == 0
			and not arena:FindFirstChild("HazardFloorSegments") and not arena:FindFirstChild("Hazards") else arena.Parent == nil)
	end
end)
