local M = {}

local paneFormat = table.concat({
	"#{pane_id}",
	"#{pane_current_command}",
	"#{@pane_name}",
	"#{pane_current_path}",
	"#{session_name}:#{window_index}.#{pane_index}",
	"#{pane_title}",
}, "\t")

local function parsePane(line)
	local f = vim.split(line, "\t", { plain = true })
	return { id = f[1], command = f[2] or "", name = f[3] or "", path = f[4] or "", address = f[5] or "", title = f[6] or "" }
end

-- Not the title: Claude Code swaps its leading glyph for a spinner while it works.
local function isClaude(pane)
	if pane.id == vim.env.TMUX_PANE then
		return false
	end
	return pane.command == "claude" or pane.command:match("^%d+%.%d+%.%d+$") ~= nil or pane.name:match("claude$") ~= nil
end

local function underCwd(pane)
	local cwd = vim.fn.getcwd()
	return pane.path == cwd or vim.startswith(pane.path, cwd .. "/")
end

local function listPanes(scope)
	local argv = { "tmux", "list-panes" }
	vim.list_extend(argv, scope)
	vim.list_extend(argv, { "-F", paneFormat })

	local lines = vim.fn.systemlist(argv)
	if vim.v.shell_error ~= 0 then
		return {}
	end
	return vim.tbl_map(parsePane, lines)
end

local function allPanes()
	return listPanes({ "-a" })
end

local function windowPanes()
	return listPanes({ "-t", vim.env.TMUX_PANE })
end

local function claudePanes(panes)
	return vim.tbl_filter(isClaude, panes)
end

local function formatPane(p)
	return p.address .. "  " .. (p.name ~= "" and p.name or p.command) .. "  " .. p.title
end

local function choose(panes, callback)
	vim.ui.select(panes, { prompt = "Claude pane", format_item = formatPane }, function(pane)
		if pane then
			vim.g.claude_pane = pane.id
		end
		callback(pane)
	end)
end

local function pinnedPane()
	for _, pane in ipairs(allPanes()) do
		if pane.id == vim.g.claude_pane then
			return pane
		end
	end
end

local function resolveInWindow(panes, callback)
	if #panes == 1 then
		return callback(panes[1])
	end

	local nearby = vim.tbl_filter(underCwd, panes)
	if #nearby == 1 then
		return callback(nearby[1])
	end
	choose(panes, callback)
end

local function resolveAnywhere(callback)
	local panes = claudePanes(allPanes())
	if #panes == 0 then
		return callback(nil)
	end

	local nearby = vim.tbl_filter(underCwd, panes)
	if #nearby == 1 then
		return callback(nearby[1])
	end
	choose(#nearby > 1 and nearby or panes, callback)
end

local function resolvePane(callback)
	local pinned = vim.g.claude_pane and pinnedPane()
	if pinned then
		return callback(pinned)
	end

	local inWindow = claudePanes(windowPanes())
	if #inWindow > 0 then
		return resolveInWindow(inWindow, callback)
	end
	resolveAnywhere(callback)
end

local function copyToClipboard(text, reason)
	vim.fn.setreg("+", text)
	vim.notify(reason .. ": copied " .. text)
end

local function relativeToPane(pane, text)
	local shortened = text:gsub(vim.pesc("@" .. pane.path .. "/"), "@")
	return shortened
end

local function deliver(text, callback)
	text = text:gsub("[\r\n]", " ")
	if not vim.env.TMUX_PANE then
		return copyToClipboard(text, "No tmux")
	end

	resolvePane(function(pane)
		if not pane then
			return copyToClipboard(text, "No Claude pane")
		end
		callback(pane, relativeToPane(pane, text))
	end)
end

-- The leading space keeps "@path" a mention when the prompt already holds text.
local function typeText(id, text)
	vim.fn.system({ "tmux", "send-keys", "-t", id, "-l", "--", " " .. text })
end

local function focus(id)
	vim.fn.system({ "tmux", "select-window", "-t", id })
	vim.fn.system({ "tmux", "select-pane", "-t", id })
	vim.fn.system({ "tmux", "switch-client", "-t", id })
end

function M.send(text)
	deliver(text, function(pane, line)
		typeText(pane.id, line .. " ")
		focus(pane.id)
	end)
end

function M.submit(text)
	deliver(text, function(pane, line)
		typeText(pane.id, line)
		vim.fn.system({ "tmux", "send-keys", "-t", pane.id, "Enter" })
		vim.notify("Sent to " .. pane.address)
	end)
end

function M.pickPane()
	local panes = claudePanes(allPanes())
	if #panes == 0 then
		return vim.notify("No Claude pane found")
	end

	choose(panes, function(pane)
		if pane then
			vim.notify("Claude pane: " .. pane.address)
		end
	end)
end

return M
