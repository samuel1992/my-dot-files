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

local function mainBranch()
	vim.fn.system({ "git", "rev-parse", "--verify", "--quiet", "main" })
	return vim.v.shell_error == 0 and "main" or "master"
end

local function diffBranch()
	vim.cmd("DiffviewOpen " .. mainBranch() .. "...HEAD")
end

local function forkPoint()
	local output = vim.fn.system({ "git", "merge-base", mainBranch(), "HEAD" })
	if vim.v.shell_error ~= 0 then
		return nil
	end
	return vim.trim(output)
end

local inlineDiffOn = false
local inlineDiffBase = nil

-- The colorscheme gives all of these the cursorline background, so the diff is invisible.
local inlineDiffColours = {
	GitSignsAddLn = "#0f3d2e",
	GitSignsChangeLn = "#3b3a12",
	GitSignsDeleteVirtLn = "#4b1f26",
	GitSignsAddInline = "#1f6b47",
	GitSignsChangeInline = "#6b6a1f",
	GitSignsDeleteInline = "#8a2f38",
	GitSignsAddLnInline = "#1f6b47",
	GitSignsChangeLnInline = "#6b6a1f",
	GitSignsDeleteLnInline = "#8a2f38",
	GitSignsDeleteVirtLnInLine = "#8a2f38",
}

local function inlineDiffHighlights()
	for group, bg in pairs(inlineDiffColours) do
		vim.api.nvim_set_hl(0, group, { bg = bg })
	end
end

local function setInlineDiff(enabled)
	local gitsigns = require("gitsigns")
	gitsigns.toggle_linehl(enabled)
	gitsigns.toggle_word_diff(enabled)
	require("gitsigns.config").config.show_deleted = enabled
end

local function inlineDiffOff()
	setInlineDiff(false)
	require("gitsigns").reset_base(true)
	inlineDiffOn = false
	inlineDiffBase = nil
end

local function repoRoot()
	return vim.trim(vim.fn.system({ "git", "rev-parse", "--show-toplevel" }))
end

local function diffPreviewer(base, root)
	local putils = require("telescope.previewers.utils")
	return require("telescope.previewers").new_buffer_previewer({
		title = "Diff vs main",
		get_buffer_by_name = function(_, entry)
			return entry.value
		end,
		define_preview = function(self, entry)
			putils.job_maker({ "git", "--no-pager", "diff", base, "--", entry.value }, self.state.bufnr, {
				value = entry.value,
				bufname = self.state.bufname,
				cwd = root,
				callback = function(bufnr)
					if vim.api.nvim_buf_is_valid(bufnr) then
						putils.highlighter(bufnr, "diff")
					end
				end,
			})
		end,
	})
end

local function pickChangedFiles(base)
	if not base then
		return require("telescope.builtin").git_status()
	end

	local root = repoRoot()
	require("telescope.builtin").find_files({
		prompt_title = "Changed vs main",
		cwd = root,
		find_command = { "git", "diff", "--name-only", base },
		previewer = diffPreviewer(base, root),
	})
end

local function inlineDiffAgainst(base)
	require("gitsigns").change_base(base, true)
	inlineDiffHighlights()
	setInlineDiff(true)
	inlineDiffOn = true
	inlineDiffBase = base
	pickChangedFiles(base)
end

local function inlineDiffVsMain()
	local base = forkPoint()
	if not base then
		return vim.notify("No fork point found")
	end
	inlineDiffAgainst(base)
end

local function toggleInlineDiff()
	if inlineDiffOn then
		return inlineDiffOff()
	end
	inlineDiffAgainst(nil)
end

local function toggleInlineDiffVsMain()
	if inlineDiffOn then
		return inlineDiffOff()
	end
	inlineDiffVsMain()
end

local function pickInlineDiffFiles()
	if not inlineDiffOn then
		return inlineDiffVsMain()
	end
	pickChangedFiles(inlineDiffBase)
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

local function worktreeRoot(gitDir)
	if gitDir:match("/%.git$") then
		return gitDir:sub(1, -6)
	end

	local pointer = gitDir .. "/gitdir"
	if vim.fn.filereadable(pointer) == 0 then
		return nil
	end
	local root = (vim.fn.readfile(pointer)[1] or ""):gsub("/%.git$", "")
	return root
end

local function diffviewPath(name)
	local gitDir, rest = name:match("^diffview://(.-/%.git)/(.+)$")
	if not gitDir then
		return nil
	end

	local worktree, inWorktree = rest:match("^worktrees/([^/]+)/(.+)$")
	if worktree then
		gitDir, rest = gitDir .. "/worktrees/" .. worktree, inWorktree
	end

	local rev, path = rest:match("^([^/]+)/(.+)$")
	local root = worktreeRoot(gitDir)
	if root and path then
		path = root .. "/" .. path
	end
	return path, rev
end

local function bufferPath()
	local path, rev = diffviewPath(vim.api.nvim_buf_get_name(0))
	if not path then
		return vim.fn.expand("%:p"), nil
	end
	return path, rev:match("^%x+$")
end

local function revisionSuffix(rev)
	return rev and " (at " .. rev .. ")" or ""
end

local function rangeReference(first, last)
	local path, rev = bufferPath()
	local range = first == last and tostring(first) or first .. "-" .. last
	return "@" .. path .. "#L" .. range .. revisionSuffix(rev)
end

local function fileReference()
	local first, last = vim.fn.line("."), vim.fn.line(".")
	if vim.fn.mode():match("[vV\22]") then
		first, last = math.min(vim.fn.line("v"), last), math.max(vim.fn.line("v"), last)
	end
	return rangeReference(first, last)
end

local function hunkContaining(hunks, line)
	for _, hunk in ipairs(hunks) do
		local first = hunk.added.start
		local last = first + math.max(hunk.added.count, 1) - 1
		if line >= first and line <= last then
			return first, last
		end
	end
end

local function hunkReference()
	local first, last = hunkContaining(require("gitsigns").get_hunks(0) or {}, vim.fn.line("."))
	if not first then
		return fileReference()
	end
	return rangeReference(first, last)
end

local function diagnosticReference()
	local messages = {}
	for _, d in ipairs(vim.diagnostic.get(0, { lnum = vim.fn.line(".") - 1 })) do
		table.insert(messages, d.message)
	end

	if #messages == 0 then
		return fileReference()
	end
	return fileReference() .. " " .. table.concat(messages, "; ")
end

local function sendToClaude(text)
	require("config.claude").send(text)
end

local function liveReference()
	local reference = fileReference()
	if vim.fn.mode():match("[vV\22]") then
		vim.cmd.normal({ "\27", bang = true })
	end
	return reference
end

local function sendLineReference()
	sendToClaude(liveReference())
end

local function commentOnLines()
	local reference = liveReference()
	vim.ui.input({ prompt = "Claude: " }, function(input)
		if input and vim.trim(input) ~= "" then
			require("config.claude").submit(reference .. " " .. vim.trim(input))
		end
	end)
end

local function sendFileReference()
	local path, rev = bufferPath()
	sendToClaude("@" .. path .. revisionSuffix(rev))
end

local function sendDiagnosticReference()
	sendToClaude(diagnosticReference())
end

local function sendHunkReference()
	sendToClaude(hunkReference())
end

local function pickClaudePane()
	require("config.claude").pickPane()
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
	map("n", "<leader>gl", "<cmd>DiffviewOpen HEAD~1..HEAD<CR>", "Diff last commit")
	map("n", "<leader>gw", diffWorktree, "Diff another worktree")
	map("n", "<leader>gh", "<cmd>DiffviewFileHistory %<CR>", "File history")
	map("n", "<leader>gH", "<cmd>DiffviewFileHistory<CR>", "Branch history")
	map("n", "<leader>gq", "<cmd>DiffviewClose<CR>", "Close diffview")
	map("n", "<leader>gi", toggleInlineDiff, "Inline diff (uncommitted)")
	map("n", "<leader>gI", toggleInlineDiffVsMain, "Inline diff vs main")
	map("n", "<leader>gf", pickInlineDiffFiles, "Changed files")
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
	map({ "n", "v" }, "<leader>cc", commentOnLines, "Comment on line/selection")
	map({ "n", "v" }, "<leader>cr", sendLineReference, "Send line/selection reference")
	map("n", "<leader>cf", sendFileReference, "Send file reference")
	map("n", "<leader>cd", sendDiagnosticReference, "Send reference + diagnostic")
	map("n", "<leader>ch", sendHunkReference, "Send hunk reference")
	map("n", "<leader>cp", pickClaudePane, "Pick Claude pane")

	---- Salesforce ----
	vim.api.nvim_create_autocmd("FileType", {
		group = vim.api.nvim_create_augroup("_salesforce_keymaps", { clear = true }),
		pattern = "apex",
		callback = salesforceKeymaps,
	})
end

return M
