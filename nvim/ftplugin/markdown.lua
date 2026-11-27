local size = 2
vim.bo.tabstop = size -- size of a hard tabstop (ts).
vim.bo.shiftwidth = size -- size of an indentation (sw).
vim.bo.expandtab = true -- always uses spaces instead of tab characters (et)
vim.bo.softtabstop = size -- number of spaces a <Tab> counts for. When 0, feature is off (sts).

vim.opt_local.spell = true
vim.opt_local.spelllang = "en_au"

-- <CR> on an empty "> " line breaks out of the blockquote/callout
vim.keymap.set('i', '<CR>', function()
  if vim.api.nvim_get_current_line():match '^%s*>%s*$' then
    return '<C-u>'
  end
  return '<CR>'
end, { buffer = true, expr = true, desc = 'Break out of blockquote on empty line' })

-- vim.cmd([[syntax match NoSpellQuotes /"\([^"]\|\\.\)*"/ contains=@NoSpell]])
