hl.on("hyprland.start", function()
   hl.exec_cmd("caelestia shell")
   hl.exec_cmd("hyprsunset -t 4250")
   hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/apply-hypr-monitors")
end)
hl.config({
	input = {
		kb_layout = "es",
	}
})

-- Cargar reglas de ~/.config/hypr/monitors.conf (nwg-displays / caelestia-display-mode)
local function load_monitors_conf()
	local path = os.getenv("HOME") .. "/.config/hypr/monitors.conf"
	local f = io.open(path, "r")
	if not f then return end
	for line in f:lines() do
		local s = line:match("^%s*(.-)%s*$")
		if s ~= "" and not s:match("^#") then
			local key, val = s:match("^([^=]+)=(.+)$")
			if key and key:match("^%s*(.-)%s*$") == "monitor" then
				local parts = {}
				for p in val:gmatch("[^,]+") do
					parts[#parts + 1] = p:match("^%s*(.-)%s*$")
				end
				if #parts >= 2 and parts[1] ~= "" then
					if parts[2] == "disable" then
						hl.monitor({ output = parts[1], disabled = true })
					else
						local spec = { output = parts[1], mode = parts[2] }
						if parts[3] and parts[3] ~= "" then spec.position = parts[3] end
						if parts[4] and parts[4] ~= "" then
							spec.scale = tonumber(parts[4]) or parts[4]
						end
						local i = 5
						while i + 1 <= #parts do
							local k, v = parts[i], parts[i + 1]
							if k == "mirror" or k == "cm" or k == "icc" or k == "sdr_eotf" then
								spec[k] = v
							elseif k == "transform" or k == "bitdepth" or k == "vrr" or k == "max_luminance" or k == "max_avg_luminance" then
								local n = tonumber(v)
								if n then spec[k] = n end
							elseif k == "sdrbrightness" or k == "sdrsaturation" or k == "min_luminance" then
								local n = tonumber(v)
								if n then spec[k] = n end
							end
							i = i + 2
						end
						hl.monitor(spec)
					end
				end
			end
		end
	end
	f:close()
end
load_monitors_conf()

-- Menú de atajos de teclado estilo Omarchy (Super + K)
hl.bind("SUPER + K", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/caelestia-keybinds"))

-- Filtro de luz azul / hyprsunset (Super + Alt + N)
hl.bind("SUPER + ALT + N", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/toggle-bluelight"))

-- Menú rápido de pantallas estilo Win+P (Super + Shift + P)
hl.bind("SUPER + SHIFT + P", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/caelestia-display-mode menu"))
