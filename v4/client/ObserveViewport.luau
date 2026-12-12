--!strict
-- StarterPlayerScripts persist through respawns, but the Camera can be replaced.
return function(refresh: () -> ())
	local connection: RBXScriptConnection? = nil
	local function bind()
		if connection then connection:Disconnect() end
		local camera = workspace.CurrentCamera
		if camera then
			connection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
			refresh()
		end
	end
	workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bind)
	bind()
end
