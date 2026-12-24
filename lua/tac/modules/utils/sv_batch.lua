TAC.Batch = { }

function TAC.Batch.Punish(Flags, cID, Player, Message, ...)
	if Flags == 0 then
		return
	end
	
	local Status, Token = TAC.Punishment.Evaluate(cID, Player, Message, ...)

	if Status == EVALUATE_SUCCESS and Token then
		Token.Increment = Flags
	
		return TAC.Execute(Token)
	end
end

function TAC.Batch.StartCommandPlus(Player, cNew, cOld)
	local Cache = Player:Get("Batch Storage")

	if not Cache then
		Cache = { }
		Player:Set("Batch Storage", Cache)
	end
	
	Cache[#Cache + 1] = {
		cNew = cNew,
		cOld = cOld
	}
	
	if #Cache >= 40 then
		hook.Run("TAC.StartCommandBatch", Player, Cache)
	
		Player:Set("Batch Storage", { })
	end
end

hook.Add("TAC.StartCommandPlus", "TAC.Batch.StartCommandPlus", TAC.Batch.StartCommandPlus)