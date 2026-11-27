-- Highlight todo, notes, etc in comments
return {
  'folke/todo-comments.nvim',
  event = 'VimEnter',
  dependencies = { 'nvim-lua/plenary.nvim' },
  opts = {
    signs = false,
    keywords = {
      REVIEW = { icon = ' ', color = 'error' },
      AGENT = { icon = '󰚩 ', color = '#a6e3a1', alt = { 'CLAUDE' } },
    },
  },
  config = function(_, opts)
    require('todo-comments').setup(opts)

    -- Fix multiline highlights dropping partway down a comment block.
    -- todo-comments re-highlights in chunks (edited line ± multiline_context, or the
    -- visible window). A chunk starting mid-block can't see the keyword above it, so
    -- continuation lines lose their colour. Extend each chunk up to the top of the
    -- comment block it starts in.
    local hl = require 'todo-comments.highlight'
    hl._original_highlight = hl._original_highlight or hl.highlight
    local highlight = hl._original_highlight
    hl.highlight = function(buf, first, last, ...)
      local limit = math.max(first - 200, 0)
      while first > limit do
        local line = vim.api.nvim_buf_get_lines(buf, first - 1, first, false)[1]
        local col = line and line:find '%S'
        if not col or not hl.is_comment(buf, first - 1, col - 1) then
          break
        end
        first = first - 1
      end
      return highlight(buf, first, last, ...)
    end
  end,
}
