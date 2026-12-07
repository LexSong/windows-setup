:: bootstrap.cmd -- set up a fresh Windows machine from zero.
::
:: On a fresh machine, open a regular (non-admin) cmd prompt and run:
::
::     curl -LO https://raw.githubusercontent.com/LexSong/windows-setup/main/bootstrap.cmd
::     bootstrap.cmd
::
:: Linear on purpose: every step carries "|| exit /b" so the script stops
:: at the first failure (batch keeps going on errors by default). Echo is
:: left ON so the failing line is visible. The few lines WITHOUT the guard
:: are allowed to fail so a crashed run can simply be re-run.

setlocal

:: Set HOME permanently (setx writes the user environment in the registry).
:: MSYS2 honors an existing HOME env var instead of /home/<user>, so fish
:: reads ~/.config/fish from the real Windows home. This is the only glue.
setx HOME "%USERPROFILE%" || exit /b

:: Keep less from littering the home directory with a ~/.lesshst history file.
setx LESSHISTFILE "-" || exit /b

:: Keep the Pythons that uv installs out of reach of a bare `python`: no
:: executables in UV_PYTHON_BIN_DIR, and no Windows registry entries that the
:: `py` launcher and editors would find. setx does not reach this session, and
:: the uv tool installs below may download a Python, so set them here too.
setx UV_PYTHON_INSTALL_BIN 0 || exit /b
setx UV_PYTHON_INSTALL_REGISTRY 0 || exit /b
set "UV_PYTHON_INSTALL_BIN=0"
set "UV_PYTHON_INSTALL_REGISTRY=0"

:: --- Scoop (PowerShell only as a subprocess, just for the installer) ---
if not exist "%USERPROFILE%\scoop" powershell -NoProfile -ExecutionPolicy Bypass -Command "irm get.scoop.sh | iex" || exit /b
set "PATH=%USERPROFILE%\scoop\shims;%PATH%"

:: --- Scoop packages (snapshot of the working machine, 2026-07-22) ---

:: Git first -- scoop needs it to add the extras bucket below.
:: 7zip and aria2 are the helpers scoop uses for archives and downloads
call scoop install git 7zip aria2 || exit /b

:: extras bucket holds vcredist and the GUI apps
:: (re-adding an existing bucket fails harmlessly)
call scoop bucket add extras

:: Shells and editor
call scoop install msys2 neovim pwsh || exit /b

:: Neovim needs the VC++ runtime: install it system-wide, then drop the package.
call scoop install vcredist2022 || exit /b
call scoop uninstall vcredist2022 || exit /b

:: Essential command-line tools
call scoop install bat carapace-bin diffutils dust fd fzf just ripgrep scoop-search topgrade trashy || exit /b

:: Programming languages and dev tooling
call scoop install gcc jq nodejs ruff rust sqlite stylua taplo tree-sitter uv || exit /b

:: Multimedia
call scoop install avidemux ffmpeg IrfanView mpc-hc-fork || exit /b

:: Downloads, cloud sync, and backup
call scoop install megacmd qbittorrent rclone restic || exit /b

:: Android
call scoop install adb scrcpy || exit /b

:: Disk health, benchmark, and usage
call scoop install CrystalDiskInfo CrystalDiskMark spacesniffer || exit /b

:: Documents, diffs, and duplicate files
call scoop install czkawka krokiet pandoc typora winmerge || exit /b

:: Others
call scoop install innounp llama-swap mitmproxy nvidia-profile-inspector rapidee || exit /b

:: --- Fonts: "CaskaydiaMono Nerd Font", used by the Windows Terminal profile ---
call scoop bucket add nerd-fonts
call scoop install CascadiaMono-NF || exit /b

:: My own scoop bucket
call scoop bucket add my-scoop-bucket https://github.com/LexSong/my-scoop-bucket

:: --- uv's cache lives on D: ---
:: The cache holds the multi-GB wheels (torch), and hardlinking into a venv only
:: works within one volume, so the cache belongs beside the projects on D: rather
:: than on C:. Scoop's uv manifest re-asserts UV_CACHE_DIR on every uv update, so
:: redirect the path it points at instead of the variable.
if not exist "D:\.uv-cache" mkdir "D:\.uv-cache" || exit /b
if not exist "%USERPROFILE%\scoop\persist\uv" mkdir "%USERPROFILE%\scoop\persist\uv" || exit /b
if not exist "%USERPROFILE%\scoop\persist\uv\cache" mklink /J "%USERPROFILE%\scoop\persist\uv\cache" "D:\.uv-cache" || exit /b

:: --- Python CLI tools (no global python -- everything through uv) ---
:: Scoop wrote the UV_* vars into the user environment (registry): new
:: shells get them, but this session must set them itself so uv places
:: tools in the persist dir.
set "UV_CACHE_DIR=%USERPROFILE%\scoop\persist\uv\cache"
set "UV_PYTHON_BIN_DIR=%USERPROFILE%\scoop\persist\uv\python\shims"
set "UV_PYTHON_INSTALL_DIR=%USERPROFILE%\scoop\persist\uv\python\versions"
set "UV_TOOL_BIN_DIR=%USERPROFILE%\scoop\persist\uv\tools\shims"
set "UV_TOOL_DIR=%USERPROFILE%\scoop\persist\uv\tools\versions"
:: also put the tool shims on PATH, or every install below prints a warning
set "PATH=%UV_TOOL_BIN_DIR%;%PATH%"
uv tool install gallery-dl || exit /b
uv tool install git-filter-repo || exit /b
uv tool install huggingface-hub || exit /b
uv tool install pre-commit || exit /b
uv tool install yt-dlp || exit /b
uv tool install git+https://github.com/LexSong/my-python-cookiecutter || exit /b
uv tool install git+https://github.com/LexSong/yt-sub-txt || exit /b

:: --- npm global tools ---
:: nodejs has no scoop shims; it lives on PATH via the user environment
:: (registry), which this session doesn't see -- add it manually.
set "PATH=%USERPROFILE%\scoop\apps\nodejs\current\bin;%USERPROFILE%\scoop\apps\nodejs\current;%PATH%"
:: npm itself first: the global copy lives in the persist dir, so it
:: survives nodejs updates (the bundled one is replaced each update)
call npm install -g npm || exit /b
call npm install -g prettier pyright || exit /b

:: --- Dotfiles: tracked in this repo, symlinked into home ---
:: (needs Developer Mode for symlinks without admin -- see README.md)
if not exist "%USERPROFILE%\windows-setup" (git clone https://github.com/LexSong/windows-setup "%USERPROFILE%\windows-setup" || exit /b)
if not exist "%USERPROFILE%\windows-setup\dotfiles\windows-terminal-settings" (git clone https://github.com/LexSong/windows-terminal-settings "%USERPROFILE%\windows-setup\dotfiles\windows-terminal-settings" || exit /b)
git -C "%USERPROFILE%\windows-setup\dotfiles\windows-terminal-settings" config --local include.path ../.gitconfig-filters || exit /b
:: Each line replaces a home file with a symlink to the repo copy, so in-place
:: edits show up as git diffs here. -Force replaces an existing file or link
:: and creates missing folders.
set "DOTFILES=%USERPROFILE%\windows-setup\dotfiles"
pwsh -NoProfile -Command "New-Item -ItemType SymbolicLink -Force -Path '%USERPROFILE%\.gitconfig' -Target '%DOTFILES%\.gitconfig'" || exit /b
pwsh -NoProfile -Command "New-Item -ItemType SymbolicLink -Force -Path '%APPDATA%\yt-dlp\config' -Target '%DOTFILES%\yt-dlp.config'" || exit /b
pwsh -NoProfile -Command "New-Item -ItemType SymbolicLink -Force -Path '%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json' -Target '%DOTFILES%\windows-terminal-settings\settings.json'" || exit /b
:: ripgrep has no default config location, so it needs no link. It reads the
:: file this variable names, and the repo copy can be that file.
setx RIPGREP_CONFIG_PATH "%DOTFILES%\.ripgreprc" || exit /b

:: --- User PATH: replace it with the tracked list, after the steps that add to it ---
pwsh -NoProfile -File "%USERPROFILE%\windows-setup\scripts\user-path.ps1" -Overwrite || exit /b

:: --- MSYS2 + fish (the daily shell) ---
:: The setup lives in the clone, so this step comes after it.
call "%USERPROFILE%\windows-setup\scripts\update-msys2.cmd" || exit /b
:: adds fish.cmd (and fish) as scoop shims -- the WT profile calls fish.cmd directly
call scoop shim add fish "%USERPROFILE%\scoop\shims\msys2.cmd" -- -full-path -shell fish || exit /b

:: --- Fish config ---
if not exist "%USERPROFILE%\.config\fish" (git clone https://github.com/LexSong/fish "%USERPROFILE%\.config\fish" || exit /b)

:: --- Neovim config ---
if not exist "%LOCALAPPDATA%\nvim" (git clone https://github.com/LexSong/nvim "%LOCALAPPDATA%\nvim" || exit /b)

echo Done. Open the "MSYS2 Fish" profile in Windows Terminal.
echo See README.md for the remaining steps (WSL, Docker Sandboxes).
