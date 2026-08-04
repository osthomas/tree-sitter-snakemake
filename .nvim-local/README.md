Example of Neovim setup using tree-sitter-snakemake build from this project.

## Usage

- `pixi run clean-nvim`
  Builds and then launches Neovim in one step (=
  `nvim-build` + `nvim-local`).
- `pixi run nvim-build`
  Performs a clean compile of the grammar parsers from this project's sources and refreshes the local runtime.
- `pixi run nvim-local`
  Launches Neovim with the project-local config and the freshly built parsers.

### Pixi definition

The tasks are defined in `[tool.pixi.feature.nvim]` of `pyproject.toml`.
The `nvim` pixi feature provides the `neovim` dependency and sets `NVIM_APPNAME=nvim`, so Neovim reads only the project-local config and data under `.nvim-local/xdg/`, leaving your global configuration untouched.
The three tasks above target the `nvim` pixi environment by default (`default-environment = "nvim"`).

### Scripts

- `.nvim-local/bin/clean.sh`
  Removes copied query files and compiled parsers.
- `.nvim-local/bin/build.sh`
  Regenerates highlights, rebuilds parser C sources if needed, recompiles the parser shared libraries, and refreshes the copied query/config/theme files.
- `.nvim-local/bin/nvim-local`
  Starts Neovim from `.pixi/envs/nvim/bin/nvim` using only project-local config/data and the copied project-local runtime.
- `.nvim-local/bin/xdg/`
  Source files for the project-local Neovim config and colorscheme copied by the build script.
