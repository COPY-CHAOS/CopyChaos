--!strict
-- Runs a spec in real Roblox Studio with several clients. From the repository root on Windows:
--   lune run tests/studio/run <spec> [<spec> ...]
-- Sessions run one after another: two at once on one machine share a local port and corrupt each other.
-- The game source is not changed: timers are shortened and test scripts added only in the opened copy.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local SPECS: { [string]: { players: number, config: { [string]: string }, file: string?, map: string? } } = {
	lifecycle = { players = 2, config = { StudioMinimum = "2", Countdown = "4", Prepare = "3", Intermission = "2", duration = "14", MinimumSeconds = "5" } },
	neon = { players = 2, file = "maps", map = "NeonCity", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	sky = { players = 2, file = "maps", map = "SkyIslands", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	arena = { players = 2, file = "maps", map = "Arena", config = { StudioMinimum = "2", Countdown = "3", Prepare = "2", Intermission = "2" } },
	copy = { players = 2, config = { StudioMinimum = "2", Countdown = "3", Prepare = "600", Intermission = "2" } },
	chain = { players = 4, config = { StudioMinimum = "4", Countdown = "3", Prepare = "600", Intermission = "2" } },
	looksky = { players = 1, file = "look", map = "SkyIslands", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	lookneon = { players = 1, file = "look", map = "NeonCity", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	lookarena = { players = 1, file = "look", map = "Arena", config = { Countdown = "3", Prepare = "3", ShrinkFrom = "0.05", duration = "110" } },
	shrink = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2", duration = "40", ShrinkFrom = "0.05", ShrinkTo = "0.7", ShrinkWarning = "1.5" } },
	solo = { players = 1, config = { Countdown = "3", Prepare = "3", Intermission = "2" } },
}

local function studioPath(): string
	local versions = (process.env.LOCALAPPDATA :: string):gsub("\\", "/") .. "/Roblox/Versions"
	for _, name in fs.readDir(versions) do
		local path = `{versions}/{name}/RobloxStudioBeta.exe`
		if fs.isFile(path) then return path end
	end
	error("Roblox Studio is not installed")
end

local function quote(text: string): string
	return "[====[\n" .. text .. "]====]"
end

local cwd = process.cwd:gsub("\\", "/"):gsub("/$", "")
-- One build for the whole run, so every spec tests the same source.
if not fs.isDir("build/tests") then fs.writeDir("build/tests") end
local built = process.exec("rojo", { "build", "v4.project.json", "--output", "build/tests/place.rbxl" })
if not built.ok then error(built.stderr) end

local failures = 0
local function runSpec(name: string)
	local spec = SPECS[name] or error("Unknown spec " .. name)
	local place, script, output = `{cwd}/build/tests/place.rbxl`, `{cwd}/build/tests/{name}.lua`, `{cwd}/build/tests/{name}.log`
	local patches = {}
	for key, value in spec.config do table.insert(patches, string.format("patch(%q,%q)", key, value)) end
	fs.writeFile(script, table.concat({
		"local config=game.ReplicatedStorage.CopyChaos.Shared.MatchConfig",
		"local source=config.Source",
		"local function patch(key,value) local n source,n=source:gsub('(\\n\\t+'..key..' = )[^,\\n]+','%1'..value,1) assert(n==1,'no config key '..key) end",
		table.concat(patches, "\n"),
		"config.Source=source",
		"local function add(class,name,parent,source) local s=Instance.new(class) s.Name=name s.Source=source s.Parent=parent end",
		"add('ModuleScript','TestLibrary',game.ServerScriptService," .. quote(fs.readFile("tests/studio/library.luau")) .. ")",
		"add('Script','TestSpec',game.ServerScriptService," .. quote(fs.readFile(`tests/studio/specs/{spec.file or name}.luau`)) .. ")",
		"add('LocalScript','TestBot',game.StarterPlayer.StarterPlayerScripts," .. quote(fs.readFile("tests/studio/bot.luau")) .. ")",
		`local ok,result=pcall(function() return game:GetService('StudioTestService'):ExecuteMultiplayerTestAsync({spec.players},\{map="{spec.map or ""}"}) end)`,
		"print('@@RESULT@@'..game:GetService('HttpService'):JSONEncode({ok=ok,result=result}))",
	}, "\n"))
	if fs.isFile(output) then fs.removeFile(output) end
	process.exec(studioPath(), {
		"-task", "RunScript", "-localPlaceFile", place, "-runScriptFile", script, "-outputFile", output, "-quitAfterExecution",
	})
	local log = if fs.isFile(output) then fs.readFile(output) else ""
	local encoded = nil
	for line in log:gmatch("[^\r\n]+") do
		encoded = line:match("^@@RESULT@@(.+)$") or encoded
	end
	print(`== {name} ({spec.players} clients)`)
	local decoded = if encoded then serde.decode("json", encoded) else nil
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

for _, name in process.args do runSpec(name) end
if failures > 0 then
	print(`{failures} failed`)
	process.exit(1)
end
