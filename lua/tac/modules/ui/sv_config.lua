--[[ ~~~~~~~~~~~~~~~~~~ ]]--
--[[ Trinity Anti-Cheat ]]--
--[[ ~~~~~~~~~~~~~~~~~~ ]]--

TAC.UI.Config = { }

function TAC.UI.Config.HandleGet(Stage, Player)
	if not TAC.UI.CanUse(Player) then
		return
	end

	Atlas:Send("UI.Config.Data", Player, {
		Server = TAC.ConfigManager.Serialize("server"),
		Client = TAC.ConfigManager.Serialize("client"),
		Backends = TAC.ConfigManager.GetBackends(),
		CanEdit = TAC.UI.CanEditConfig(Player) and 1 or 0
	})
end

function TAC.UI.Config.HandleSet(Stage, Player, Request)
	if not TAC.UI.CanEditConfig(Player) or not istable(Request) then
		if TAC.UI.CanUse(Player) then
			Atlas:Send("UI.Config.Result", Player, {
				Ok = 0,
				Message = "Insufficient permissions to edit configuration"
			})
		end
		return
	end

	local Scope = tostring(Request.Scope or "server")
	local Path = Request.Path
	local Entry = Request.Entry

	local Ok, Err = TAC.ConfigManager.Set(Scope, Path, Entry)

	Atlas:Send("UI.Config.Result", Player, {
		Ok = Ok and 1 or 0,
		Scope = Scope,
		Path = Path,
		Entry = Entry,
		Message = Ok and "Configuration updated" or tostring(Err or "Failed to update configuration")
	})

	if Ok then
		TAC.Print(
			PRINT_INFO,
			"Config",
			"Admin `%s` updated %s config key `%s`",
			Player:Name(),
			Scope,
			istable(Path) and table.concat(Path, ".") or "unknown"
		)

		TAC.UI.BroadcastAdmins("UI.Config.Changed", {
			Scope = Scope,
			Path = Path,
			Entry = Entry
		})
	end
end

function TAC.UI.Config.HandleReset(Stage, Player, Request)
	if not TAC.UI.CanEditConfig(Player) or not istable(Request) then
		if TAC.UI.CanUse(Player) then
			Atlas:Send("UI.Config.Result", Player, {
				Ok = 0,
				Message = "Insufficient permissions to reset configuration"
			})
		end
		return
	end

	local Scope = tostring(Request.Scope or "server")
	local Path = istable(Request.Path) and Request.Path or nil

	local Ok, Err = TAC.ConfigManager.Reset(Scope, Path)

	Atlas:Send("UI.Config.Result", Player, {
		Ok = Ok and 1 or 0,
		Scope = Scope,
		Message = Ok and "Configuration reset to defaults" or tostring(Err or "Failed to reset configuration")
	})

	if Ok then
		TAC.UI.BroadcastAdmins("UI.Config.Data", {
			Server = TAC.ConfigManager.Serialize("server"),
			Client = TAC.ConfigManager.Serialize("client"),
			Backends = TAC.ConfigManager.GetBackends(),
			CanEdit = 1
		})
	end
end

Atlas:Listen("UI.Config.Get", "TAC.UI.Config.Get", MODE_DONE, TAC.UI.Config.HandleGet)
Atlas:Listen("UI.Config.Set", "TAC.UI.Config.Set", MODE_DONE, TAC.UI.Config.HandleSet)
Atlas:Listen("UI.Config.Reset", "TAC.UI.Config.Reset", MODE_DONE, TAC.UI.Config.HandleReset)
