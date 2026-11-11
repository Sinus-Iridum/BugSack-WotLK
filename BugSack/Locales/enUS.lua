local L = LibStub("AceLocale-3.0"):NewLocale("BugSack", "enUS", true)
if not L then return end

-- Common
L["You have no bugs, yay!"] = true

-- BugSack window
L["Next >"] = true
L["< Previous"] = true
L["All bugs"] = true
L["Current session"] = true
L["Previous session"] = true
L["Ignore error"] = true
L["Send bugs"] = true
L["Today"] = true
L["Sent by %s (%s)"] = true
L["Local (%s)"] = true

L["Send"] = true
L["Send all bugs from the currently viewed session (%d) in the sack to the player specified below."] = true

-- Options
L["Auto popup"] = true
L.autoDesc = "Makes the BugSack open automatically when an error is encountered."
L["Chatframe output"] = true
L.chatFrameDesc = "Prints a reminder to the chat frame when an error is encountered. Doesn't print the whole error, just a reminder!"
L["Sound"] = true
L["Enable sound"] = true
L.soundEnabledDesc = "Enables or disables BugSack's error notification sound. Your selected sound is retained when this is disabled."
L["Notification sound"] = true
L["None"] = true
L["Mute"] = true
L.muteDesc = "Prevents BugSack from playing the notification sound when a bug is detected."
L["Filter addon mistakes"] = true
L.filterDesc = "Controls whether BugGrabber registers for ADDON_ACTION_BLOCKED and ADDON_ACTION_FORBIDDEN notifications. These occur when an addon attempts an action the game's protected-interface system does not permit, often because the action is protected, tainted, or attempted during combat. When enabled, new notifications of these two types are not captured. Previously recorded entries are not deleted. Ordinary Lua runtime errors are still captured. This does not fix the offending addon or prevent it from attempting the action."
L["Throttle at excessive amount"] = true
L.throttleDesc = "Pauses error capture when the number of errors exceeds the configured errors-per-second threshold. This protects the game from addon error loops that can flood the error handler and make the client unresponsive. Capture resumes automatically after the configured delay."
L["Errors per second"] = true
L.thresholdDesc = "Number of captured errors in a one-second interval that triggers the automatic pause."
L["Resume after (seconds)"] = true
L.resumeDesc = "How many seconds BugGrabber waits before automatically resuming error capture after throttling. Enter a positive whole number up to 2,147,483,647; for example, 1 resumes after one second."
L["Ignore error"] = true
L["Search"] = true
L["Close search"] = true
L["Search current section"] = "Search the currently selected section. The search checks the captured error message, stack trace and locals."
L["Report"] = true
L["Diagnostic report"] = true
L["Diagnostic report tooltip"] = "Build a report containing client information, addon versions, the error, stack trace and captured locals."
L["Press Ctrl+C to copy the selected report text. WoW does not allow addons to write directly to the clipboard."] = true
L["Review the report before sharing; captured locals may contain personal or account-specific data."] = true
L["Select all"] = true
L["Close"] = true
L["No matching errors found."] = true
L["Manage ignored errors"] = true
L["Ignored errors"] = true
L["No ignored errors"] = true
L["Remove"] = true
L["Keep ignored errors on wipe"] = true
L.keepIgnoredDesc = "When enabled, Wipe saved bugs also preserves the captured error records that match your ignore list. The ignore rules themselves are always retained. Disable this if you want wiping to remove ignored records too."
L["Save errors"] = true
L.saveDesc = "Saves the bugs in the database. If this is off, bugs will not persist in the sack from session to session."
L["Limit"] = true
L["Wipe saved bugs"] = true
L.wipeDesc = "Exterminates all stored bugs from the database."
L["Minimap icon"] = true
L.minimapDesc = "Shows the BugSack icon around your minimap."

-- Chat messages
L["You've received %d bugs from %s."] = true
L["%d bugs have been sent to %s. He must have BugSack to be able to examine them."] = true
L["All stored bugs have been exterminated painfully."] = true
L["Wiped stored bugs; preserved %d ignored error records."] = true
L["There's a bug in your soup!"] = true

-- LDB
L["|cffeda55fClick|r to open BugSack with the last bug. |cffeda55fShift-Click|r to reload the user interface. |cffeda55fAlt-Click|r to clear the sack."] = true
L["Minimap icon"] = true
L["Toggle the minimap icon."] = true

