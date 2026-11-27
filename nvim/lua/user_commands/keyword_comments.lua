-- Insert a keyword comment (e.g. `// TODO: `) above the cursor and enter insert mode.
-- Keywords are highlighted by todo-comments.nvim.
-- In markdown, inserts a `> [!KEYWORD]` callout instead (rendered by render-markdown.nvim).
local function insert_keyword_comment(keyword)
  if vim.bo.filetype == 'markdown' then
    local row = vim.api.nvim_win_get_cursor(0)[1]
    -- Empty '>' line stops prettier (proseWrap: always) joining the body onto the marker line
    local lines = { '> [!' .. keyword .. ']', '>', '> ' }
    -- A non-blank line right after a quote would be lazily continued into it
    if vim.trim(vim.api.nvim_get_current_line()) ~= '' then
      table.insert(lines, '')
    end
    vim.api.nvim_buf_set_lines(0, row - 1, row - 1, false, lines)
    vim.api.nvim_win_set_cursor(0, { row + 2, 2 })
    vim.cmd 'startinsert!'
    return
  end

  -- Context-aware commentstring (e.g. JSX inside TSX), falling back to the buffer's
  local ok, cs = pcall(function()
    return require('ts_context_commentstring').calculate_commentstring()
  end)
  if not ok or not cs then
    cs = vim.bo.commentstring
  end

  local prefix, suffix = cs:match '^(.-)%%s(.-)$'
  prefix = vim.trim(prefix or cs) .. ' '
  suffix = (suffix and vim.trim(suffix) ~= '') and (' ' .. vim.trim(suffix)) or ''

  local row = vim.api.nvim_win_get_cursor(0)[1]
  local indent = vim.api.nvim_get_current_line():match '^%s*'
  local before_cursor = indent .. prefix .. keyword .. ': '

  vim.api.nvim_buf_set_lines(0, row - 1, row - 1, false, { before_cursor .. suffix })
  vim.api.nvim_win_set_cursor(0, { row, #before_cursor })
  vim.cmd(suffix == '' and 'startinsert!' or 'startinsert')
end

vim.api.nvim_create_user_command('KeywordComment', function(opts)
  insert_keyword_comment(opts.args:upper())
end, {
  nargs = 1,
  complete = function()
    return { 'TODO', 'NOTE', 'REVIEW', 'FIX', 'HACK', 'WARN', 'PERF', 'TEST' }
  end,
  desc = 'Insert a keyword comment above the cursor',
})
