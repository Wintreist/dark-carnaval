-- Dark Carnival entry point.
-- Umbrella loads only top-level scripts/*.lua; the actual logic lives in
-- scripts/DarkCarnaval/ and is pulled in with require().

-- The cheat's package.path starts with an empty entry (";C:\..."), which makes
-- every require miss log "[Lua security] file access denied path=''". Drop empty
-- entries before the first require.
pcall(function()
	if package and type(package.path) == "string" then
		package.path = package.path:gsub("^;+", ""):gsub(";+$", ""):gsub(";;+", ";")
	end
end)

local ok, suite = pcall(require, "DarkCarnaval.main")
if ok and type(suite) == "table" then return suite end
if Log and Log.Write then
	Log.Write("[DarkCarnival] failed to load DarkCarnaval.main: " .. tostring(suite))
end
return {}
