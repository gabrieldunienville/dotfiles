-- Continue the "> " blockquote/callout prefix on <CR> and o/O.
-- Must be in after/: $VIMRUNTIME/ftplugin/markdown.vim removes 'r' and 'o'.
vim.opt_local.formatoptions:append 'ro'
