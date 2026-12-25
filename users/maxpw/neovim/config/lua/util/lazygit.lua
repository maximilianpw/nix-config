local M = {}

-- Called over RPC by lazygit-nvim-edit, which runs inside the Lazygit float.
-- Hiding the float first returns focus to the window Lazygit was opened from;
-- waiting for Lazygit to quit could open the file in the float. It then quits by
-- its own key, because Snacks reports a killed terminal as an error.
function M.edit(path, line)
  vim.schedule(function()
    local buf = vim.api.nvim_get_current_buf()
    for _, terminal in ipairs(require("snacks").terminal.list()) do
      if terminal.buf == buf then
        terminal:hide()
        -- Snacks stops cleaning up after a hidden terminal, and would show the
        -- dead one the next time Lazygit is opened.
        vim.api.nvim_create_autocmd("TermClose", {
          buffer = buf,
          once = true,
          callback = vim.schedule_wrap(function()
            if vim.api.nvim_buf_is_valid(buf) then
              vim.api.nvim_buf_delete(buf, { force = true })
            end
            vim.cmd.checktime()
          end),
        })
        vim.api.nvim_chan_send(vim.bo[buf].channel, "q")
      end
    end
    vim.cmd.drop(vim.fn.fnameescape(path))
    if line > 0 then
      vim.api.nvim_win_set_cursor(0, { math.min(line, vim.api.nvim_buf_line_count(0)), 0 })
    end
  end)
  return ""
end

return M
