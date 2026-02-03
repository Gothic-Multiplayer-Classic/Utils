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

addEvent("rpc:zeditorSave", true)
addEventHandler("rpc:zeditorSave", function(playerId, projectName, payload)
	local file = getProjectFile()
	if not file then
		LOG_WARN("[ZEditor] Failed to open JSON storage.")
		return
	end

	local key = resolveProjectKey(playerId, projectName)
	file:setItem(key, payload or {})
	triggerClientEvent(playerId, "zeditor:saveResult", nil, projectName, true)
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
