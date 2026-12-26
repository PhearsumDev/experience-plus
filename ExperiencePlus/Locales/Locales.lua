-- ExperiencePlus: translations
-- Every piece of text goes through ns.L, keyed by its English wording. A translation file
-- fills in the strings for its own game language; anything it leaves out shows in English.
-- A key can carry a note after "##" where the same English word means two things
-- ("Gold##colour" is the colour, "Gold" is money). The note is never shown.

local ADDON, ns = ...

local locale = GetLocale and GetLocale() or "enUS"
ns.locale = locale

ns.L = setmetatable({}, {
	__index = function(t, key)
		local text = type(key) == "string" and (key:gsub("##.*$", "")) or key
		rawset(t, key, text)
		return text
	end,
})

-- Called by each translation file with the game languages it covers. Only the one that
-- matches the game's language is kept.
function ns.AddLocale(codes, strings)
	for _, code in ipairs(codes) do
		if code == locale then
			for key, text in pairs(strings) do
				if type(text) == "string" and text ~= "" then rawset(ns.L, key, text) end
			end
			return
		end
	end
end
