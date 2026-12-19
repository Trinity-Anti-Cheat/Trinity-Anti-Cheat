function TAC.UpdateProfilePicture(Player)
	if not IsValid(Player) or Player:IsBot() then
		return
	end

	Player.Avatar = "https://i.imgur.com/MBRvOU1.png" -- Default "?" steam photo.

	local SID64 = Player:SteamID64()

	if not SID64 then
		return
	end

	http.Fetch("https://steamcommunity.com/profiles/" .. SID64 .. "?xml=1", function(Body)
		if not IsValid(Player) or not Body then
			return
		end

		local XML = XMLToTable(Body)

		if not istable(XML) or not istable(XML.profile) or not XML.profile.avatarIcon then
			return
		end

		Player.Avatar = XML.profile.avatarIcon
	end)
end

hook.Add("PlayerInitialSpawn", "TAC.UpdateProfilePicture", TAC.UpdateProfilePicture)