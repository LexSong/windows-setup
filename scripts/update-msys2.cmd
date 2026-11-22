:: Install or update MSYS2 and fish. Bootstrap calls this; afterwards run it by
:: hand to update the MSYS2 tree.
:: Scoop replaces the whole tree on update and keeps only home, so no MSYS2
:: process may run, and fish has to be installed again. That cannot happen from
:: fish's update-all, so msys2 stays on scoop hold and only this script updates it.
call scoop unhold msys2
call scoop update msys2 || exit /b
call scoop hold msys2 || exit /b

set "MSYS2=%USERPROFILE%\scoop\apps\msys2\current"
:: From MSYS2 2026-11-20, /etc/profile runs the post-install scripts only when
:: HOME does not exist yet. Our HOME always exists, so we run them here; one of
:: them creates the pacman keyring.
"%MSYS2%\usr\bin\bash.exe" -lc "for f in /etc/post-install/*.post; do . $f; done" || exit /b
:: -Syu runs twice on purpose: the first pass may upgrade only the core
:: (msys2-runtime, pacman) and stop there; the second pass updates the rest.
"%MSYS2%\usr\bin\pacman.exe" -Syu --noconfirm || exit /b
"%MSYS2%\usr\bin\pacman.exe" -Syu --noconfirm || exit /b
"%MSYS2%\usr\bin\pacman.exe" -S --needed --noconfirm fish || exit /b
