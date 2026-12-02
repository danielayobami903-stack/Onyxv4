local _args = ...
if type(_args) ~= "table" then
	_args = {}
end

local OWNER = "danielayobami903-stack"
local REPO = "Onyxv4"
local BRANCH = "main"
local ROOT = "aerov4"

local API_BASE = "https://api.github.com/repos/" .. OWNER .. "/" .. REPO
local RAW_BASE = "https://raw.githubusercontent.com/" .. OWNER .. "/" .. REPO

local LEGACY_WATERMARK = "--This watermark is used to delete the file if its cached, remove it to make the file persist after vape updates."
local WATERMARK = "--This watermark is used to delete the file if its cached, remove it to make the file persist after Onyxv4 updates."

local httpService = game:GetService("HttpService")

local fileExists = isfile or function(path)
	local ok, result = pcall(readfile, path)
	return ok and type(result) == "string" and result ~= ""
end

local function deleteFile(path)
	if type(delfile) == "function" then
		return pcall(delfile, path)
	end

	return pcall(writefile, path, "")
end

local function ensureFolder(path)
	if not isfolder(path) then
		makefolder(path)
	end
end

local function readText(path, fallback)
	if not fileExists(path) then
		return fallback
	end

	local ok, result = pcall(readfile, path)
	if ok and type(result) == "string" then
		return result
	end

	return fallback
end

local function getCommit(ref)
	local ok, response = pcall(function()
		return game:HttpGet(API_BASE .. "/commits/" .. ref, true)
	end)

	if not ok or type(response) ~= "string" then
		return nil
	end

	local decodedOk, decoded = pcall(function()
		return httpService:JSONDecode(response)
	end)

	if not decodedOk or type(decoded) ~= "table" then
		return nil
	end

	local sha = decoded.sha
	if type(sha) == "string" and #sha == 40 and sha:match("^[a-fA-F0-9]+$") then
		return sha
	end

	return nil
end

local function getCurrentRef()
	local storedRef = readText(ROOT .. "/profiles/commit.txt", BRANCH)
	local latestRef = readText(ROOT .. "/profiles/latest.txt", "")

	if #latestRef == 40 and latestRef:match("^[a-fA-F0-9]+$") then
		return latestRef
	end

	if #storedRef == 40 and storedRef:match("^[a-fA-F0-9]+$") then
		return storedRef
	end

	return getCommit(BRANCH) or storedRef
end

local function downloadFile(path, callback)
	if not fileExists(path) then
		local relativePath = path:gsub("^" .. ROOT .. "/", "")
		local ref = readText(ROOT .. "/profiles/commit.txt", BRANCH)
		local url = RAW_BASE .. "/" .. ref .. "/" .. relativePath

		local ok, response = pcall(function()
			return game:HttpGet(url, true)
		end)

		if not ok or type(response) ~= "string" or response == "404: Not Found" then
			error("Onyxv4 download failed for " .. relativePath .. ": " .. tostring(response))
		end

		if path:match("%.lua$") then
			response = WATERMARK .. "\n" .. response
		end

		local writeOk, writeError = pcall(writefile, path, response)
		if not writeOk then
			error("Could not cache " .. relativePath .. ": " .. tostring(writeError))
		end
	end

	return (callback or readfile)(path)
end

local function wipeFolder(path)
	if not isfolder(path) then
		return
	end

	for _, file in ipairs(listfiles(path)) do
		if not file:lower():find("loader", 1, true) and fileExists(file) then
			local ok, contents = pcall(readfile, file)
			if ok and type(contents) == "string" then
				if contents:sub(1, #WATERMARK) == WATERMARK
					or contents:sub(1, #LEGACY_WATERMARK) == LEGACY_WATERMARK then
					deleteFile(file)
				end
			end
		end
	end
end

for _, folder in ipairs({
	ROOT,
	ROOT .. "/games",
	ROOT .. "/profiles",
	ROOT .. "/assets",
	ROOT .. "/libraries",
	ROOT .. "/guis",
	ROOT .. "/profiles/premade",
}) do
	ensureFolder(folder)
end

local commitPath = ROOT .. "/profiles/commit.txt"
local latestPath = ROOT .. "/profiles/latest.txt"
local premadePath = ROOT .. "/profiles/premade"

if not fileExists(commitPath) then
	writefile(commitPath, BRANCH)
end

local function downloadPremadeProfiles(ref)
	local ok, response = pcall(function()
		return game:HttpGet(API_BASE .. "/contents/profiles/premade?ref=" .. ref, true)
	end)

	if not ok or type(response) ~= "string" then
		return false
	end

	local decodedOk, files = pcall(function()
		return httpService:JSONDecode(response)
	end)

	if not decodedOk or type(files) ~= "table" then
		return false
	end

	local downloaded = {}

	for _, file in ipairs(files) do
		if type(file) == "table"
			and type(file.name) == "string"
			and file.name:match("%.txt$")
			and file.name ~= "commit.txt"
			and type(file.path) == "string" then

			local baseName = file.name:match("^(.-)%.txt$")
			baseName = baseName:gsub("%d+$", "")

			local fileId = (game.GameId == 2619619496) and game.GameId or game.PlaceId
			local destination = premadePath .. "/" .. baseName .. tostring(fileId) .. ".txt"
			local rawUrl = RAW_BASE .. "/" .. ref .. "/" .. file.path

			local downloadOk, contents = pcall(function()
				return game:HttpGet(rawUrl, true)
			end)

			if not downloadOk or type(contents) ~= "string" or contents == "404: Not Found" then
				return false
			end

			downloaded[destination] = contents
		end
	end

	for _, existingFile in ipairs(listfiles(premadePath)) do
		if fileExists(existingFile) then
			deleteFile(existingFile)
		end
	end

	for destination, contents in pairs(downloaded) do
		local writeOk = pcall(writefile, destination, contents)
		if not writeOk then
			return false
		end
	end

	return true
end

if not shared.VapeDeveloper then
	local oldRef = readText(commitPath, BRANCH)
	local targetRef = getCurrentRef()

	if type(targetRef) ~= "string" or targetRef == "" then
		targetRef = oldRef
	end

	task.spawn(function()
		local latestCommit = getCommit(BRANCH)
		if latestCommit then
			pcall(writefile, latestPath, latestCommit)
		end
	end)

	if targetRef ~= oldRef then
		wipeFolder(ROOT)
		wipeFolder(ROOT .. "/games")
		wipeFolder(ROOT .. "/guis")
		wipeFolder(ROOT .. "/libraries")

		for _, file in ipairs(listfiles(premadePath)) do
			if fileExists(file) then
				deleteFile(file)
			end
		end
	end

	writefile(commitPath, targetRef)

	local needPremade = targetRef ~= oldRef
	if not needPremade then
		needPremade = #listfiles(premadePath) == 0
	end

	if needPremade then
		downloadPremadeProfiles(targetRef)
	end
end

return loadstring(downloadFile(ROOT .. "/main.lua"), "Onyxv4/main")({
	Closet = _args.Closet,
})
