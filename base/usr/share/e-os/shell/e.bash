# e os: in an interactive terminal, a line that isn't a command goes to e.
# So "show disk space" works without typing e first.
E_OS_WORDS=1
command_not_found_handle() {
  if [[ -n "${E_OS_WORDS:-}" && -z "${E_OS_IN_E:-}" ]] && command -v e >/dev/null 2>&1; then
    E_OS_IN_E=1 e "$@"
    return $?
  fi
  printf 'bash: %s: command not found\n' "$1" >&2
  return 127
}
