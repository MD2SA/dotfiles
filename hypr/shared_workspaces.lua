local slots = 10
local monitorWorkspaces = o.workspaces

if monitorWorkspaces then
  monitorWorkspaces.reconcile = function() end
end

local M = {}

function M.step(delta)
  local active = hl.get_active_workspace()
  local current = active and tonumber(active.id) or 1
  local target = ((current - 1 + delta) % slots) + 1
  hl.dispatch(hl.dsp.focus({ workspace = tostring(target) }))
end

o.shared_workspaces = M

local function compact()
  local occupied = {}
  local overflow = {}

  for _, workspace in ipairs(hl.get_workspaces()) do
    local id = tonumber(workspace.id)
    if id and id > 0 and not workspace.special then
      if id <= slots then occupied[id] = true
      else overflow[#overflow + 1] = workspace end
    end
  end

  table.sort(overflow, function(left, right) return left.id < right.id end)

  for _, workspace in ipairs(overflow) do
    local target
    for id = 1, slots do
      if not occupied[id] then
        target = id
        break
      end
    end
    if not target then return end
    occupied[target] = true
    hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(workspace.id), id = target }))
  end
end

hl.on("hyprland.start", compact)
hl.on("config.reloaded", compact)
hl.on("workspace.created", function(workspace)
  if workspace and tonumber(workspace.id) and tonumber(workspace.id) > slots then
    hl.timer(compact, { type = "oneshot", timeout = 1 })
  end
end)

return M
