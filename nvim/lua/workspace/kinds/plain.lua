-- Plain target: a single buffer with no input/select distinction.
-- With `launch`, the buffer is created once and cached; without it, the
-- target just focuses whatever its window shows (e.g. the code window).

---@class PlainKind: TargetKind
local M = { toggleable = false }

function M.owns(_, _, st, buf)
  return st.buf ~= nil and st.buf == buf
end

function M.show(_, t, st, win, _, opts)
  if t.launch then
    if st.buf and vim.api.nvim_buf_is_valid(st.buf) then
      vim.api.nvim_win_set_buf(win, st.buf)
    else
      t.launch()
      st.buf = vim.api.nvim_get_current_buf()
    end
  end
  if opts.focus ~= false then
    vim.cmd 'stopinsert'
  end
end

return M
