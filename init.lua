-- pvp_areas
-- Original   : Copyright 2016 James Stevenson (everamzah)
-- Additional : Copyright Tai Kedzierski (DuCake)
-- LGPL v2.1+

local pvp_areas_modname = minetest.get_current_modname()
local mod_storage = minetest.get_mod_storage()

local hasareasmod = minetest.get_modpath("areas")

-- The settings object
local settings = {}
if minetest.settings then
	settings = minetest.settings
else
	--- Function to retrieve a setting value.
	--
	-- @function settings:get
	-- @param setting **string** setting name
	-- @return String value of setting
	function settings:get(setting)
		return minetest.setting_get(setting)
	end

	--- Function to retrieve a boolean setting value.
	--
	-- @function settings:get_bool
	-- @param setting **string** setting name
	-- @return **bool**: True if setting is enabled
	function settings:get_bool(setting)
		return minetest.setting_getbool(setting)
	end
end

local safemode = settings:get_bool("pvp_areas.safemode") or false
local area_label = settings:get("pvp_areas.label") or "Defined area."
-- if false Mob does Damage
local mobsDoNoDamage = false

local pvp_areas = {}
local pvp_areas_players = {}

local pvp_default = minetest.is_yes(settings:get_bool("pvp_areas.enable_pvp"))
minetest.log("action", "[" .. pvp_areas_modname .. "] PvP by Default: " .. tostring(pvp_default))

-- Загрузка данных из ModStorage
local function load_pvp_areas()
	local data = mod_storage:get_string("pvp_areas")
	if data and data ~= "" then
		pvp_areas = minetest.deserialize(data) or {}
	end
	minetest.log("action", "[" .. pvp_areas_modname .. "] Loaded " .. #pvp_areas .. " PvP areas from ModStorage")
end

-- Сохранение данных в ModStorage
local function save_pvp_areas()
	mod_storage:set_string("pvp_areas", minetest.serialize(pvp_areas))
end

-- Проверка позиции на нахождение в PvP зоне
local function is_in_pvp_area(pos)
	for _, area in ipairs(pvp_areas) do
		if pos.x >= area.min.x and pos.x <= area.max.x and
		   pos.y >= area.min.y and pos.y <= area.max.y and
		   pos.z >= area.min.z and pos.z <= area.max.z then
			return true
		end
	end
	return false
end

-- Получение всех зон для позиции (для совместимости)
local function get_areas_for_pos(pos)
	local result = {}
	for i, area in ipairs(pvp_areas) do
		if pos.x >= area.min.x and pos.x <= area.max.x and
		   pos.y >= area.min.y and pos.y <= area.max.y and
		   pos.z >= area.min.z and pos.z <= area.max.z then
			result[i] = area
		end
	end
	return result
end

local function areas_entity(pos,num)
	if hasareasmod then
		local obj = minetest.add_entity(pos, "areas:pos"..tostring(num))
		local ent = obj:get_luaentity()
		ent.active = true
	end
end

-- Загружаем данные при старте
load_pvp_areas()

-- Register privilege and chat command.
minetest.register_privilege("pvp_areas_admin", "Can set and remove PvP areas.")

minetest.register_chatcommand("pvp_areas", {
	description = "Mark and set areas for PvP.",
	params = "<pos1> <pos2> <set> <remove>",
	privs = "pvp_areas_admin",
	func = function(name, param)
		local pos = vector.round(minetest.get_player_by_name(name):get_pos())
		if param == "pos1" then
			if not pvp_areas_players[name] then
				pvp_areas_players[name] = {pos1 = pos}
			else
				pvp_areas_players[name].pos1 = pos
			end
			minetest.chat_send_player(name, "Position 1: " .. minetest.pos_to_string(pos))
		elseif param == "pos2" then
			if not pvp_areas_players[name] then
				pvp_areas_players[name] = {pos2 = pos}
			else
				pvp_areas_players[name].pos2 = pos
			end
			minetest.chat_send_player(name, "Position 2: " .. minetest.pos_to_string(pos))
		elseif param == "set" then
			if not pvp_areas_players[name] or not pvp_areas_players[name].pos1 then
				minetest.chat_send_player(name, "Position 1 missing, use \"/pvp_areas pos1\" to set.")
			elseif not pvp_areas_players[name].pos2 then
				minetest.chat_send_player(name, "Position 2 missing, use \"/pvp_areas pos2\" to set.")
			else
				local pos1 = pvp_areas_players[name].pos1
				local pos2 = pvp_areas_players[name].pos2
				local min_pos = {
					x = math.min(pos1.x, pos2.x),
					y = math.min(pos1.y, pos2.y),
					z = math.min(pos1.z, pos2.z)
				}
				local max_pos = {
					x = math.max(pos1.x, pos2.x),
					y = math.max(pos1.y, pos2.y),
					z = math.max(pos1.z, pos2.z)
				}

				table.insert(pvp_areas, {
					min = min_pos,
					max = max_pos,
					id = #pvp_areas + 1
				})

				save_pvp_areas()
				pvp_areas_players[name] = nil
				minetest.chat_send_player(name, "Area set (ID: " .. #pvp_areas .. ").")
			end
		elseif param:sub(1, 6) == "remove" then
			local n = tonumber(param:sub(8, -1))
			if n and n >= 1 and n <= #pvp_areas then
				table.remove(pvp_areas, n)
				-- Обновляем ID оставшихся зон
				for i = n, #pvp_areas do
					pvp_areas[i].id = i
				end
				save_pvp_areas()
				minetest.chat_send_player(name, "Removed area " .. tostring(n))
			else
				minetest.chat_send_player(name, "Invalid argument. You must enter a valid area identifier (1-" .. #pvp_areas .. ").")
			end
		elseif param == "list" then
			if #pvp_areas == 0 then
				minetest.chat_send_player(name, "No PvP areas defined.")
			else
				for i, area in ipairs(pvp_areas) do
					minetest.chat_send_player(name, i .. ": " ..
							minetest.pos_to_string(area.min) .. " - " ..
							minetest.pos_to_string(area.max))
				end
			end
		elseif param ~= "" then
			minetest.chat_send_player(name, "Invalid usage. Available commands:")
			minetest.chat_send_player(name, "  /pvp_areas pos1 - Set position 1")
			minetest.chat_send_player(name, "  /pvp_areas pos2 - Set position 2")
			minetest.chat_send_player(name, "  /pvp_areas set - Create area from positions")
			minetest.chat_send_player(name, "  /pvp_areas remove <id> - Remove area")
			minetest.chat_send_player(name, "  /pvp_areas list - List all areas")
		else
			minetest.chat_send_player(name, "Type /pvp_areas list to see all areas or /help pvp_areas for command help.")
		end
	end
})

local KILL_NO = true
local KILL_OK = false

local AREA_ACTIVATE = KILL_OK
local AREA_NOACTIVATE = KILL_NO

local safemodeToString = "FALSE"
if safemode then
	AREA_ACTIVATE = KILL_NO
	AREA_NOACTIVATE = KILL_OK
	safemodeToString = "TRUE"
end

-- Register punchplayer callback.
minetest.register_on_punchplayer(function(player, hitter, time_from_last_punch, tool_capabilities, dir, damage)
	local isPlayer = hitter:is_player()

	if not isPlayer then
		return mobsDoNoDamage -- если это моб, то возвращаем настройку урона
	end

	local player_pos = player:get_pos()
	if is_in_pvp_area(player_pos) then
		return AREA_ACTIVATE
	end

	return AREA_NOACTIVATE
end)

if hasareasmod then
	if areas.registerHudHandler then
		local function advertise_nokillzone(pos, list)
			if is_in_pvp_area(pos) then
				table.insert(list, {
					id = "PvP Control Area",
					name = area_label,
				})
			end
		end

		areas:registerHudHandler(advertise_nokillzone)
	else
		minetest.log("info","Your version of `areas` does not support registering hud handlers.")
	end
end

-- Отладочная команда для проверки зон
minetest.register_chatcommand("pvp_test", {
	description = "Test if current position is in PvP area",
	func = function(name)
		local pos = minetest.get_player_by_name(name):get_pos()
		if is_in_pvp_area(pos) then
			minetest.chat_send_player(name, "You are in a PvP area!")
		else
			minetest.chat_send_player(name, "You are NOT in a PvP area.")
		end
		return true
	end
})
