local M = {}

vim.g.mapleader = " "

local function map(mode, lhs, rhs, desc)
	vim.keymap.set(mode, lhs, rhs, { noremap = true, silent = true, desc = desc })
end

local function diffWorktree()
	local paths = {}
	for _, line in ipairs(vim.fn.systemlist({ "git", "worktree", "list", "--porcelain" })) do
		local path = line:match("^worktree (.+)$")
		if path then
			table.insert(paths, path)
		end
	end

	vim.ui.select(paths, { prompt = "Worktree" }, function(choice)
		if choice then
			vim.cmd("DiffviewOpen -C" .. vim.fn.fnameescape(choice))
		end
	end)
end

local function diffBranch()
	vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", "main" })
	local base = vim.v.shell_error == 0 and "main" or "master"
	vim.cmd("DiffviewOpen " .. base .. "...HEAD")
end

local function hunkJump(key, direction)
	return function()
		if vim.wo.diff then
			vim.cmd.normal({ key, bang = true })
		else
			require("gitsigns").nav_hunk(direction)
		end
	end
end

local function fileReference()
	local range = tostring(vim.fn.line("."))
	if vim.fn.mode():match("[vV\22]") then
		local first, last = vim.fn.line("v"), vim.fn.line(".")
		first, last = math.min(first, last), math.max(first, last)
		range = first == last and tostring(first) or first .. "-" .. last
	end
	return "@" .. vim.fn.expand("%:.") .. "#L" .. range
end

local function copyForClaude(text)
	vim.fn.setreg("+", text)
	vim.notify("Copied " .. text)
end

local function copyReference()
	local visual = vim.fn.mode():match("[vV\22]")
	copyForClaude(fileReference())
	if visual then
		vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
	end
end

local function copyReferenceWithDiagnostic()
	local lines = { fileReference() }
	for _, d in ipairs(vim.diagnostic.get(0, { lnum = vim.fn.line(".") - 1 })) do
		table.insert(lines, d.message)
	end
	copyForClaude(table.concat(lines, "\n"))
end

local function salesforceKeymaps()
	local function bmap(lhs, rhs, desc, silent)
		vim.keymap.set("n", lhs, rhs, { buffer = true, silent = silent, desc = desc })
	end

	bmap("<leader>Sd", function()
		vim.cmd("split | terminal sf project deploy start --source-dir " .. vim.fn.expand("%") .. " --wait 10")
	end, "Deploy current file", true)
	bmap("<leader>St", function()
		local filename = vim.fn.expand("%:t:r")
		vim.cmd("split | terminal sf force apex test run --classnames " .. filename .. " --resultformat human")
	end, "Test current class", true)
	bmap("<leader>Sr", function()
		vim.cmd("split | terminal sf project retrieve start --source-dir " .. vim.fn.expand("%") .. " --json")
	end, "Retrieve current file", true)
	bmap("<leader>So", ":!sf config set target-org ", "Set target org", false)
end

function M.setup()
	---- General ----
	map("n", "<C-Up>", ":resize -2<CR>", "Decrease height")
	map("n", "<C-Down>", ":resize +2<CR>", "Increase height")
	map("n", "<C-Left>", ":vertical resize -2<CR>", "Decrease width")
	map("n", "<C-Right>", ":vertical resize +2<CR>", "Increase width")

	map("n", "ss", ":split<CR>", "Split")
	map("n", "vv", ":vsplit<CR>", "Vertical split")
	map("n", "tss", ":new<CR>:terminal<CR>", "Terminal split")
	map("n", "tvv", ":vnew<CR>:terminal<CR>", "Terminal vertical split")
	map("n", "//", ":noh<CR>", "Clear highlight")

	map("n", "<S-l>", ":bnext<CR>", "Next buffer")
	map("n", "<S-h>", ":bprevious<CR>", "Previous buffer")
	map("n", "<Leader>qq", ":bd<CR>", "Close buffer")

	map({ "n", "v" }, "<Leader>y", '"+y', "Yank to clipboard")
	map("n", "<Leader>p", '"+p', "Paste from clipboard")

	map("v", "<", "<gv", "Indent left")
	map("v", ">", ">gv", "Indent right")

	map("n", "<Leader>e", ":NvimTreeToggle<CR>", "File tree")

	---- Find ----
	map("n", "<leader>ff", "<cmd>Telescope find_files previewer=false theme=get_dropdown<CR>", "Files")
	map("n", "<leader>fg", "<cmd>Telescope live_grep<CR>", "Grep")
	map("n", "<leader>fw", "<cmd>Telescope grep_string<CR>", "Word under cursor")
	map("n", "<leader>fb", "<cmd>Telescope buffers theme=ivy<CR>", "Buffers")
	map("n", "<leader>fo", "<cmd>Telescope oldfiles<CR>", "Recent files")
	map("n", "<leader>f/", "<cmd>Telescope current_buffer_fuzzy_find<CR>", "In buffer")
	map("n", "<leader>fs", "<cmd>Telescope lsp_document_symbols<CR>", "Symbols")
	map("n", "<leader>fm", "<cmd>Telescope marks bufnr=0<CR>", "Marks")
	map("n", "<leader>fr", "<cmd>Telescope resume<CR>", "Resume last picker")
	map("n", "<leader>fh", "<cmd>Telescope help_tags<CR>", "Help")

	---- LSP ----
	map("n", "gd", vim.lsp.buf.definition, "Definition")
	map("n", "gD", vim.lsp.buf.declaration, "Declaration")
	map("n", "gi", vim.lsp.buf.implementation, "Implementation")
	map("n", "K", vim.lsp.buf.hover, "Hover")
	map("n", "gR", "<cmd>Telescope lsp_references<CR>", "References")
	map("n", "gy", "<cmd>Telescope lsp_type_definitions<CR>", "Type definition")
	map("n", "]d", function()
		vim.diagnostic.jump({ count = 1, float = true })
	end, "Next diagnostic")
	map("n", "[d", function()
		vim.diagnostic.jump({ count = -1, float = true })
	end, "Previous diagnostic")
	map("n", "<leader>lr", vim.lsp.buf.rename, "Rename")
	map({ "n", "v" }, "<leader>la", vim.lsp.buf.code_action, "Code action")
	map({ "n", "v" }, "<leader>lf", function()
		require("conform").format({ lsp_fallback = true, timeout_ms = 5000 })
	end, "Format")
	map("n", "<leader>ld", vim.diagnostic.open_float, "Line diagnostic")
	map("n", "<leader>lD", "<cmd>Telescope diagnostics bufnr=0<CR>", "Buffer diagnostics")
	map("n", "<leader>li", "<cmd>Telescope lsp_implementations<CR>", "Implementations")
	map("n", "<leader>lR", "<cmd>LspRestart<CR>", "Restart LSP")

	---- Git ----
	map("n", "<leader>gd", "<cmd>DiffviewOpen<CR>", "Diff uncommitted")
	map("n", "<leader>gm", diffBranch, "Diff branch vs main")
	map("n", "<leader>gl", "<cmd>DiffviewOpen HEAD~1<CR>", "Diff last commit")
	map("n", "<leader>gw", diffWorktree, "Diff another worktree")
	map("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", "File history")
	map("n", "<leader>gH", "<cmd>DiffviewFileHistory<CR>", "Branch history")
	map("n", "<leader>gq", "<cmd>DiffviewClose<CR>", "Close diffview")
	map("n", "<leader>gg", "<cmd>LazyGit<CR>", "LazyGit")
	map("n", "<leader>gp", "<cmd>Gitsigns preview_hunk<CR>", "Preview hunk")
	map("n", "<leader>gs", "<cmd>Gitsigns stage_hunk<CR>", "Stage hunk")
	map("v", "<leader>gs", ":Gitsigns stage_hunk<CR>", "Stage hunk")
	map("n", "<leader>gr", "<cmd>Gitsigns reset_hunk<CR>", "Reset hunk")
	map("v", "<leader>gr", ":Gitsigns reset_hunk<CR>", "Reset hunk")
	map("n", "<leader>gb", "<cmd>Gitsigns blame_line<CR>", "Blame line")
	map("n", "]c", hunkJump("]c", "next"), "Next hunk")
	map("n", "[c", hunkJump("[c", "prev"), "Previous hunk")

	---- Claude ----
	map({ "n", "v" }, "<leader>cy", copyReference, "Copy file reference")
	map("n", "<leader>cd", copyReferenceWithDiagnostic, "Copy reference + diagnostic")

	---- Salesforce ----
	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("_salesforce_keymaps", { clear = true }),
		pattern = "apex",
		callback = salesforceKeymaps,
	})
end

return M
