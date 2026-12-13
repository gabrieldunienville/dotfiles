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

    local hl = require 'todo-comments.highlight'

    -- Soften the body text of these keywords by blending it 50/50 with the Comment
    -- colour. The keyword badge (TodoBg*) keeps the full colour.
    local soften = { 'REVIEW', 'AGENT' }
    local soften_ready = false
    local function blend(a, b)
      local function ch(c, shift)
        return math.floor(c / 2 ^ shift) % 256
      end
      local r = math.floor((ch(a, 16) + ch(b, 16)) / 2)
      local g = math.floor((ch(a, 8) + ch(b, 8)) / 2)
      local bl = math.floor((ch(a, 0) + ch(b, 0)) / 2)
      return r * 2 ^ 16 + g * 2 ^ 8 + bl
    end
    local function soften_highlights()
      local comment = vim.api.nvim_get_hl(0, { name = 'Comment', link = false }).fg
      for _, kw in ipairs(soften) do
        local color = vim.api.nvim_get_hl(0, { name = 'TodoBg' .. kw, link = false }).bg
        if not (comment and color) then
          return -- todo-comments hasn't defined its highlights yet
        end
        vim.api.nvim_set_hl(0, 'TodoFg' .. kw, { fg = blend(color, comment) })
      end
      soften_ready = true
    end
    -- todo-comments recreates its highlights on ColorScheme; reapply after it
    vim.api.nvim_create_autocmd('ColorScheme', {
      group = vim.api.nvim_create_augroup('TodoCommentsSoften', { clear = true }),
      callback = function()
        vim.schedule(soften_highlights)
      end,
    })

    -- Fix multiline highlights dropping partway down a comment block.
    -- todo-comments re-highlights in chunks (edited line ± multiline_context, or the
    -- visible window). A chunk starting mid-block can't see the keyword above it, so
    -- continuation lines lose their colour. Extend each chunk up to the top of the
    -- comment block it starts in.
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
      -- todo-comments defers its setup, so set the softened colours on first use
      if not soften_ready then
        soften_highlights()
      end
      return highlight(buf, first, last, ...)
    end
  end,
}
