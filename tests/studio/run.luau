--!strict
-- Runs a spec in real Roblox Studio with several clients. From the repository root on Windows:
--   lune run tests/studio/run <spec> [<spec> ...]
-- Sessions run one after another: two at once on one machine share a local port and corrupt each other.
-- The game source is not changed: timers are shortened and test scripts added only in the opened copy.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local SPECS: { [string]: { players: number, config: { [string]: string }, file: string?, map: string?, edits: { { string } }?, lag: boolean?, device: string? } } = {
	lifecycle = { players = 2, config = { StudioMinimum = "2", Countdown = "4", Prepare = "3", Intermission = "2", duration = "14", MinimumSeconds = "5", FirstWave = "60" } },
	neon = { players = 2, file = "maps", map = "NeonCity", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	sky = { players = 2, file = "maps", map = "SkyIslands", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	arena = { players = 2, file = "maps", map = "Arena", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	copy = { players = 2, config = { StudioMinimum = "2", Countdown = "3", Prepare = "600", Intermission = "2" } },
	chain = { players = 4, config = { StudioMinimum = "4", Countdown = "3", Prepare = "600", Intermission = "2" } },
	looksky = { players = 1, file = "look", map = "SkyIslands", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	lookneon = { players = 1, file = "look", map = "NeonCity", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	lookarena = { players = 1, file = "look", map = "Arena", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	shrink = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2", duration = "40", ShrinkFrom = "0.05", ShrinkTo = "0.7", ShrinkWarning = "1.5" } },
	-- The same checks over a simulated mobile-like connection.
	copylag = { players = 2, file = "copy", lag = true, config = { StudioMinimum = "2", Countdown = "3", Prepare = "600", Intermission = "2" } },
	chainlag = { players = 4, file = "chain", lag = true, config = { StudioMinimum = "4", Countdown = "3", Prepare = "600", Intermission = "2" } },
	lifecyclelag = { players = 2, file = "lifecycle", lag = true, config = { StudioMinimum = "2", Countdown = "4", Prepare = "3", Intermission = "2", duration = "14", MinimumSeconds = "5", FirstWave = "60" } },
	-- Layout on simulated devices.
	phone = { players = 1, file = "layout", device = "iphone_7", config = { Countdown = "9", Prepare = "9", Intermission = "2" } },
	bigphone = { players = 1, file = "layout", device = "iphone_16_pro_max", config = { Countdown = "9", Prepare = "9", Intermission = "2" } },
	tablet = { players = 1, file = "layout", device = "ipad_9th_generation", config = { Countdown = "9", Prepare = "9", Intermission = "2" } },
	-- Real taps, clicks and keys on the real buttons.
	taps = { players = 1, device = "iphone_7", config = { Countdown = "7", Prepare = "2", Intermission = "2" } },
	clicks = { players = 2, config = { StudioMinimum = "2", Countdown = "5", Prepare = "40", Intermission = "2" } },
	-- Self-playing clients in one full-length round with the shipped tuning. About five minutes.
	fullround = { players = 4, config = { StudioMinimum = "4", Countdown = "6" } },
	speed = { players = 2, config = { StudioMinimum = "2", Countdown = "3", Prepare = "600", Intermission = "2" } },
	saving = { players = 2, config = { StudioMinimum = "2" }, edits = {
		-- The real profile code against a stand-in DataStore, with shorter waits.
		{ "Coins", "local memory=Run:IsStudio() and game.PlaceId==0", "local memory=false" },
		{ "Coins", 'store=store or game:GetService("DataStoreService"):GetDataStore(storeName)', "while not _G.TestStore do task.wait() end store=_G.TestStore" },
		{ "Coins", "task.delay(30,", "task.delay(3," },
		{ "Coins", "task.wait(attempt*2)", "task.wait(0.1)" },
	} },
	solo = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2" } },
	remotes = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2" } },
	-- A whole round with every event firing early. Added with the events system; not run yet.
	events = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2", duration = "40", LightningFrom = "0.05", LightningInterval = "3", CoinRingFrom = "0.05", CoinRingInterval = "6", WindFrom = "0.05", WindIntervalMin = "2", WindIntervalMax = "3", WindLength = "2", LavaSurgeAt = "0.2", SuddenDeathAt = "0.5", ShrinkFrom = "0.75", ShrinkTo = "0.95" } },
}

local function studioPath(): string
	local versions = (process.env.LOCALAPPDATA :: string):gsub("\\", "/") .. "/Roblox/Versions"
	local newest, newestTime = nil, -1
	for _, name in fs.readDir(versions) do
		local path = `{versions}/{name}/RobloxStudioBeta.exe`
		if fs.isFile(path) then
			local modified = fs.metadata(path).modifiedAt
			local time = if modified then modified.unixTimestamp else 0
			if time > newestTime then newest, newestTime = path, time end
		end
	end
	return newest or error("Roblox Studio is not installed")
end

local function quote(text: string): string
	return "[====[\n" .. text .. "]====]"
end

local cwd = process.cwd:gsub("\\", "/"):gsub("/$", "")
-- One build for the whole run, so every spec tests the same source.
if not fs.isDir("build/tests") then fs.writeDir("build/tests") end
local built = process.exec("rojo", { "build", "v4.project.json", "--output", "build/tests/place.rbxl" })
if not built.ok then error(built.stderr) end

-- Simulated lag is one of the Studio user's own settings, and every Studio process writes it back when
-- it closes. So it is saved to disk first and restored by a separate process after the last session.
local NETWORK_BACKUP = "build/tests/network.json"
local LAG = { -- Per direction, on each client. Studio stores at most 0.5% loss.
	InboundNetworkMinDelayMs = 30, OutboundNetworkMinDelayMs = 30,
	InboundNetworkJitterMs = 10, OutboundNetworkJitterMs = 10,
	InboundNetworkLossPercent = 0.5, OutboundNetworkLossPercent = 0.5,
}
local function network(values: { [string]: number }?): { [string]: number }
	local script, output = cwd .. "/build/tests/network.lua", cwd .. "/build/tests/network.log"
	local lines = { "local network,result=settings().Network,{}" }
	for key in LAG do
		if values then table.insert(lines, `network.{key}={values[key]}`) end
		table.insert(lines, `result.{key}=network.{key}`)
	end
	table.insert(lines, "print('@@NET@@'..game:GetService('HttpService'):JSONEncode(result))")
	fs.writeFile(script, table.concat(lines, "\n"))
	if fs.isFile(output) then fs.removeFile(output) end
	process.exec(studioPath(), { "-task", "RunScript", "-localPlaceFile", cwd .. "/build/tests/place.rbxl", "-runScriptFile", script, "-outputFile", output, "-quitAfterExecution" })
	local found = nil
	for line in fs.readFile(output):gmatch("[^\r\n]+") do found = line:match("^@@NET@@(.+)$") or found end
	return serde.decode("json", assert(found, "could not read Studio's network settings"))
end
local function restoreNetwork()
	if not fs.isFile(NETWORK_BACKUP) then return end
	local original = serde.decode("json", fs.readFile(NETWORK_BACKUP))
	network(original)
	for key, value in network() do assert(value == original[key], "Studio network setting not restored: " .. key) end
	fs.removeFile(NETWORK_BACKUP)
	print("Studio network settings restored")
end
restoreNetwork() -- Left over only if an earlier run was interrupted.

local failures = 0
local function runSpec(name: string)
	local spec = SPECS[name] or error("Unknown spec " .. name)
	local place, script, output = `{cwd}/build/tests/place.rbxl`, `{cwd}/build/tests/{name}.lua`, `{cwd}/build/tests/{name}.log`
	local patches = {}
	for key, value in spec.config do table.insert(patches, string.format("patch(%q,%q)", key, value)) end
	for _, edit in spec.edits or {} do
		table.insert(patches, string.format("edit(%q,%q,%q)", edit[1], edit[2], edit[3]))
	end
	fs.writeFile(script, table.concat({
		"local config=game.ReplicatedStorage.CopyChaos.Shared.MatchConfig",
		"local source=config.Source",
		"local function patch(key,value) local n source,n=source:gsub('(\\n\\t+'..key..' = )[^,\\n]+','%1'..value,1) assert(n==1,'no config key '..key) end",
		"local function edit(name,from,to) local s=game.ServerScriptService.CopyChaos[name] local a,b=s.Source:find(from,1,true) assert(a,'nothing to edit in '..name) s.Source=s.Source:sub(1,a-1)..to..s.Source:sub(b+1) end",
		table.concat(patches, "\n"),
		"config.Source=source",
		"local function add(class,name,parent,source) local s=Instance.new(class) s.Name=name s.Source=source s.Parent=parent end",
		"add('ModuleScript','TestLibrary',game.ServerScriptService," .. quote(fs.readFile("tests/studio/library.luau")) .. ")",
		"add('Script','TestSpec',game.ServerScriptService," .. quote(fs.readFile(`tests/studio/specs/{spec.file or name}.luau`)) .. ")",
		"add('LocalScript','TestBot',game.StarterPlayer.StarterPlayerScripts," .. quote(fs.readFile("tests/studio/bot.luau")) .. ")",
		if spec.device then `local devices=game:GetService('StudioDeviceSimulatorService') devices:SetDeviceAsync("{spec.device}")` else "",
		if spec.device
			then `local ok,result=pcall(function() return game:GetService('StudioTestService'):ExecutePlayModeAsync(\{map="{spec.device}"}) end) pcall(function() devices:StopSimulationAsync() end)`
			else `local ok,result=pcall(function() return game:GetService('StudioTestService'):ExecuteMultiplayerTestAsync({spec.players},\{map="{spec.map or ""}"}) end)`,
		"print('@@RESULT@@'..game:GetService('HttpService'):JSONEncode({ok=ok,result=result}))",
	}, "\n"))
	if fs.isFile(output) then fs.removeFile(output) end
	local decoded = nil
	-- Studio sometimes drops a session that starts just after another closed, and returns nothing at all.
	for attempt = 1, 2 do
		process.exec(studioPath(), {
			"-task", "RunScript", "-localPlaceFile", place, "-runScriptFile", script, "-outputFile", output, "-quitAfterExecution",
		})
		local log = if fs.isFile(output) then fs.readFile(output) else ""
		local encoded = nil
		for line in log:gmatch("[^\r\n]+") do
			encoded = line:match("^@@RESULT@@(.+)$") or encoded
		end
		decoded = if encoded then serde.decode("json", encoded) else nil
		if not decoded or not decoded.ok or decoded.result ~= nil then break end
		if attempt == 1 then
			print(`      {name}: Studio dropped the session, trying once more`)
			task.wait(5)
		end
	end
	print(`== {name} ({spec.players} clients)`)
	if not decoded or not decoded.ok or type(decoded.result) ~= "table" then
		failures += 1
		print("FAIL  Studio returned no result: " .. tostring(if decoded then decoded.result else "see " .. output))
		return
	end
	for _, line in decoded.result.lines do
		print(line)
		if line:sub(1, 4) == "FAIL" then failures += 1 end
	end
end

for _, name in process.args do
	if SPECS[name] and SPECS[name].lag then
		if not fs.isFile(NETWORK_BACKUP) then
			fs.writeFile(NETWORK_BACKUP, serde.encode("json", network()))
			network(LAG)
		end
	else
		restoreNetwork()
	end
	local ok, reason = pcall(runSpec, name)
	if not ok then
		failures += 1
		print(`FAIL  {name}: {reason}`)
	end
end
restoreNetwork()
if failures > 0 then
	print(`{failures} failed`)
	process.exit(1)
end
