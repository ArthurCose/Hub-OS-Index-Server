require("scripts/index/executes/constants")
require("scripts/index/executes/guide")
require("scripts/index/executes/ampstrs")
require("scripts/index/executes/random_warp")
require("scripts/index/executes/comm")

local index_data = require("scripts/index/data")
local update_warps = require("scripts/index/update_warps")

local function update_loop()
  Async.sleep(EXPECTED_POLL_RATE).and_then(update_loop)

  index_data.update_server_list()
  update_warps()
  index_data.save()
end

index_data.reload().and_then(function(previously_connected)
  -- see if the previously active servers are still up
  for _, address in ipairs(previously_connected) do
    Async.message_server(address, "index_request:register")
  end

  -- give 5s for a response then restart the update loop
  Async.sleep(5).and_then(update_loop)
end)
