-- Shared Developer Mode gate and diagnostic logger.
-- Diagnostic output must go through this module so the check is not duplicated in every file.
return function(env)
	local DEV = {_widget = nil}

	function DEV.on()
		if DEV._widget == nil then
			DEV._widget = false
			if Menu and Menu.Find then
				local ok, w = pcall(function()
					return Menu.Find("SettingsHidden", "", "", "", "Main", "Developer Mode")
				end)
				DEV._widget = (ok and w) or false
			end
		end
		local ok_g, on = pcall(function() return DEV._widget:Get() end)
		return ok_g and on == true
	end

	function DEV.log(...)
		if not DEV.on() then return end
		local parts = {}
		for i = 1, select("#", ...) do
			parts[#parts + 1] = tostring(select(i, ...))
		end
		Log.Write(table.concat(parts, " "))
	end

	return DEV
end
