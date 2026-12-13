-- Continue the "# " comment leader on <CR> and o/O.
-- Break out of the comment with <C-u> in insert mode.
vim.opt_local.formatoptions:append 'ro'

-- Hard-wrap comments at 88 (ruff/black default). Remove 't' so code never wraps.
vim.opt_local.formatoptions:remove 't'
vim.bo.textwidth = 88
