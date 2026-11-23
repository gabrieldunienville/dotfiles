local sessions = require 'claude_code.sessions'

local M = { sessions = sessions }

local map = function(lhs, fn, desc)
  vim.keymap.set('n', lhs, fn, { desc = desc })
end

map('<leader>an', function()
  sessions.new()
end, 'Claude: new session')
map('<leader>as', sessions.pick, 'Claude: pick session')
-- Meh+h/l (Ctrl+Alt+Shift). Excludes terminal mode like the other Meh keys.
vim.keymap.set({ 'n', 'v', 'i' }, '<C-M-S-l>', function()
  sessions.cycle(1)
end, { desc = 'Claude: next session (Meh+l)' })
vim.keymap.set({ 'n', 'v', 'i' }, '<C-M-S-h>', function()
  sessions.cycle(-1)
end, { desc = 'Claude: previous session (Meh+h)' })
map('<leader>ar', function()
  sessions.rename()
end, 'Claude: rename session')
map('<leader>ax', function()
  sessions.kill()
end, 'Claude: kill session')

return M
