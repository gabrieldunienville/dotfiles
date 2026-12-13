-- Hard-wrap comments at 80 (prettier printWidth). formatoptions has 'c' but not 't',
-- so only comments wrap, never code. Re-wrap existing comments with `gw`.
vim.bo.textwidth = 80
