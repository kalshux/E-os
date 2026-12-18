# e os: programs you install for yourself run like any other. pip, pipx and
# many install scripts put them in ~/.local/bin, cargo in ~/.cargo/bin, go
# in ~/go/bin and gem in a folder named after the Ruby version. Your own
# folders come first, as on Fedora; the others last.
for _e_os_dir in "$HOME/bin" "$HOME/.local/bin"; do
  case ":$PATH:" in *":$_e_os_dir:"*) ;; *) PATH="$_e_os_dir:$PATH" ;; esac
done
for _e_os_dir in "$HOME/.cargo/bin" "$HOME/go/bin" "$HOME"/.local/share/gem/ruby/*/bin; do
  case "$_e_os_dir" in *"/*/"*) continue ;; esac
  case ":$PATH:" in *":$_e_os_dir:"*) ;; *) PATH="$PATH:$_e_os_dir" ;; esac
done
unset _e_os_dir
export PATH

# "pip install" from a project's instructions works: as you, pip puts it in
# your own folder (~/.local), as it did everywhere before 2023. With sudo this
# is gone, so Arch's guard still keeps pip away from the system's Python.
if [ "$(id -u)" -ne 0 ]; then
  export PIP_BREAK_SYSTEM_PACKAGES=1
fi
