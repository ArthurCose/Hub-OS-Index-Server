local JSON = require("scripts/libs/json")

---@class IndexServer.ServerInfo
---@field public_address string?
---@field name string?
---@field message string?
---@field data string?
---@field avg_popularity number?
---@field last_online number
---@field link_date number

---@class IndexServer.Data
---@field host_map table<string, string> event.address -> host
---@field warp_map table<string, string> warp name -> host
---@field server_info_map table<string, IndexServer.ServerInfo> host -> ServerInfo
---@field online_count_map table<string, number> host -> number
---@field active_servers string[] list of hosts, sorted by player count + popularity
local Data = {
  host_map = {},
  warp_map = {},
  server_info_map = {},
  online_count_map = {},
  active_servers = {},
}

local save_loaded = false

---Returns a list of previously connected servers
---@return Net.Promise<string[]>
function Data.reload()
  return Async.create_scope(function()
    local data = Async.await(Async.read_file(SAVE_PATH))

    save_loaded = true

    if not data or #data == 0 then
      return {}
    end

    local json = JSON.decode(data)
    Data.server_info_map = json.servers

    return json.active_servers
  end)
end

function Data.save()
  if save_loaded then
    Async.write_file(SAVE_PATH, JSON.encode({
      active_servers = Data.active_servers,
      servers = Data.server_info_map,
    }))
  end
end

function Data.update_server_list()
  local time = os.time()
  Data.active_servers = {}
  local latest_server = nil
  local latest_link_date = 0

  for key, info in pairs(Data.server_info_map) do
    if info.last_online < time - SERVER_EXPIRATION then
      -- server tracking expired
      Data.server_info_map[key] = nil
    elseif info.last_online > time - EXPECTED_POLL_RATE * 1.5 then
      -- server online
      Data.active_servers[#Data.active_servers + 1] = key

      if info.link_date > latest_link_date then
        latest_link_date = info.link_date
        latest_server = key
      end
    else
      -- drop online count as the server itself is considered offline
      Data.online_count_map[key] = nil
    end
  end

  if #Data.active_servers == 0 then
    -- no servers online
    Data.warp_map = {}
    return
  end

  -- update popularity ranking
  for _, key in ipairs(Data.active_servers) do
    local online_count = Data.online_count_map[key]

    local info = Data.server_info_map[key]
    info.avg_popularity = (info.avg_popularity or 0) + online_count
    info.avg_popularity = info.avg_popularity * 0.5
  end

  -- update active server warps
  table.sort(Data.active_servers, function(a, b)
    -- prioritize online
    local count_a = Data.online_count_map[a]
    local count_b = Data.online_count_map[b]

    if count_a ~= count_b then
      return count_a > count_b
    end

    -- fallback to avg popularity, should help keep links stable when reloading the server
    local popularity_a = Data.server_info_map[a].avg_popularity or 0
    local popularity_b = Data.server_info_map[b].avg_popularity or 0

    return popularity_a > popularity_b
  end)

  local i = 1

  for _, name in ipairs(ACTIVE_SERVER_WARP_NAMES) do
    Data.warp_map[name] = Data.active_servers[i]
    i = i + 1
  end

  -- update newest server warp
  Data.warp_map[NEWEST_SERVER_WARP_NAME] = latest_server
end

---@type IndexServer.Data
return Data
