-- Troll Warlord: the upstream v3.0 brain owns the hero — Battle Trance (HP < 38% with
-- enemies close, or a boss melt at HP < 72%), Whirling Axes melee/ranged and the smart
-- Berserker's Rage stance with Trick Hatchets weaving.
--
-- Our old Battle Trance hook ("press below 40%") was removed: it ran as a generic fallback
-- whenever the brain declined, so it could burn the ultimate on a trivial pack the brain had
-- already judged not worth it. There is no second opinion now.
return function()
	return {}
end
