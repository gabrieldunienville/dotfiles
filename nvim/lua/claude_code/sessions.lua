-- Claude Code sessions: a dynamic set of claude TUIs, each with its own
-- compose buffer. One session is "active" at a time.
--
-- This module knows nothing about windows or the workspace layout. It creates
-- buffers and fires `User ClaudeSessionChanged` (data = { reason, id }) so a
-- display layer can react. Reasons: 'new', 'switch', 'closed'.

local M = {}

---@class ClaudeSession
---@field id integer
---@field label string
---@field tui_buf integer
---@field compose_buf integer
---@field job_id integer
---@field last_used integer

---@type ClaudeSession[]
local sessions = {}
---@type integer|nil
local active_id = nil
local counter = 0

M.cmd = { 'claude' }

local function fire(reason, id)
  vim.api.nvim_exec_autocmds('User', {
    pattern = 'ClaudeSessionChanged',
    data = { reason = reason, id = id },
  })
end

local function touch(s)
  s.last_used = vim.uv.hrtime()
end

---@return ClaudeSession[]
function M.list()
  return sessions
end

---@return ClaudeSession|nil
function M.get(id)
  for _, s in ipairs(sessions) do
    if s.id == id then
      return s
    end
  end
end

---@return ClaudeSession|nil
function M.active()
  return active_id and M.get(active_id) or nil
end

---@return ClaudeSession|nil
function M.find_by_buf(buf)
  for _, s in ipairs(sessions) do
    if s.tui_buf == buf or s.compose_buf == buf then
      return s
    end
  end
end

local function create_compose_buf(s)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = 'markdown'
  vim.bo[buf].bufhidden = 'hide'
  pcall(vim.api.nvim_buf_set_name, buf, 'claude://compose/' .. s.id)
  vim.keymap.set({ 'n', 'i' }, '<C-CR>', function()
    M.submit(s.id)
  end, { buffer = buf, noremap = true, silent = true, desc = 'Send compose to Claude' })
  return buf
end

local remove

---@param opts? { silent?: boolean, cmd?: string[] }
---@return ClaudeSession
function M.new(opts)
  opts = opts or {}
  counter = counter + 1
  local s = { id = counter, label = 'claude ' .. counter }

  -- Spawn the TUI in a hidden buffer; it gets resized once displayed.
  s.tui_buf = vim.api.nvim_create_buf(false, false)
  vim.b[s.tui_buf].workspace_managed = true
  vim.api.nvim_buf_call(s.tui_buf, function()
    s.job_id = vim.fn.jobstart(opts.cmd or M.cmd, {
      term = true,
      on_exit = function()
        vim.schedule(function()
          remove(s.id)
        end)
      end,
    })
  end)
  s.compose_buf = create_compose_buf(s)
  touch(s)

  table.insert(sessions, s)
  active_id = s.id

  vim.api.nvim_create_autocmd('BufEnter', {
    buffer = s.tui_buf,
    callback = function()
      M.set_active(s.id, { silent = true })
    end,
  })
  vim.api.nvim_create_autocmd('BufEnter', {
    buffer = s.compose_buf,
    callback = function()
      M.set_active(s.id, { silent = true })
    end,
  })

  if not opts.silent then
    fire('new', s.id)
  end
  return s
end

---@param opts? { silent?: boolean }
function M.set_active(id, opts)
  local s = M.get(id)
  if not s then
    return
  end
  local changed = active_id ~= id
  active_id = id
  touch(s)
  if changed then
    vim.cmd 'redrawstatus!'
  end
  if not (opts and opts.silent) then
    fire('switch', id)
  end
end

--- Cycle the active session by `delta` positions.
function M.cycle(delta)
  if #sessions == 0 then
    return
  end
  local idx = 1
  for i, s in ipairs(sessions) do
    if s.id == active_id then
      idx = i
    end
  end
  idx = ((idx - 1 + delta) % #sessions) + 1
  M.set_active(sessions[idx].id)
end

remove = function(id)
  local s = M.get(id)
  if not s then
    return
  end
  for i, other in ipairs(sessions) do
    if other.id == id then
      table.remove(sessions, i)
      break
    end
  end

  if active_id == id then
    active_id = nil
    local best
    for _, other in ipairs(sessions) do
      if not best or other.last_used > best.last_used then
        best = other
      end
    end
    active_id = best and best.id or nil
  end

  -- Let the display layer swap buffers out before they are deleted.
  fire('closed', id)

  for _, buf in ipairs { s.compose_buf, s.tui_buf } do
    if vim.api.nvim_buf_is_valid(buf) then
      pcall(vim.api.nvim_buf_delete, buf, { force = true })
    end
  end
  vim.cmd 'redrawstatus!'
end

function M.kill(id)
  local s = id and M.get(id) or M.active()
  if not s then
    return
  end
  if vim.fn.confirm(('Kill %s?'):format(s.label), '&Yes\n&No', 2) ~= 1 then
    return
  end
  -- on_exit performs the removal
  vim.fn.jobstop(s.job_id)
end

function M.rename(id)
  local s = id and M.get(id) or M.active()
  if not s then
    return
  end
  vim.ui.input({ prompt = 'Session name: ', default = s.label }, function(input)
    if input and vim.trim(input) ~= '' then
      s.label = vim.trim(input)
      vim.cmd 'redrawstatus!'
    end
  end)
end

function M.pick()
  local items = vim.list_extend({}, sessions)
  table.insert(items, { new = true })
  vim.ui.select(items, {
    prompt = 'Claude sessions',
    format_item = function(item)
      if item.new then
        return '+ New session'
      end
      return (item.id == active_id and '* ' or '  ') .. item.label
    end,
  }, function(item)
    if not item then
      return
    end
    if item.new then
      M.new()
    else
      M.set_active(item.id)
    end
  end)
end

--- Send raw text to a session's TUI (default: active).
function M.send(text, id)
  local s = id and M.get(id) or M.active()
  if not s then
    return false
  end
  vim.fn.chansend(s.job_id, text)
  return true
end

function M.paste_image()
  if M.send '\x16' then
    vim.defer_fn(function()
      M.send '\\\r'
    end, 150)
  end
end

local function get_user_reminder()
  local path = vim.fn.stdpath 'config' .. '/lua/claude_code/user_reminder.xml'
  local ok, lines = pcall(vim.fn.readfile, path)
  if not ok or not lines then
    return nil
  end
  local content = vim.trim(table.concat(lines, '\n'))
  if content == '' then
    return nil
  end
  return content
end

--- Send the compose buffer contents to its TUI and clear it.
function M.submit(id)
  local s = M.get(id)
  if not s or not vim.api.nvim_buf_is_valid(s.compose_buf) then
    return
  end
  local text = table.concat(vim.api.nvim_buf_get_lines(s.compose_buf, 0, -1, false), '\n')
  if vim.trim(text) == '' then
    return
  end
  vim.fn.setreg('c', text)

  local payload = text
  -- local reminder = get_user_reminder()
  -- if reminder then
  --   payload = text .. '\n\n' .. reminder
  -- end

  vim.fn.chansend(s.job_id, payload)
  vim.defer_fn(function()
    vim.fn.chansend(s.job_id, '\r')
  end, 100)

  vim.api.nvim_buf_set_lines(s.compose_buf, 0, -1, false, { '' })
end

--- Append text to the active session's compose buffer, creating a session if
--- none exists.
function M.append(text)
  local s = M.active() or M.new()
  local buf = s.compose_buf
  local lines = vim.split(text, '\n')
  local line_count = vim.api.nvim_buf_line_count(buf)
  local last_line = vim.api.nvim_buf_get_lines(buf, line_count - 1, line_count, false)[1]

  if last_line == '' and line_count == 1 then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  else
    vim.api.nvim_buf_set_lines(buf, line_count, line_count, false, lines)
  end

  local new_count = vim.api.nvim_buf_line_count(buf)
  local last = vim.api.nvim_buf_get_lines(buf, new_count - 1, new_count, false)[1]
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.api.nvim_win_set_cursor(win, { new_count, math.max(0, #last - 1) })
  end
end

--- Winbar listing sessions, active one highlighted.
function M.winbar()
  local parts = {}
  for _, s in ipairs(sessions) do
    local hl = s.id == active_id and '%#TabLineSel#' or '%#TabLine#'
    table.insert(parts, hl .. ' ' .. s.label:gsub('%%', '%%%%') .. ' ')
  end
  return table.concat(parts) .. '%#WinBar#'
end

return M
