local M = {}

---@class TargetState
---@field mode? 'input'|'select'
---@field buf? integer

local state = {
  tabs = {},
  windows = {},
  ---@type table<string, TargetState>
  targets = {},
  -- win_name -> target_name currently shown there
  place_targets = {},
}

function M.get()
  return state
end

function M.set_tab(name, value)
  state.tabs[name] = value
end

---@param name string
---@param win snacks.win
function M.set_window(name, win)
  state.windows[name] = win
end

---@param name string
---@return snacks.win|nil
function M.get_window(name)
  return state.windows[name]
end

---@param name string
---@return TargetState
function M.get_target(name)
  state.targets[name] = state.targets[name] or {}
  return state.targets[name]
end

---@param win_name string
---@return string|nil
function M.get_place_target(win_name)
  return state.place_targets[win_name]
end

function M.set_place_target(win_name, target_name)
  state.place_targets[win_name] = target_name
end

function M.initialize() end

return M
