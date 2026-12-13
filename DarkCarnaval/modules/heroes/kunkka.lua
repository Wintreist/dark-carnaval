-- Kunkka: the upstream v3.0 brain owns every cast — Torrent Storm, Ghostship, Torrent,
-- Tidal Wave and the DC X Marks buff — and its AutoCast enforcer keeps Tidebringer armed.
--
-- Our old hooks (Torrent at 5+ bodies, Ghost Ship captain gate, X Marks never) and the
-- manual Tidebringer attack step were removed: they contradicted the brain, and the attack
-- step kept toggling autocast OFF every 0.4s while the brain turned it back ON every second,
-- which broke Tidebringer cleaves instead of improving them.
return function()
	return {}
end
