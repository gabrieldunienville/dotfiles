-- Claude target: shows the active Claude session in its window, with that
-- session's compose buffer in a split below.
--   input  = compose buffer (normal mode)
--   select = TUI in normal mode (for yanking output)
-- Which session is shown is owned by `claude_code.sessions`; this kind only
-- displays whatever is active and follows its change events.

local sessions = require 'claude_code.sessions'

---@class ClaudeKind: TargetKind
local M = { toggleable = true }

local COMPOSE_HEIGHT = 16

---@type integer|nil
local compose_win = nil

local function close_compose()
  if compose_win and vim.api.nvim_win_is_valid(compose_win) then
    pcall(vim.api.nvim_win_close, compose_win, true)
  end
  compose_win = nil
end

-- Window options are per buffer-in-window, so they must be reapplied each
-- time a different session's compose buffer is put in the window.
local function apply_compose_opts(win)
  local wo = vim.wo[win]
  wo.winfixheight = true
  wo.number = false
  wo.relativenumber = false
  wo.signcolumn = 'no'
  wo.wrap = true
  wo.winhighlight = 'Normal:WorkspaceFocused,NormalNC:WorkspaceUnfocused'
  wo.winbar = "%{%v:lua.require'claude_code.sessions'.winbar()%}"
end

local function ensure_compose(tools_win, buf)
  if compose_win and vim.api.nvim_win_is_valid(compose_win) then
    if vim.api.nvim_win_get_buf(compose_win) ~= buf then
      vim.api.nvim_win_set_buf(compose_win, buf)
      apply_compose_opts(compose_win)
    end
    return compose_win
  end

  compose_win = vim.api.nvim_open_win(buf, false, {
    split = 'below',
    win = tools_win,
    height = COMPOSE_HEIGHT,
  })
  apply_compose_opts(compose_win)

  -- Don't leave an orphaned compose split if the tools window is closed.
  vim.api.nvim_create_autocmd('WinClosed', {
    pattern = tostring(tools_win),
    once = true,
    callback = function()
      vim.schedule(close_compose)
    end,
  })
  return compose_win
end

function M.owns(_, _, _, buf)
  return sessions.find_by_buf(buf) ~= nil
end

function M.current_mode(_, _, _, buf)
  local s = sessions.find_by_buf(buf)
  return (s and s.compose_buf == buf) and 'input' or 'select'
end

function M.show(_, _, _, win, mode, opts)
  local s = sessions.active() or sessions.new { silent = true }
  if vim.api.nvim_win_get_buf(win) ~= s.tui_buf then
    vim.api.nvim_win_set_buf(win, s.tui_buf)
  end
  local cw = ensure_compose(win, s.compose_buf)

  if opts.focus ~= false then
    vim.api.nvim_set_current_win(mode == 'select' and win or cw)
    vim.cmd 'stopinsert'
  end
end

function M.leave()
  close_compose()
end

function M.setup(name)
  vim.api.nvim_create_autocmd('User', {
    pattern = 'ClaudeSessionChanged',
    group = vim.api.nvim_create_augroup('WorkspaceClaudeKind', { clear = true }),
    -- nested: Snacks tracks the window's buffer via BufWinEnter
    nested = true,
    callback = function(ev)
      local targets = require 'workspace.targets'
      local reason = ev.data and ev.data.reason
      if reason == 'new' or reason == 'switch' then
        targets.open(name)
      elseif reason == 'closed' then
        if sessions.active() then
          targets.refresh(name)
        elseif targets.is_shown(name) then
          close_compose()
        end
      end
    end,
  })
end

return M
