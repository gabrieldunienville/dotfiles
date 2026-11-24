local M = {}

_G.W = M

local state = require 'workspace.state'
local tabs = require 'workspace.tabs'
local windows = require 'workspace.windows'
local targets = require 'workspace.targets'
local sessions = require 'claude_code.sessions'
local utils = require 'workspace.utils'
require 'workspace.highlight_groups'

function M.setup()
  state.initialize()
  tabs.initialize()
  windows.initialize()
  targets.initialize()

  -- <C-M-*>: jump to a target, in the mode it was left in
  local all_modes = { 'n', 't', 'v', 'i' }
  local jumps = {
    ['<C-M-j>'] = 'code',
    ['<C-M-k>'] = 'claude',
    ['<C-M-o>'] = 'testing',
    ['<C-M-u>'] = 'ipython',
    ['<C-M-m>'] = 'free_terminal',
    ['<C-M-l>'] = 'terminal',
    ['<C-M-;>'] = 'lazygit',
  }
  for lhs, name in pairs(jumps) do
    vim.keymap.set(all_modes, lhs, function()
      targets.open(name)
    end, { desc = 'Open ' .. name })
  end

  -- <C-M-d>*: hide the target's window
  for _, key in ipairs { 'k', 'o', 'm' } do
    local name = jumps['<C-M-' .. key .. '>']
    vim.keymap.set(all_modes, '<C-M-d>' .. key, function()
      targets.hide(name)
    end, { desc = 'Hide ' .. name })
  end

  -- Input/select mode of the active target (the one you're in, else the
  -- tools window's)
  vim.keymap.set(all_modes, '<C-M-h>', function()
    targets.open_active 'input'
  end, { desc = 'Active target: input mode' })
  vim.keymap.set(all_modes, '<C-M-y>', function()
    targets.open_active 'select'
  end, { desc = 'Active target: select mode' })

  vim.keymap.set(all_modes, '<C-M-.>', '<cmd>DiffviewOpen<CR>', { desc = 'Open Diffview' })

  -- Claude TUI control via Meh (Ctrl+Alt+Shift) prefix, sent to the active
  -- session. Excludes terminal mode so keys pass through when typing in a TUI.
  local tui_modes = { 'n', 'v', 'i' }
  local function tui(lhs, text, desc)
    vim.keymap.set(tui_modes, lhs, function()
      sessions.send(text)
    end, { desc = 'Claude TUI ' .. desc })
  end
  tui('<C-M-S-j>', '\27[B', 'arrow down (Meh+j)')
  tui('<C-M-S-k>', '\27[A', 'arrow up (Meh+k)')
  for i = 1, 9 do
    tui('<C-M-S-' .. i .. '>', tostring(i) .. '\r', 'select option ' .. i)
  end
  tui('<C-M-S-CR>', '\r', 'submit (Meh+Enter)')
  tui('<C-M-S-Tab>', '\27[Z', 'cycle mode (Meh+Tab)')
  tui('<C-M-S-e>', '\x1b', 'send Esc / interrupt (Meh+e)')

  -- Paste image: forward Ctrl-V so Claude reads the system clipboard, then
  -- (deferred) backslash+Enter to drop to a new line after the image lands
  vim.keymap.set(tui_modes, '<C-M-S-v>', sessions.paste_image, { desc = 'Claude TUI paste clipboard image (Meh+v)' })

  -- Scroll the active target's window (Meh+i/, and Meh+. for bottom)
  vim.keymap.set(tui_modes, '<C-M-S-i>', function()
    targets.scroll_active 'up'
  end, { desc = 'Scroll active target up (Meh+i)' })
  vim.keymap.set(tui_modes, '<C-M-S-,>', function()
    targets.scroll_active 'down'
  end, { desc = 'Scroll active target down (Meh+,)' })
  vim.keymap.set(tui_modes, '<C-M-S-.>', targets.scroll_active_bottom, { desc = 'Scroll active target to bottom (Meh+.)' })

  vim.api.nvim_create_user_command('WorkspaceReloadCodeBuffer', function(input)
    utils.reload_code_buffer_if_updated(input.args)
  end, {
    desc = 'Reload code buffer if it has been updated',
    nargs = 1,
  })
end

function M.default_workspace()
  Snacks.explorer.open()
  -- Delay this to allow the explorer to open first
  vim.defer_fn(function()
    targets.open 'code'
  end, 50)
end

function M.debug()
  print(vim.inspect(state.get()))
end

M.setup()

-- vim.api.nvim_create_autocmd({ 'WinNew', 'WinClosed' }, {
--   callback = function(ev)
--     print(string.format('Event fired: %s', vim.inspect(ev)))
--     local info = debug.getinfo(2, 'S')
--     print(string.format('Info: %s', vim.inspect(info)))
--   end,
-- })

M.tabs = tabs
M.windows = windows
M.targets = targets
M.state = state

return M
