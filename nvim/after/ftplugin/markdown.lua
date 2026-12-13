-- Continue the "> " blockquote/callout prefix on <CR> and o/O.
-- Must be in after/: $VIMRUNTIME/ftplugin/markdown.vim removes 'r' and 'o'.
-- Break out of the block with <C-u> in insert mode.
vim.opt_local.formatoptions:append 'ro'

-- Hard-wrap prose at 80, matching prettier's proseWrap: always
vim.bo.textwidth = 80
