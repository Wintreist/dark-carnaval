-- Dark Carnival entry point.
-- Umbrella loads only top-level scripts/*.lua; the actual logic lives in
-- scripts/DarkCarnaval/ and is pulled in with require().
local ok, suite = pcall(require, "DarkCarnaval.main")
if ok and type(suite) == "table" then return suite end
if Log and Log.Write then
	Log.Write("[DarkCarnival] failed to load DarkCarnaval.main: " .. tostring(suite))
end
return {}
