local _args = ...
if type(_args) ~= "table" then _args = {} end

local isfile = isfile or function(file)
	local suc, res = pcall(function() return readfile(file) end)
	return suc and res ~= nil and res ~= ''
end
local delfile = delfile or function(file) writefile(file, '') end

-- Every script this loader saves lands in onyxv4/. The old aerov4 and newvape names and the
-- upstream wrealaero repo are rewritten while the file is written, so the scripts that were
-- forked from aerov4 end up pointing at onyxv4 and at this repo.
local function patchSource(text)
	text = text:gsub('wrealaero/aerov4', 'danielayobami903-stack/Onyxv4')
	text = text:gsub("'/loader%.lua'", "'/downloader.lua'")
	text = text:gsub('newvape', 'onyxv4')
	text = text:gsub('aerov4', 'onyxv4')
	return text
end

local env = getgenv and getgenv() or _G
if not env.__onyxv4WriteHooked then
	local realWrite = writefile
	env.writefile = function(path, content, ...)
		if type(path) == 'string' and type(content) == 'string' and path:sub(1, 7) == 'onyxv4/' and path:sub(-4) == '.lua' then
			content = patchSource(content)
		end
		return realWrite(path, content, ...)
	end
	env.__onyxv4WriteHooked = true
end

local function downloadFile(path, func)
	if not isfile(path) then
		local suc, res = pcall(function()
			return game:HttpGet('https://raw.githubusercontent.com/danielayobami903-stack/Onyxv4/'..readfile('onyxv4/profiles/commit.txt')..'/'..select(1, path:gsub('onyxv4/', '')), true)
		end)
		if not suc or res == '404: Not Found' then error(res) end
		if path:find('%.lua') then
			res = '--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.\n'..res
		end
		writefile(path, res)
	end
	return (func or readfile)(path)
end

local function wipeFolder(path)
	if not isfolder(path) then return end
	for _, file in listfiles(path) do
		if file:find('loader') then continue end
		if isfile(file) and select(1, readfile(file):find('--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates.')) == 1 then
			delfile(file)
		end
	end
end

for _, folder in {'onyxv4', 'onyxv4/games', 'onyxv4/profiles', 'onyxv4/assets', 'onyxv4/libraries', 'onyxv4/guis'} do
	if not isfolder(folder) then makefolder(folder) end
end

-- one time copy of your saved settings from the old aerov4 and newvape folders
local function migrateSettings(from)
	if not isfolder(from) then return end
	for _, file in listfiles(from) do
		local name = (file:gsub('\\', '/')):match('[^/]+$')
		if name and name ~= 'commit.txt' and name ~= 'latest.txt' and isfile(file) and not isfile('onyxv4/profiles/'..name) then
			pcall(function() writefile('onyxv4/profiles/'..name, readfile(file)) end)
		end
	end
end
if not isfile('onyxv4/migrated.txt') then
	migrateSettings('aerov4/profiles')
	migrateSettings('newvape/profiles')
	pcall(writefile, 'onyxv4/migrated.txt', 'done')
end

if not isfile('onyxv4/profiles/commit.txt') then
	writefile('onyxv4/profiles/commit.txt', 'main')
end

local function downloadPremadeProfiles(commit)
	local httpService = game:GetService('HttpService')
	if isfolder('onyxv4/profiles/premade') then
		for _, file in listfiles('onyxv4/profiles/premade') do
			pcall(function() if isfile(file) then delfile(file) end end)
		end
	else
		makefolder('onyxv4/profiles/premade')
	end
	local success, response = pcall(function()
		return game:HttpGet('https://api.github.com/repos/danielayobami903-stack/Onyxv4/contents/profiles/premade?ref=' .. commit)
	end)
	if success and response then
		local ok, files = pcall(function() return httpService:JSONDecode(response) end)
		if ok and type(files) == 'table' then
			for _, file in pairs(files) do
				if file.name and file.name:find('.txt') and file.name ~= 'commit.txt' then
					local baseName = (file.name:match('^(.-)%.txt$') or file.name):gsub('%d+$', '')
					local fileId = (game.GameId == 2619619496) and game.GameId or game.PlaceId
					local filePath = 'onyxv4/profiles/premade/' .. baseName .. tostring(fileId) .. '.txt'
					local ds, dc = pcall(function() return game:HttpGet(file.download_url, true) end)
					if ds and dc and dc ~= '404: Not Found' then writefile(filePath, dc) end
				end
			end
		end
	end
end

if not shared.VapeDeveloper then
	local commit = isfile('onyxv4/profiles/commit.txt') and readfile('onyxv4/profiles/commit.txt') or ''
	local latest = isfile('onyxv4/profiles/latest.txt') and readfile('onyxv4/profiles/latest.txt') or ''
	if #commit ~= 40 then
		local ok, res = pcall(function()
			return game:HttpGet('https://api.github.com/repos/danielayobami903-stack/Onyxv4/commits/main', true)
		end)
		if ok and res then
			local h = res:match('"sha":"([a-f0-9]+)"')
			if h and #h == 40 then commit = h end
		end
		if #commit ~= 40 then commit = 'main' end
		latest = commit
		pcall(writefile, 'onyxv4/profiles/latest.txt', latest)
	elseif #latest == 40 and latest ~= commit then
		commit = latest
	end
	task.spawn(function()
		local ok, res = pcall(function()
			return game:HttpGet('https://api.github.com/repos/danielayobami903-stack/Onyxv4/commits/main', true)
		end)
		if ok and res then
			local h = res:match('"sha":"([a-f0-9]+)"')
			if h and #h == 40 then
				pcall(writefile, 'onyxv4/profiles/latest.txt', h)
			end
		end
	end)
	if commit ~= 'main' and (isfile('onyxv4/profiles/commit.txt') and readfile('onyxv4/profiles/commit.txt') or '') ~= commit then
		wipeFolder('onyxv4')
		wipeFolder('onyxv4/games')
		wipeFolder('onyxv4/guis')
		pcall(function() if isfile('onyxv4/guis/new.lua') then delfile('onyxv4/guis/new.lua') end end)
		wipeFolder('onyxv4/libraries')
		if isfolder('onyxv4/profiles/premade') then
			for _, file in listfiles('onyxv4/profiles/premade') do
				pcall(function() if isfile(file) then delfile(file) end end)
			end
		end
	end
	local oldCommit = isfile('onyxv4/profiles/commit.txt') and readfile('onyxv4/profiles/commit.txt') or ''
	writefile('onyxv4/profiles/commit.txt', commit)
	local needPremade = (oldCommit ~= commit)
	if not needPremade then
		needPremade = true
		if isfolder('onyxv4/profiles/premade') then
			for _ in listfiles('onyxv4/profiles/premade') do
				needPremade = false
				break
			end
		end
	end
	if needPremade then
		pcall(downloadPremadeProfiles, commit)
	end
end

return loadstring(downloadFile('onyxv4/main.lua'), 'main')({
	Closet = _args.Closet,
})
