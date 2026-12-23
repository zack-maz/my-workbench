-- Live markdown preview in the browser. <leader>mp toggles it here,
-- <leader>xp toggles it on the other Mac (see lua/config/peer_preview.lua).
-- Build compiles the preview server via npm (node is at /opt/homebrew/bin).
return {
  {
    "iamcco/markdown-preview.nvim",
    cmd = { "MarkdownPreview", "MarkdownPreviewStop", "MarkdownPreviewToggle" },
    ft = { "markdown" },
    build = "cd app && /opt/homebrew/bin/npm install",
    keys = {
      {
        "<leader>mp",
        "<cmd>MarkdownPreviewToggle<cr><cmd>lua require('config.peer_preview').prune()<cr>",
        desc = "Markdown Preview Toggle",
      },
      {
        "<leader>xp",
        function()
          require("config.peer_preview").toggle()
        end,
        desc = "Markdown Preview Toggle (other Mac)",
      },
    },
    init = function()
      vim.g.mkdp_port = ""
      vim.g.mkdp_auto_close = 0
      vim.g.mkdp_open_to_the_world = 0
      -- 0 = refresh the browser as the buffer changes (not only on save).
      -- Reloads from external edits are pushed by the FileChangedShellPost
      -- autocmd in lua/config/autocmds.lua.
      vim.g.mkdp_refresh_slow = 0
    end,
  },
}
