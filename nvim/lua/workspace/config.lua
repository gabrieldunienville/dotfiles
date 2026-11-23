local M = {}

-- Places: tab -> window. Static layout only; what is shown in a window is
-- decided by targets.
M.layout = {
  main = {
    windows = {
      code = {},
      tools = {
        win_args = {
          position = 'right',
          width = 0.45,
        },
      },
    },
  },
  terminals = {
    windows = {
      primary_terminal = {},
    },
  },
  lazygit = {
    windows = {
      lazygit = {},
    },
  },
}

-- Targets: what <C-M-*> jumps to. Each target lives in a place (`win`) and has
-- a kind that defines what its `input` and `select` modes mean:
--   plain    - single mode, just focus the buffer
--   terminal - input = terminal mode, select = normal mode on the same buffer
--   claude   - input = compose buffer, select = TUI in normal mode
---@class TargetConfig
---@field win string
---@field kind 'plain'|'terminal'|'claude'
---@field cmd? string        terminal kind: command for :terminal ('' = shell)
---@field launch? fun():nil  plain kind: create the buffer in the current window

---@type table<string, TargetConfig>
M.targets = {
  code = { win = 'code', kind = 'plain' },
  claude = { win = 'tools', kind = 'claude' },
  testing = {
    win = 'tools',
    kind = 'plain',
    launch = function()
      require('neotest').output_panel.open()
      require('neotest').summary.open()
    end,
  },
  ipython = { win = 'tools', kind = 'terminal', cmd = 'uv run ipython' },
  free_terminal = { win = 'tools', kind = 'terminal', cmd = '' },
  terminal = { win = 'primary_terminal', kind = 'terminal', cmd = '' },
  lazygit = { win = 'lazygit', kind = 'terminal', cmd = 'lazygit' },
}

---@class WinConfig
---@field tab_name string
---@field win_args? table<string, any>

local win_items = {}

for tab_name, tab_config in pairs(M.layout) do
  for win_name, win_config in pairs(tab_config.windows) do
    win_items[win_name] = {
      tab_name = tab_name,
      win_args = win_config.win_args,
    }
  end
end

---@param win_name string
---@return WinConfig
function M.get_win_config(win_name)
  return win_items[win_name]
end

---@param name string
---@return TargetConfig
function M.get_target(name)
  return M.targets[name]
end

M.primary_win_by_tab = {}
for key, value in pairs(win_items) do
  if value.win_args == nil then
    M.primary_win_by_tab[value.tab_name] = key
  end
end

return M
