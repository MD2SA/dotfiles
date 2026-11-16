local slots = 10
local monitorWorkspaces = o.workspaces

if monitorWorkspaces then
  monitorWorkspaces.reconcile = function() end
end

local M = {}

-- Workspaces that actually hold something (a window) and aren't special.
local function occupied_workspaces()
  local ids = {}
  for _, workspace in ipairs(hl.get_workspaces()) do
    local id = tonumber(workspace.id)
    local windows = tonumber(workspace.windows) or 0
    if id and id > 0 and not workspace.special and windows > 0 then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  return ids
end

function M.step(delta)
  local active = hl.get_active_workspace()
  local current = active and tonumber(active.id) or 1
  local ids = occupied_workspaces()

  -- No workspace has a window: keep the old sequential behavior.
  if #ids == 0 then
    local target = ((current - 1 + delta) % slots) + 1
    hl.dispatch(hl.dsp.focus({ workspace = tostring(target) }))
    return
  end

  -- Skip empty ones: jump to the next/previous occupied workspace, wrapping around.
  local target
  if delta > 0 then
    for _, id in ipairs(ids) do
      if id > current then
        target = id
        break
      end
    end
    target = target or ids[1]
  else
    for i = #ids, 1, -1 do
      if ids[i] < current then
        target = ids[i]
        break
      end
    end
    target = target or ids[#ids]
  end

  if target == current then return end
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
