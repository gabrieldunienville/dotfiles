-- Terminal target: one terminal buffer.
--   input  = terminal mode
--   select = normal mode on the same buffer (for yanking)
-- The terminal is relaunched if its job has exited.

---@class TerminalKind: TargetKind
local M = { toggleable = true }

local function alive(buf)
  if not buf or not vim.api.nvim_buf_is_valid(buf) then
    return false
  end
  local job = vim.b[buf].terminal_job_id
  return job ~= nil and vim.fn.jobwait({ job }, 0)[1] == -1
end

function M.owns(_, _, st, buf)
  return st.buf ~= nil and st.buf == buf
end

function M.current_mode()
  return vim.fn.mode() == 't' and 'input' or 'select'
end

function M.show(_, t, st, win, mode, opts)
  if alive(st.buf) then
    if vim.api.nvim_win_get_buf(win) ~= st.buf then
      vim.api.nvim_win_set_buf(win, st.buf)
    end
  else
    local old = st.buf
    vim.api.nvim_win_call(win, function()
      vim.cmd('terminal ' .. (t.cmd or ''))
    end)
    st.buf = vim.api.nvim_win_get_buf(win)
    vim.b[st.buf].workspace_managed = true
    if old and vim.api.nvim_buf_is_valid(old) then
      pcall(vim.api.nvim_buf_delete, old, { force = true })
    end
  end

  if opts.focus ~= false then
    vim.cmd(mode == 'select' and 'stopinsert' or 'startinsert')
  end
end

return M
