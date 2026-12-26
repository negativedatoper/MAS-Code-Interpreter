local HDAdminMain = _G.HDAdminMain
return {
	GetNotice = function(_, p)
		return ({
			WelcomeRank = {
				HDAdminMain.hdAdminCoreName,
				"Your rank is <b>%s!</b><br/>Click to view details.",
				{ "OpenMainFrame" }
			},
			SetRank = { HDAdminMain.hdAdminCoreName, "You've been %sed to '%s'!" },
			UnlockRank = { HDAdminMain.hdAdminCoreName, "You've unlocked the rank '%s'!" },
			UnRank = { HDAdminMain.hdAdminCoreName, "You've been unranked!" },
			ParserInvalidCommandRank = {
				HDAdminMain.hdAdminCoreName,
				"'%s' is not a valid command! Try '%srank plr %s' instead."
			},
			ParserInvalidCommandNormal = { HDAdminMain.hdAdminCoreName, "'%s' is not a valid command!", "" },
			ParserInvalidPrefix = { HDAdminMain.hdAdminCoreName, "Invalid prefix! Try '%s%s' instead." },
			ParserInvalidVipServer = { HDAdminMain.hdAdminCoreName, "You cannot use '%s' in VIP Servers." },
			ParserInvalidLoop = { HDAdminMain.hdAdminCoreName, "You do not have permission to use Loop commands!" },
			ParserInvalidRank = { HDAdminMain.hdAdminCoreName, "You do not have permission to use '%s'" },
			ParserCommandBlock = { HDAdminMain.hdAdminCoreName, "Commands are temporarily disabled.'" },
			ParserInvalidRigType = { HDAdminMain.hdAdminCoreName, "%s must be %s to use that command." },
			ParserPlayerRankBlocked = {
				HDAdminMain.hdAdminCoreName,
				"You do not have the permissions to use '%s' on %s!"
			},
			ParserSpeakerRank = { HDAdminMain.hdAdminCoreName, "You %sed %s to '%s'" },
			ParserSpeakerUnrank = { HDAdminMain.hdAdminCoreName, "You unranked %s" },
			ParserPlrPunished = { HDAdminMain.hdAdminCoreName, "%s must be unpunished to use that command." },
			ReceivedPM = { HDAdminMain.hdAdminCoreName, "From <b>%s</b><br/>Click to view." },
			RemovePermRank = { HDAdminMain.hdAdminCoreName, "Successfully unranked %s!" },
			BroadcastSuccessful = {
				HDAdminMain.hdAdminCoreName,
				"Broadcast successful! Your announcement will appear shortly."
			},
			BroadcastFailed = { HDAdminMain.hdAdminCoreName, "Broadcast failed to send." },
			InformPrefix = { HDAdminMain.hdAdminCoreName, "The server prefix is '%s'" },
			GetSoundSuccess = { HDAdminMain.hdAdminCoreName, "The ID of the sound playing is: %s" },
			GetSoundFail = { HDAdminMain.hdAdminCoreName, "No sound is playing!" },
			UnderControl = { HDAdminMain.hdAdminCoreName, "You're being controlled by %s!" },
			ClickToTeleport = { "Teleport", "Click to teleport to '%s' [%s]" },
			BanSuccess = {
				HDAdminMain.hdAdminCoreName,
				"Successfully banned %s! Click to view the Banland.",
				{ "ShowSpecificPage", "Admin", "Banland" }
			},
			UnBanSuccess = { HDAdminMain.hdAdminCoreName, "Successfully unbanned %s!" },
			UnBanFailure = { HDAdminMain.hdAdminCoreName, "Failed to unban %s!" },
			QualifierLimitToSelf = { HDAdminMain.hdAdminCoreName, "'%ss' can only use commands on theirself!" },
			QualifierLimitToOnePerson = {
				HDAdminMain.hdAdminCoreName,
				"'%ss' can only use commands on one person at a time!"
			},
			ScaleLimit = { HDAdminMain.hdAdminCoreName, "The ScaleLimit is %s for ranks below '%s'" },
			RequestsLimit = { HDAdminMain.hdAdminCoreName, "You're sending requests too fast!" },
			AlertFail = { HDAdminMain.hdAdminCoreName, "Alert failed to send." },
			PollFail = { HDAdminMain.hdAdminCoreName, "Poll failed to send." },
			GearBlacklist = { HDAdminMain.hdAdminCoreName, "Cannot insert gear: %s. This item has been blacklisted." },
			BanFailLength = { HDAdminMain.hdAdminCoreName, "%sBan Length must be greater than 0!" },
			BanFailVIPServer = { HDAdminMain.hdAdminCoreName, "%s'permBan' is prohibited on VIP Servers!" },
			BanFailAllServers = {
				HDAdminMain.hdAdminCoreName,
				"You do not have permission to ban players from 'all servers'."
			},
			BanFailAlreadyBanned = {
				HDAdminMain.hdAdminCoreName,
				"%sPlayer has already been banned! Proceeding anyway..."
			},
			BanFailPermission = { HDAdminMain.hdAdminCoreName, "You do not have permission to ban %s" },
			BanFailRobloxRejected = { HDAdminMain.hdAdminCoreName, "%s%s" },
			BanFailDataNotFound = { HDAdminMain.hdAdminCoreName, "%sData not found." },
			RestoreDefaultSettings = { "Settings", "Successfully restored all settings to default!" },
			CommandBarLocked = {
				HDAdminMain.hdAdminCoreName,
				"You do not have permission to use the commandBar%s! Rank required: '%s'"
			},
			FollowFail = { HDAdminMain.hdAdminCoreName, "Failed to teleport. Most likely the player left." },
			CommandLimit = { HDAdminMain.hdAdminCoreName, "The %s limit is %s for ranks below '%s'" },
			CommandLimitPerMinute = { HDAdminMain.hdAdminCoreName, "Sending commands too fast!" }
		})[p]
	end
}