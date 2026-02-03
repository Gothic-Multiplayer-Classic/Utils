LOG_INFO('[Dev][Client] zeditor.lua initialized.')

local fonts = {
	"FONT_OLD_10_WHITE_HI.TGA",
	"FONT_OLD_10_WHITE.TGA",
	"FONT_OLD_20_WHITE.TGA",
	"FONT_OLD_20_WHITE_HI.TGA",
	"FONT_10_BOOK.TGA",
	"FONT_10_BOOK_HI.TGA",
	"FONT_20_BOOK.TGA",
	"FONT_20_BOOK_HI.TGA",
	"FONT_DEFAULT.TGA"
}

local textures = {
	"FRAME_GMPA.TGA",
	"DLG_CONVERSATION.TGA",
	"MENU_CHOICE_BACK.TGA",
	"PROGRESS.TGA",
	"CONSOLE.TGA",
	"SAVING.TGA",
	"INV_SLOT_FOCUS.TGA",
	"BOOK_BROWN_L.TGA",
	"LETTERS.TGA",
	"FOCUS_HIGHLIGHT.TGA",
	"MENU_MASKE.TGA",
	"MENU_GOTHIC.TGA",
	"MENU_INGAME.TGA",
	"OREHIGHLIGHT.TGA"
}

local editorActive = false
local currentDrawIndex = nil
local currentTextureIndex = nil
local selectionType = nil
local moveStep = 4
local resizeStep = 6

local draws = {}
local texturesState = {}

local timers = {}
local keysHeld = {}
local dragState = nil
local statusText = "Status: idle"

local hud = {
	title = nil,
	lines = {}
}

local function triggerServerFunc(funcName, ...)
	local source = heroId
	return triggerServerEvent("rpc:" .. funcName, source, ...)
end

local function normalizeColor(color)
	if type(color) == "table" then
		return color.r or 255, color.g or 255, color.b or 255
	end
	return 255, 255, 255
end

local function getPositionPx(draw)
	local pos = draw:getPositionPx()
	return pos.x or 0, pos.y or 0
end

local function getSizePx(texture)
	local size = texture:getSizePx()
	return size.width or 0, size.height or 0
end

local function getRectPx(texture)
	local rect = texture:getRectPx()
	return rect.width or 0, rect.height or 0
end

local function clearTimers()
	for _, timerId in pairs(timers) do
		if timerId then
			killTimer(timerId)
		end
	end
	timers = {}
end

local function setHudVisible(visible)
	if not hud.title then
		return
	end
	hud.title:setVisible(visible)
	for _, line in ipairs(hud.lines) do
		line:setVisible(visible)
	end
end

local function updateHud()
	if not hud.title then
		return
	end

	local drawInfo = "none"
	if currentDrawIndex and draws[currentDrawIndex] then
		local entry = draws[currentDrawIndex]
		drawInfo = string.format("#%d \"%s\"", currentDrawIndex, entry.text)
	end

	local textureInfo = "none"
	if currentTextureIndex and texturesState[currentTextureIndex] then
		local entry = texturesState[currentTextureIndex]
		textureInfo = string.format("#%d %s", currentTextureIndex, entry.file)
	end

	local selectionInfo = selectionType or "none"
	local lines = {
		string.format("Selection: %s", selectionInfo),
		string.format("Draw: %s", drawInfo),
		string.format("Texture: %s", textureInfo),
		"F2: New Draw | F3: New Texture | Del: Delete Selected",
		"Click/Drag: Select + Move | Tab: Cycle",
		"Arrows: Nudge Draw | IJKL: Nudge Texture",
		"Z/X: Width -/+ | Y/H: Height -/+",
		"PgUp/PgDn: Cycle Font | Home/End: Cycle Texture",
		"F6: Save | F7: Load | F5: Toggle Editor",
		statusText
	}

	for index, line in ipairs(hud.lines) do
		line:setText(lines[index] or "")
	end
end

local function ensureHud()
	if hud.title then
		return
	end

	hud.title = Draw.new(0, 0, "ZEditor")
	hud.title:setPositionPx(20, 20)
	hud.title:setFont("FONT_OLD_20_WHITE_HI.TGA")
	hud.title:setColor(255, 200, 80)
	hud.title:setAlpha(255)
	hud.title:setVisible(false)

	local y = 50
	for i = 1, 10 do
		local line = Draw.new(0, 0, "")
		line:setPositionPx(20, y)
		line:setFont("FONT_OLD_10_WHITE.TGA")
		line:setColor(230, 230, 230)
		line:setAlpha(255)
		line:setVisible(false)
		hud.lines[i] = line
		y = y + 18
	end
end

local function createDrawEntry(text, font, r, g, b)
	local draw = Draw.new(0, 0, text)
	draw:setPositionPx(200, 200)
	draw:setFont(font)
	draw:setColor(r, g, b)
	draw:setAlpha(255)
	draw:setVisible(true)

	table.insert(draws, {
		draw = draw,
		text = text,
		font = font,
		color = { r = r, g = g, b = b },
		alpha = 255
	})
	currentDrawIndex = #draws
	selectionType = "draw"
	updateHud()
end

local function createTextureEntry(file)
	local texture = Texture.new(0, 0, 256, 256, file)
	texture:setPositionPx(400, 200)
	texture:setSizePx(256, 256)
	texture:setRectPx(0, 0, 256, 256)
	texture:setColor(255, 255, 255)
	texture:setAlpha(255)
	texture:setVisible(true)

	table.insert(texturesState, {
		texture = texture,
		file = file,
		color = { r = 255, g = 255, b = 255 },
		alpha = 255
	})
	currentTextureIndex = #texturesState
	selectionType = "texture"
	updateHud()
end

local function removeCurrentDraw()
	if not currentDrawIndex or not draws[currentDrawIndex] then
		return
	end
	local entry = draws[currentDrawIndex]
	entry.draw:setVisible(false)
	entry.draw = nil
	table.remove(draws, currentDrawIndex)
	if #draws == 0 then
		currentDrawIndex = nil
	else
		currentDrawIndex = math.min(currentDrawIndex, #draws)
	end
	if selectionType == "draw" then
		selectionType = currentDrawIndex and "draw" or nil
	end
	updateHud()
end

local function removeCurrentTexture()
	if not currentTextureIndex or not texturesState[currentTextureIndex] then
		return
	end
	local entry = texturesState[currentTextureIndex]
	entry.texture:setVisible(false)
	entry.texture = nil
	table.remove(texturesState, currentTextureIndex)
	if #texturesState == 0 then
		currentTextureIndex = nil
	else
		currentTextureIndex = math.min(currentTextureIndex, #texturesState)
	end
	if selectionType == "texture" then
		selectionType = currentTextureIndex and "texture" or nil
	end
	updateHud()
end

local function moveDraw(dx, dy)
	if not currentDrawIndex or not draws[currentDrawIndex] then
		return
	end
	local entry = draws[currentDrawIndex]
	local x, y = getPositionPx(entry.draw)
	entry.draw:setPositionPx(x + dx, y + dy)
end

local function moveTexture(dx, dy)
	if not currentTextureIndex or not texturesState[currentTextureIndex] then
		return
	end
	local entry = texturesState[currentTextureIndex]
	local x, y = getPositionPx(entry.texture)
	entry.texture:setPositionPx(x + dx, y + dy)
end

local function resizeTexture(dw, dh)
	if not currentTextureIndex or not texturesState[currentTextureIndex] then
		return
	end
	local entry = texturesState[currentTextureIndex]
	local w, h = getSizePx(entry.texture)
	local nextW = math.max(1, w + dw)
	local nextH = math.max(1, h + dh)
	entry.texture:setSizePx(nextW, nextH)
	entry.texture:setRectPx(0, 0, nextW, nextH)
end

local function cycleFont(step)
	if not currentDrawIndex or not draws[currentDrawIndex] then
		return
	end
	local entry = draws[currentDrawIndex]
	local index = 1
	for i, name in ipairs(fonts) do
		if name == entry.font then
			index = i
			break
		end
	end
	index = index + step
	if index < 1 then
		index = #fonts
	elseif index > #fonts then
		index = 1
	end
	entry.font = fonts[index]
	entry.draw:setFont(entry.font)
	updateHud()
end

local function cycleTexture(step)
	if not currentTextureIndex or not texturesState[currentTextureIndex] then
		return
	end
	local entry = texturesState[currentTextureIndex]
	local index = 1
	for i, name in ipairs(textures) do
		if name == entry.file then
			index = i
			break
		end
	end
	index = index + step
	if index < 1 then
		index = #textures
	elseif index > #textures then
		index = 1
	end
	entry.file = textures[index]
	entry.texture:setFile(entry.file)
	updateHud()
end

local function buildPayload()
	local payload = {
		draws = {},
		textures = {}
	}

	for _, entry in ipairs(draws) do
		if entry.draw then
			local x, y = getPositionPx(entry.draw)
			local r, g, b = normalizeColor(entry.draw:getColor())
			table.insert(payload.draws, {
				text = entry.draw:getText(),
				font = entry.draw:getFont(),
				position = { x = x, y = y },
				color = { r = r, g = g, b = b },
				alpha = entry.draw:getAlpha()
			})
		end
	end

	for _, entry in ipairs(texturesState) do
		if entry.texture then
			local x, y = getPositionPx(entry.texture)
			local w, h = getSizePx(entry.texture)
			local rectW, rectH = getRectPx(entry.texture)
			local r, g, b = normalizeColor(entry.texture:getColor())
			table.insert(payload.textures, {
				file = entry.texture:getFile(),
				position = { x = x, y = y },
				size = { w = w, h = h },
				rect = { w = rectW, h = rectH },
				color = { r = r, g = g, b = b },
				alpha = entry.texture:getAlpha()
			})
		end
	end

	return payload
end

local function applyPayload(payload)
	for _, entry in ipairs(draws) do
		if entry.draw then
			entry.draw:setVisible(false)
		end
	end
	for _, entry in ipairs(texturesState) do
		if entry.texture then
			entry.texture:setVisible(false)
		end
	end

	draws = {}
	texturesState = {}
	currentDrawIndex = nil
	currentTextureIndex = nil

	if not payload then
		updateHud()
		return
	end

	for _, drawData in ipairs(payload.draws or {}) do
		local draw = Draw.new(0, 0, drawData.text or "")
		draw:setPositionPx(drawData.position.x or 0, drawData.position.y or 0)
		draw:setFont(drawData.font or fonts[1])
		local color = drawData.color or {}
		draw:setColor(color.r or 255, color.g or 255, color.b or 255)
		draw:setAlpha(drawData.alpha or 255)
		draw:setVisible(true)

		table.insert(draws, {
			draw = draw,
			text = drawData.text or "",
			font = drawData.font or fonts[1],
			color = { r = color.r or 255, g = color.g or 255, b = color.b or 255 },
			alpha = drawData.alpha or 255
		})
	end

	for _, texData in ipairs(payload.textures or {}) do
		local file = texData.file or textures[1]
		local texture = Texture.new(0, 0, 256, 256, file)
		local pos = texData.position or {}
		local size = texData.size or {}
		local rect = texData.rect or {}
		texture:setPositionPx(pos.x or 0, pos.y or 0)
		texture:setSizePx(size.w or 256, size.h or 256)
		texture:setRectPx(0, 0, rect.w or (size.w or 256), rect.h or (size.h or 256))
		local color = texData.color or {}
		texture:setColor(color.r or 255, color.g or 255, color.b or 255)
		texture:setAlpha(texData.alpha or 255)
		texture:setVisible(true)

		table.insert(texturesState, {
			texture = texture,
			file = file,
			color = { r = color.r or 255, g = color.g or 255, b = color.b or 255 },
			alpha = texData.alpha or 255
		})
	end

	currentDrawIndex = #draws > 0 and 1 or nil
	currentTextureIndex = #texturesState > 0 and 1 or nil
	if currentDrawIndex then
		selectionType = "draw"
	elseif currentTextureIndex then
		selectionType = "texture"
	else
		selectionType = nil
	end
	updateHud()
end

local function toggleEditor()
	editorActive = not editorActive
	ensureHud()
	setHudVisible(editorActive)
	setCursorVisible(editorActive)
	if editorActive then
		setCursorTxt("DEFAULT.TGA")
		setCursorSizePx(24, 24)
		updateHud()
	else
		clearTimers()
		keysHeld = {}
		dragState = nil
	end
end

addEvent("zeditor:load", true)
addEventHandler("zeditor:load", function(projectName, payload)
	statusText = string.format("Loaded project '%s'", projectName or "default")
	applyPayload(payload)
end)

addEvent("zeditor:saveResult", true)
addEventHandler("zeditor:saveResult", function(projectName, entryName, success)
	local displayName = projectName or "default"
	if success then
		if entryName and entryName ~= "" then
			statusText = string.format("Saved '%s' (%s)", displayName, entryName)
		else
			statusText = string.format("Saved project '%s'", displayName)
		end
	else
		statusText = string.format("Save failed for '%s'", displayName)
	end
	updateHud()
end)

local function selectByCursor(cursorX, cursorY)
	local selectedTexture = nil
	for i = #texturesState, 1, -1 do
		local entry = texturesState[i]
		if entry.texture then
			local x, y = getPositionPx(entry.texture)
			local w, h = getSizePx(entry.texture)
			if cursorX >= x and cursorX <= x + w and cursorY >= y and cursorY <= y + h then
				selectedTexture = i
				break
			end
		end
	end

	if selectedTexture then
		currentTextureIndex = selectedTexture
		selectionType = "texture"
		updateHud()
		return
	end

	local bestDraw = nil
	local bestDistance = 1e9
	for i = #draws, 1, -1 do
		local entry = draws[i]
		if entry.draw then
			local x, y = getPositionPx(entry.draw)
			local width = math.max(40, (#entry.draw:getText()) * 8)
			local height = 20
			local within = cursorX >= x and cursorX <= x + width and cursorY >= y and cursorY <= y + height
			if within then
				local dx = cursorX - x
				local dy = cursorY - y
				local dist = dx * dx + dy * dy
				if dist < bestDistance then
					bestDistance = dist
					bestDraw = i
				end
			end
		end
	end

	if bestDraw then
		currentDrawIndex = bestDraw
		selectionType = "draw"
		updateHud()
	end
end

addEventHandler("onMouseDown", function(button)
	if not editorActive then
		return
	end

	if button == MOUSE_BUTTONLEFT then
		local cursor = getCursorPositionPx()
		local cursorX = cursor.x or 0
		local cursorY = cursor.y or 0
		selectByCursor(cursorX, cursorY)
		if selectionType == "texture" and currentTextureIndex and texturesState[currentTextureIndex] then
			local entry = texturesState[currentTextureIndex]
			local x, y = getPositionPx(entry.texture)
			dragState = { type = "texture", index = currentTextureIndex, offsetX = cursorX - x, offsetY = cursorY - y }
		elseif selectionType == "draw" and currentDrawIndex and draws[currentDrawIndex] then
			local entry = draws[currentDrawIndex]
			local x, y = getPositionPx(entry.draw)
			dragState = { type = "draw", index = currentDrawIndex, offsetX = cursorX - x, offsetY = cursorY - y }
		end
	end
end)

addEventHandler("onMouseUp", function(button)
	if not editorActive then
		return
	end
	if button == MOUSE_BUTTONLEFT then
		dragState = nil
	end
end)

addEventHandler("onMouseMove", function(dx, dy)
	if not editorActive or not dragState then
		return
	end
	local cursor = getCursorPositionPx()
	local cursorX = cursor.x or 0
	local cursorY = cursor.y or 0
	if dragState.type == "draw" and draws[dragState.index] then
		local entry = draws[dragState.index]
		entry.draw:setPositionPx(cursorX - dragState.offsetX, cursorY - dragState.offsetY)
	elseif dragState.type == "texture" and texturesState[dragState.index] then
		local entry = texturesState[dragState.index]
		entry.texture:setPositionPx(cursorX - dragState.offsetX, cursorY - dragState.offsetY)
	end
end)

addEventHandler("onKeyDown", function(key)
	if key == KEY_F5 then
		toggleEditor()
		return
	end

	if not editorActive then
		return
	end

	if key == KEY_F2 then
		createDrawEntry("New Draw", fonts[1], 255, 255, 255)
	elseif key == KEY_F3 then
		createTextureEntry(textures[1])
	elseif key == KEY_DELETE then
		if selectionType == "draw" then
			removeCurrentDraw()
		elseif selectionType == "texture" then
			removeCurrentTexture()
		end
	elseif key == KEY_TAB then
		if #draws > 0 or #texturesState > 0 then
			if selectionType == "draw" and #texturesState > 0 then
				selectionType = "texture"
			elseif selectionType == "texture" and #draws > 0 then
				selectionType = "draw"
			elseif selectionType == nil and #draws > 0 then
				selectionType = "draw"
			elseif selectionType == nil and #texturesState > 0 then
				selectionType = "texture"
			end
			if selectionType == "draw" and #draws > 0 then
				currentDrawIndex = (currentDrawIndex or 0) + 1
				if currentDrawIndex > #draws then
					currentDrawIndex = 1
				end
			elseif selectionType == "texture" and #texturesState > 0 then
				currentTextureIndex = (currentTextureIndex or 0) + 1
				if currentTextureIndex > #texturesState then
					currentTextureIndex = 1
				end
			end
			updateHud()
		end
	elseif key == KEY_PAGEUP then
		cycleFont(1)
	elseif key == KEY_PAGEDOWN then
		cycleFont(-1)
	elseif key == KEY_HOME then
		cycleTexture(1)
	elseif key == KEY_END then
		cycleTexture(-1)
	elseif key == KEY_F6 then
		triggerServerFunc("zeditorSave", "default", buildPayload())
	elseif key == KEY_F7 then
		triggerServerFunc("zeditorLoad", "default")
	end

	keysHeld[key] = true
end)

addEventHandler("onKeyUp", function(key)
	if not editorActive then
		return
	end
	keysHeld[key] = nil
end)

addEventHandler("onRender", function()
	if not editorActive then
		return
	end

	if selectionType == "draw" then
		if keysHeld[KEY_LEFT] then
			moveDraw(-moveStep, 0)
		end
		if keysHeld[KEY_RIGHT] then
			moveDraw(moveStep, 0)
		end
		if keysHeld[KEY_UP] then
			moveDraw(0, -moveStep)
		end
		if keysHeld[KEY_DOWN] then
			moveDraw(0, moveStep)
		end
	end

	if selectionType == "texture" then
		if keysHeld[KEY_I] then
			moveTexture(0, -moveStep)
		end
		if keysHeld[KEY_K] then
			moveTexture(0, moveStep)
		end
		if keysHeld[KEY_J] then
			moveTexture(-moveStep, 0)
		end
		if keysHeld[KEY_L] then
			moveTexture(moveStep, 0)
		end
		if keysHeld[KEY_Z] then
			resizeTexture(-resizeStep, 0)
		end
		if keysHeld[KEY_X] then
			resizeTexture(resizeStep, 0)
		end
		if keysHeld[KEY_Y] then
			resizeTexture(0, -resizeStep)
		end
		if keysHeld[KEY_H] then
			resizeTexture(0, resizeStep)
		end
	end
end)

addEventHandler("onExit", function()
	clearTimers()
	setHudVisible(false)
	setCursorVisible(false)
	keysHeld = {}
	dragState = nil
end)
