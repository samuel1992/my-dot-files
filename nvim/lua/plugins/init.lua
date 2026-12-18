return {
	-- Appearance
	{ "nvim-tree/nvim-tree.lua", opts = {} },
	{ "nvim-tree/nvim-web-devicons" },
	{ "lukas-reineke/indent-blankline.nvim", main = "ibl", opts = {} },
	{
		"https://gitlab.com/HiPhish/resolarized.nvim",
		lazy = false,
		priority = 1000,
		config = function()
			vim.cmd("colorscheme solarized-dark")
		end,
	},
	{
		"folke/which-key.nvim",
		event = "VeryLazy",
		opts = {
			spec = {
				{ "<leader>f", group = "find" },
				{ "<leader>g", group = "git" },
				{ "<leader>l", group = "lsp" },
				{ "<leader>c", group = "claude" },
				{ "<leader>h", group = "harpoon" },
				{ "<leader>S", group = "salesforce" },
			},
		},
	},

	-- Telescope
	{
		"nvim-telescope/telescope.nvim",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local actions = require("telescope.actions")
			local telescope = require("telescope")

			telescope.load_extension("harpoon")

			telescope.setup({
				defaults = {
					mappings = {
						i = {
							["<C-n>"] = actions.cycle_history_next,
							["<C-p>"] = actions.cycle_history_prev,

							["<C-j>"] = actions.move_selection_next,
							["<C-k>"] = actions.move_selection_previous,

							["<C-c>"] = actions.close,

							["<Down>"] = actions.move_selection_next,
							["<Up>"] = actions.move_selection_previous,

							["<CR>"] = actions.select_default,
							["<C-x>"] = actions.select_horizontal,
							["<C-v>"] = actions.select_vertical,
							["<C-t>"] = actions.select_tab,

							["<C-u>"] = actions.preview_scrolling_up,
							["<C-d>"] = actions.preview_scrolling_down,

							["<PageUp>"] = actions.results_scrolling_up,
							["<PageDown>"] = actions.results_scrolling_down,

							["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
							["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
							["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
							["<M-q>"] = actions.send_selected_to_qflist + actions.open_qflist,
							["<C-l>"] = actions.complete_tag,
							["<C-_>"] = actions.which_key, -- keys from pressing <C-/>
						},

						n = {
							["<esc>"] = actions.close,
							["<CR>"] = actions.select_default,
							["<C-x>"] = actions.select_horizontal,
							["<C-v>"] = actions.select_vertical,
							["<C-t>"] = actions.select_tab,

							["<Tab>"] = actions.toggle_selection + actions.move_selection_worse,
							["<S-Tab>"] = actions.toggle_selection + actions.move_selection_better,
							["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
							["<M-q>"] = actions.send_selected_to_qflist + actions.open_qflist,

							["j"] = actions.move_selection_next,
							["k"] = actions.move_selection_previous,
							["H"] = actions.move_to_top,
							["M"] = actions.move_to_middle,
							["L"] = actions.move_to_bottom,

							["<Down>"] = actions.move_selection_next,
							["<Up>"] = actions.move_selection_previous,
							["gg"] = actions.move_to_top,
							["G"] = actions.move_to_bottom,

							["<C-u>"] = actions.preview_scrolling_up,
							["<C-d>"] = actions.preview_scrolling_down,

							["<PageUp>"] = actions.results_scrolling_up,
							["<PageDown>"] = actions.results_scrolling_down,

							["?"] = actions.which_key,
						},
					},
				},
			})
		end,
	},

	-- Treesitter
	{
		"nvim-treesitter/nvim-treesitter",
		build = ":TSUpdate",
		config = function()
			require("nvim-treesitter.configs").setup({
				ensure_installed = {
					"lua",
					"python",
					"go",
					"elixir",
					"heex",
					"javascript",
					"typescript",
					"tsx",
					"html",
					"apex",
					"prisma",
					"json",
				},
				highlight = { enable = true },
				indent = { enable = true },
			})
		end,
	},

	-- LSP
	{
		"williamboman/mason.nvim",
		build = ":MasonUpdate",
		config = function()
			require("mason").setup()

			local mason_registry = require("mason-registry")
			local tools = {
				"stylua",
				"black",
				"isort",
				"prettier",
				"typescript-language-server",
				"eslint-lsp",
			}

			for _, tool in ipairs(tools) do
				local p = mason_registry.get_package(tool)
				if not p:is_installed() then
					p:install()
				end
			end
		end,
	},
	{
		"neovim/nvim-lspconfig",
		config = function()
			-- Lua
			vim.lsp.config("lua_ls", {})
			vim.lsp.enable("lua_ls")

			-- Python
			vim.lsp.config("pyright", {})
			vim.lsp.enable("pyright")

			-- Go
			vim.lsp.config("gopls", {})
			vim.lsp.enable("gopls")

			-- TypeScript/JavaScript.
			--
			-- tsserver is pinned to the *workspace* TypeScript when the project
			-- ships one, so the editor and `tsc --noEmit` agree on diagnostics
			-- instead of silently using whatever version ships with the LSP.
			local function workspace_tsserver(root_dir)
				if not root_dir then
					return nil
				end
				local candidates = vim.fs.find("node_modules", {
					path = root_dir,
					upward = true,
					type = "directory",
					limit = math.huge,
				})
				for _, node_modules in ipairs(candidates) do
					local lib = node_modules .. "/typescript/lib"
					if vim.fn.isdirectory(lib) == 1 then
						return lib
					end
				end
				return nil
			end

			vim.lsp.config("ts_ls", {
				before_init = function(_, config)
					local tsserver = workspace_tsserver(config.root_dir)
					if tsserver then
						config.init_options = vim.tbl_deep_extend("force", config.init_options or {}, {
							tsserver = { path = tsserver },
						})
					end
				end,
			})
			vim.lsp.enable("ts_ls")

			-- ESLint. This is what surfaces the project's actual rules in the
			-- buffer (typescript-eslint recommended + the complexity gate);
			-- it is a linter, not a formatter.
			vim.lsp.config("eslint", {
				settings = {
					useFlatConfig = true,
				},
			})
			vim.lsp.enable("eslint")

			-- HTML
			vim.lsp.config("html", {})
			vim.lsp.enable("html")

			-- Elixir
			vim.lsp.config("elixirls", {
				cmd = { "elixir-ls" },
			})
			vim.lsp.enable("elixirls")

			-- Apex LSP using local jar
			vim.lsp.config("apex_ls", {
				cmd = {
					"/usr/bin/java",
					"-cp",
					"/usr/local/bin/apex-jorje-lsp.jar",
					"-Ddebug.internal.errors=true",
					"-Ddebug.semantic.errors=false",
					"-Ddebug.completion.statistics=false",
					"-Dlwc.typegeneration.disabled=true",
					"apex.jorje.lsp.ApexLanguageServerLauncher",
				},
				filetypes = { "apex" },
				root_markers = { "sfdx-project.json", ".git" },
			})
			vim.lsp.enable("apex_ls")
		end,
	},

	-- Autocompletion
	{
		"hrsh7th/nvim-cmp",
		dependencies = {
			"hrsh7th/cmp-nvim-lsp",
			"L3MON4D3/LuaSnip",
		},
		config = function()
			local cmp = require("cmp")
			cmp.setup({
				snippet = {
					expand = function(args)
						require("luasnip").lsp_expand(args.body)
					end,
				},
				window = {
					completion = {
						border = "rounded",
						winhighlight = "Normal:CmpPmenu,FloatBorder:CmpPmenuBorder,CursorLine:PmenuSel,Search:None",
						scrollbar = false,
						col_offset = -3,
						side_padding = 0,
					},
					documentation = {
						border = "rounded",
						winhighlight = "Normal:CmpDoc",
						max_width = 80,
						max_height = 20,
					},
				},
				formatting = {
					format = function(entry, vim_item)
						vim_item.abbr = string.sub(vim_item.abbr, 1, 50)
						return vim_item
					end,
				},
				mapping = cmp.mapping.preset.insert({
					["<C-j>"] = cmp.mapping.select_next_item({ behavior = cmp.SelectBehavior.Insert }),
					["<C-k>"] = cmp.mapping.select_prev_item({ behavior = cmp.SelectBehavior.Insert }),
					["<C-h>"] = cmp.mapping.abort(),
					["<C-l>"] = cmp.mapping.confirm({ select = true }),
					["<Tab>"] = cmp.mapping.select_next_item(),
					["<S-Tab>"] = cmp.mapping.select_prev_item(),
					["<CR>"] = cmp.mapping.confirm({ select = true }),
					["<C-u>"] = cmp.mapping.scroll_docs(-4),
					["<C-d>"] = cmp.mapping.scroll_docs(4),
				}),
				sources = {
					{ name = "nvim_lsp" },
				},
			})
		end,
	},

	-- Git
	{ "lewis6991/gitsigns.nvim", opts = {} },
	{
		"kdheepak/lazygit.nvim",
		cmd = {
			"LazyGit",
			"LazyGitConfig",
			"LazyGitCurrentFile",
			"LazyGitFilter",
			"LazyGitFilterCurrentFile",
		},
		-- optional for floating window border decoration
		dependencies = {
			"nvim-lua/plenary.nvim",
		},
	},

	-- Formatting
	{
		"stevearc/conform.nvim",
		config = function()
			require("conform").setup({
				formatters_by_ft = {
					lua = { "stylua" },
					python = { "isort", "black" },
					javascript = { "prettier" },
					typescript = { "prettier" },
					json = { "prettier" },
					html = { "prettier" },
					css = { "prettier" },
					markdown = { "prettier" },
					go = { "gofmt", "goimports" },
				},
			})
		end,
	},

	-- Tmux integration with nvim
	{
		"aserowy/tmux.nvim",
		config = function()
			require("tmux").setup({
				copy_sync = {
					enable = false,
				},
			})
		end,
	},

	-- Markdown previewer
	{
		"iamcco/markdown-preview.nvim",
		cmd = { "MarkdownPreviewToggle", "MarkdownPreview", "MarkdownPreviewStop" },
		build = "cd app && yarn install",
		init = function()
			vim.g.mkdp_filetypes = { "markdown" }
		end,
		ft = { "markdown" },
	},

	{
		"mistricky/codesnap.nvim",
		tag = "v2.0.0-beta.17",
		opts = {
			show_line_number = true,
			highlight_color = "#ffffff20",
			show_workspace = true,
			snapshot_config = {
				theme = "candy",
				window = {
					mac_window_bar = false,
					shadow = {
						radius = 0,
						color = "#00000000",
					},
					margin = {
						x = 15,
						y = 15,
					},
					border = {
						width = 0,
						color = "#ffffff00",
					},
					title_config = {
						color = "#ffffff",
						font_family = "Pacifico",
					},
				},
				themes_folders = {},
				fonts_folders = {},
				line_number_color = "#495162",
				command_output_config = {
					prompt = "❯",
					font_family = "CaskaydiaCove Nerd Font",
					prompt_color = "#F78FB3",
					command_color = "#98C379",
					string_arg_color = "#ff0000",
				},
				code_config = {
					font_family = "CaskaydiaCove Nerd Font",
					breadcrumbs = {
						enable = true,
						separator = "/",
						color = "#80848b",
						font_family = "CaskaydiaCove Nerd Font",
					},
				},
				watermark = {
					content = "CodeSnap.nvim",
					font_family = "Pacifico",
					color = "#ffffff",
				},
				background = {
					start = {
						x = 0,
						y = 0,
					},
					["end"] = {
						x = "max",
						y = 0,
					},
					stops = {
						{
							position = 0,
							color = "#6bcba5",
						},
						{
							position = 1,
							color = "#caf4c2",
						},
					},
				},
			},
		},
	},

	-- Harpoon
	{
		"ThePrimeagen/harpoon",
		branch = "harpoon2",
		dependencies = { "nvim-lua/plenary.nvim" },
		config = function()
			local harpoon = require("harpoon")
			local telescope = require("telescope")

			harpoon.setup({
				settings = { save_on_toggle = true },
			})

			vim.keymap.set("n", "<C-e>", function()
				harpoon.ui:toggle_quick_menu(harpoon:list())
			end, { desc = "Harpoon menu" })

			vim.keymap.set("n", "<leader>ha", function()
				harpoon:list():add()
			end, { desc = "Add file" })
			vim.keymap.set("n", "<leader>hd", function()
				harpoon:list():remove()
			end, { desc = "Remove file" })
			vim.keymap.set("n", "<leader>hm", telescope.extensions.harpoon.marks, { desc = "Marks" })

			vim.keymap.set("n", "<C-p>", function()
				harpoon:list():prev()
			end, { desc = "Previous" })
			vim.keymap.set("n", "<C-n>", function()
				harpoon:list():next()
			end, { desc = "Next" })
		end,
	},

	-- Diffview
	{ "sindrets/diffview.nvim", dependencies = { "nvim-lua/plenary.nvim" }, opts = {} },
}
