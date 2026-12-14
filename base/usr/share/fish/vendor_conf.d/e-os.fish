# e os: in an interactive terminal, a line that isn't a command goes to e.
if status is-interactive; and command -q e
    function fish_command_not_found
        if set -q E_OS_IN_E
            __fish_default_command_not_found_handler $argv
            return
        end
        env E_OS_IN_E=1 e $argv
    end
end
