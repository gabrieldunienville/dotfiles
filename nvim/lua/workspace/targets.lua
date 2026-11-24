-- Targets: preset buffers reached with <C-M-*>. Each target lives in a place
-- (tab -> window) and has a kind that defines its input/select modes. The
-- mode is remembered per target and tracks the real mode you left it in.

local state = require 'workspace.state'
local config = require 'workspace.config'
local windows = require 'workspace.windows'

---@alias TargetMode 'input'|'select'

---@class TargetShowOpts
---@field focus? boolean  false = update the display without moving focus

---@class TargetKind
---@field toggleable boolean
---@field owns fun(name: string, t: TargetConfig, st: TargetState, buf: integer): boolean
---@field show fun(name: string, t: TargetConfig, st: TargetState, win: integer, mode: TargetMode, opts: TargetShowOpts)
---@field current_mode? fun(name: string, t: TargetConfig, st: TargetState, buf: integer): TargetMode
---@field leave? fun(name: string, t: TargetConfig, st: TargetState)
---@field setup? fun(name: string, t: TargetConfig)

local M = {}

---@type table<string, TargetKind>
local kinds = {
  plain = require 'workspace.kinds.plain',
  terminal = require 'workspace.kinds.terminal',
  claude = require 'workspace.kinds.claude',
}

local function resolve(name)
  local t = config.get_target(name)
  if not t then
    error('Unknown workspace target: ' .. tostring(name))
  end
  return t, kinds[t.kind], state.get_target(name)
end

--- Target owning `buf`, if any.
---@return string|nil
function M.find_by_buf(buf)
  for name, t in pairs(config.targets) do
    if kinds[t.kind].owns(name, t, state.get_target(name), buf) then
      return name
    end
  end
end

---@return boolean
function M.is_shown(name)
  local t = config.get_target(name)
  return state.get_place_target(t.win) == name and windows.get_win_id(t.win) ~= nil
end

-- Our own window juggling (closing compose, swapping buffers) fires BufLeave
-- for buffers the user isn't really leaving. Record the mode of the buffer
-- being left up front, then ignore BufLeave until the operation is done.
local suppress = 0

local function record(buf)
  local name = M.find_by_buf(buf)
  if not name then
    return
  end
  local t, k, st = resolve(name)
  if k.toggleable and k.current_mode then
    st.mode = k.current_mode(name, t, st, buf)
  end
end

local function guarded(fn)
  record(vim.api.nvim_get_current_buf())
  suppress = suppress + 1
  local ok, err = pcall(fn)
  suppress = suppress - 1
  if not ok then
    error(err, 0)
  end
end

local function leave_place(win_name, except)
  local prev = state.get_place_target(win_name)
  if prev and prev ~= except then
    local pt, pk, pst = resolve(prev)
    if pk.leave then
      pk.leave(prev, pt, pst)
    end
  end
end

--- Go to a target, in `mode` or its remembered mode.
---@param name string
---@param mode? TargetMode
function M.open(name, mode)
  local t, k, st = resolve(name)
  guarded(function()
    mode = mode or st.mode or 'input'
    leave_place(t.win, name)
    windows.open_window(t.win)
    local win = windows.get_win_id(t.win)
    if not win then
      return
    end
    state.set_place_target(t.win, name)
    k.show(name, t, st, win, mode, {})
    if k.toggleable then
      st.mode = mode
    end
  end)
end

--- Re-render a target in place (if shown) without moving focus.
function M.refresh(name)
  if not M.is_shown(name) then
    return
  end
  local t, k, st = resolve(name)
  guarded(function()
    k.show(name, t, st, windows.get_win_id(t.win) --[[@as integer]], st.mode or 'input', { focus = false })
  end)
end

--- The target you're in if it has modes, otherwise whatever the tools window
--- shows (e.g. when in the code window).
---@return string
function M.active()
  local name = M.find_by_buf(vim.api.nvim_get_current_buf())
  if name and resolve(name).kind ~= 'plain' then
    return name
  end
  return state.get_place_target 'tools' or 'claude'
end

--- Go to the active target in `mode`.
---@param mode TargetMode
function M.open_active(mode)
  M.open(M.active(), mode)
end

function M.hide(name)
  local t = config.get_target(name)
  guarded(function()
    leave_place(t.win)
    windows.hide_window(t.win)
  end)
end

--- Window of the active target, if open.
local function active_win()
  return windows.get_win_id(config.get_target(M.active()).win)
end

--- Scroll the active target's window by a quarter page, without focusing it.
---@param direction 'up'|'down'
function M.scroll_active(direction)
  local win = active_win()
  if not win then
    return
  end
  local count = math.floor(vim.api.nvim_win_get_height(win) / 4)
  local key = vim.keycode(direction == 'down' and '<C-e>' or '<C-y>')
  vim.api.nvim_win_call(win, function()
    vim.cmd(('normal! %d%s'):format(count, key))
  end)
end

--- Jump the active target's window to its last line (latest terminal output),
--- without focusing it.
function M.scroll_active_bottom()
  local win = active_win()
  if not win then
    return
  end
  vim.api.nvim_win_call(win, function()
    vim.cmd 'normal! G'
  end)
end

function M.initialize()
  for name, t in pairs(config.targets) do
    local k = kinds[t.kind]
    if k.setup then
      k.setup(name, t)
    end
  end

  -- Remember the mode a target is left in, however it is left.
  vim.api.nvim_create_autocmd('BufLeave', {
    group = vim.api.nvim_create_augroup('WorkspaceTargetModes', { clear = true }),
    callback = function(ev)
      if suppress == 0 then
        record(ev.buf)
      end
    end,
  })
end

return M
