local sessions = require 'claude_code.sessions'

local M = { sessions = sessions }

local map = function(lhs, fn, desc)
  vim.keymap.set('n', lhs, fn, { desc = desc })
end

map('<leader>an', function()
  sessions.new()
end, 'Claude: new session')
map('<leader>as', sessions.pick, 'Claude: pick session')
map('<leader>a]', function()
  sessions.cycle(1)
end, 'Claude: next session')
map('<leader>a[', function()
  sessions.cycle(-1)
end, 'Claude: previous session')
map('<leader>ar', function()
  sessions.rename()
end, 'Claude: rename session')
map('<leader>ax', function()
  sessions.kill()
end, 'Claude: kill session')

return M
