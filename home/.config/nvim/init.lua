-- Минимальный конфиг: тёмная встроенная тема на чёрном фоне терминала
vim.o.termguicolors = true
vim.o.background = "dark"
vim.cmd.colorscheme("default")
for _, g in ipairs({ "Normal", "NormalNC", "NormalFloat", "SignColumn", "EndOfBuffer", "FoldColumn" }) do
  vim.api.nvim_set_hl(0, g, { bg = "#000000" })
end
vim.api.nvim_set_hl(0, "CursorLine", { bg = "#111111" })
vim.api.nvim_set_hl(0, "CursorLineNr", { fg = "#89b4fa", bold = true })
vim.api.nvim_set_hl(0, "LineNr", { fg = "#45475a" })
vim.api.nvim_set_hl(0, "StatusLine", { fg = "#cdd6f4", bg = "#1a1a1a" })
vim.api.nvim_set_hl(0, "StatusLineNC", { fg = "#6c7086", bg = "#0d0d0d" })
vim.api.nvim_set_hl(0, "WinSeparator", { fg = "#2a2a2a" })
vim.api.nvim_set_hl(0, "Visual", { bg = "#313244" })
vim.api.nvim_set_hl(0, "Pmenu", { fg = "#cdd6f4", bg = "#111111" })
vim.api.nvim_set_hl(0, "PmenuSel", { fg = "#000000", bg = "#89b4fa" })
vim.api.nvim_set_hl(0, "FloatBorder", { fg = "#2a2a2a", bg = "#000000" })

vim.o.number = true
vim.o.cursorline = true
vim.o.mouse = "a"
vim.o.clipboard = "unnamedplus"
vim.o.ignorecase = true
vim.o.smartcase = true
vim.o.expandtab = true
vim.o.shiftwidth = 4
vim.o.tabstop = 4
vim.o.undofile = true
vim.o.signcolumn = "yes"
