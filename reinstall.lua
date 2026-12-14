-- Clears the saved script files so the next load downloads the newest version.
-- Your settings in onyxv4/profiles are kept.
local function wipe(path)
	if isfolder(path) then
		for _, item in listfiles(path) do
			wipe(item)
		end
		pcall(delfolder, path)
	elseif isfile(path) then
		pcall(delfile, path)
	end
end

for _, folder in {'onyxv4/games', 'onyxv4/guis', 'onyxv4/libraries', 'onyxv4/assets'} do
	if isfolder(folder) then
		wipe(folder)
	end
end

for _, file in {'onyxv4/main.lua', 'onyxv4/profiles/commit.txt', 'onyxv4/profiles/latest.txt'} do
	if isfile(file) then
		pcall(delfile, file)
	end
end

pcall(function()
	game:GetService('StarterGui'):SetCore('SendNotification', {
		Title = 'onyxv4',
		Text = 'cleared saved scripts, loading the newest version',
		Duration = 4
	})
end)

task.wait(0.67)

loadstring(game:HttpGet('https://raw.githubusercontent.com/danielayobami903-stack/Onyxv4/main/downloader.lua', true))()
