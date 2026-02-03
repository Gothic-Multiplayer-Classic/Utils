LOG_INFO('[Dev][Server] zeditor.lua initialized.')

local function resolveProjectKey(playerId, projectName)
	local name = projectName
	if not name or name == "" then
		name = "default"
	end
	return string.format("%d:%s", playerId, name)
end

local function getProjectFile()
	return JSON("zeditor/projects.json")
end
local function getHistoryKey(playerId, projectName)
	return string.format("%s:history", resolveProjectKey(playerId, projectName))
end

addEvent("rpc:zeditorSave", true)
addEventHandler("rpc:zeditorSave", function(playerId, projectName, payload)
	local file = getProjectFile()
	if not file then
		LOG_WARN("[ZEditor] Failed to open JSON storage.")
		return
	end

	local displayName = projectName
	if not displayName or displayName == "" then
		displayName = "default"
	end
	local key = resolveProjectKey(playerId, displayName)
	local safePayload = payload or {}
	file:setItem(key, safePayload)

	local historyKey = getHistoryKey(playerId, displayName)
	local history = file:getItem(historyKey) or {}
	local stamp = os.date("%Y%m%d-%H%M%S")
	local entryName = string.format("%s-%s", displayName, stamp)
	table.insert(history, {
		name = entryName,
		saved_at = stamp,
		payload = safePayload
	})
	file:setItem(historyKey, history)
	triggerClientEvent(playerId, "zeditor:saveResult", nil, displayName, entryName, true)
end)

addEvent("rpc:zeditorLoad", true)
addEventHandler("rpc:zeditorLoad", function(playerId, projectName)
	local file = getProjectFile()
	local payload = nil
	if file then
		local key = resolveProjectKey(playerId, projectName)
		payload = file:getItem(key)
	end
	triggerClientEvent(playerId, "zeditor:load", nil, projectName, payload)
end)
