if not util.IsBinaryModuleInstalled("reqwest") then
	MsgN("  No webhook module detected")
else
	MsgN("  Webhook module (reqwest) detected")
	
	require("reqwest")
end

local TemplateCache = file.Read("tac/embed/template.json", "LUA")

function TAC.Webhook(Token)
	if not reqwest then
		return
	end

	local Config = TAC.Config.Webhook

	if not Config.Enabled or not isstring(Config.URL) or #Config.URL == 0 then 
		return 
	end

	local Template = TemplateCache or file.Read("tac/embed/template.json", "LUA")

	if not Template then
		return
	end

	TemplateCache = Template

	local Interpolated = TAC.Format(Token, Template, true)

	reqwest({
		method = "POST",
		url = Config.URL,
		timeout = Config.Timeout,
		
		body = Interpolated,
		type = "application/json",

		headers = {
			["User-Agent"] = "Trinity-Anti-Cheat/" .. TAC.Version,
		},

		success = function(Status, Body, Headers) end,

		failed = function(Error, Reason)
			TAC.Print(
				PRINT_ERROR,
				"Webhook",
				"`%s` -> `%s`",
				Error,
				Reason
			)
		end
	})
end