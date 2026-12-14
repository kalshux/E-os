# e os: in an interactive terminal, a line that isn't a command goes to e.
command_not_found_handler() {
  if [[ -o interactive && -z "${E_OS_IN_E:-}" ]] && (( $+commands[e] )); then
    E_OS_IN_E=1 e "$@"
    return $?
  fi
  print -u2 "zsh: command not found: $1"
  return 127
}
