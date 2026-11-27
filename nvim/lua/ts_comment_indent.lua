-- Patch nvim-treesitter's indentexpr so comment continuation lines keep their indent.
--
-- With formatoptions 'r'/'o', <CR> in a comment adds the leader (`// `, ` * `), but
-- nvim-treesitter computes the new line's indent and gets it wrong in some places
-- (e.g. returns 0 inside a method chain), so the comment drops to column 0.
local ts_indent = require 'nvim-treesitter.indent'

-- Keep the original so re-sourcing this file doesn't wrap twice
ts_indent._original_get_indent = ts_indent._original_get_indent or ts_indent.get_indent
local get_indent = ts_indent._original_get_indent

-- Is the line a comment that the next line continues? (`//`, or an unclosed `/*` / ` *`)
local function continues_comment(line)
  if line:match '^%s*//' then
    return true
  end
  return line:match '^%s*/?%*' and not line:match '%*/%s*$'
end

ts_indent.get_indent = function(lnum)
  local cur = vim.fn.getline(lnum)
  local prev = vim.fn.prevnonblank(lnum - 1)
  -- Only adjust new (blank) lines or comment lines; leave code (e.g. `}`) to treesitter
  if prev == 0 or not (cur:match '^%s*$' or cur:match '^%s*[/%*]') then
    return get_indent(lnum)
  end

  local prev_line = vim.fn.getline(prev)
  if continues_comment(prev_line) then
    -- Align " * " under the "*" of an opening "/*"
    return vim.fn.indent(prev) + (prev_line:match '^%s*/%*' and 1 or 0)
  end

  -- Method chains: treesitter returns 0 for a new line after an indented `.foo(...)`
  local indent = get_indent(lnum)
  if indent == 0 and prev_line:match '^%s+%.' then
    return vim.fn.indent(prev)
  end
  return indent
end
