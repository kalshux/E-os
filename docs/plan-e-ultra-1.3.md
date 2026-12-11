# e ultra 1.3 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make e ultra stop failing on installs like "f droid", and let it update itself. It should
edit config files (NixOS configuration.nix included) safely, with a backup,
a check and an automatic undo. It should install from other sources, take
plugins, and hand coding requests to an AI.

**Architecture:** The new features live in focused bash modules under
`lib/`, sourced by `e` like the existing ones. `e` only gains phrase
matching that sets `CMD`, `INTENT` and `IS_DESTRUCTIVE`. `CMD` may call
functions from the modules, because `e` runs it with `eval` in its own
shell, the same way `_e_simple_disk` works today. Every change to the
system still goes through the existing "→ command / Run it? [y/N]" flow,
and `e -n` still changes nothing.

**Tech Stack:** bash 4.3+, coreutils, diff. Optional tools are used only
when present: nix-instantiate, visudo, sshd, findmnt, pacman-conf,
python3, jq, flatpak, distrobox, podman, waydroid, claude, ollama.

**Spec:** `docs/design.md`, the section "e ultra changes".

## Global Constraints

- Repo: `/home/user/e-ultra-` (public). New modules go in `lib/`, tests in
  `tests/run.sh`.
- Every user-facing string goes through `_t`. Each new string is added to
  `/home/user/ad/i18n/keys.json` and translated in all 9 language files
  `/home/user/ad/i18n/{zh,hi,es,fr,ar,bn,pt,ru,ur}.py`. Then run
  `python3 /home/user/ad/i18n/gen.py es fr pt ru zh hi ur ar bn`.
- Nothing changes without the existing confirm flow. `e -n` must not
  write files or backups.
- Config edits always follow the same order: back up, change, check. If
  the check fails, restore the backup automatically.
- Backups go to `${XDG_DATA_HOME:-$HOME/.local/share}/e-ultra/backups/`,
  listed in `backups/index` (one line per backup:
  `epoch<TAB>original path<TAB>backup path`).
- `VERSION="1.3"` in `e`, `packaging/arch/PKGBUILD`,
  `packaging/fedora/e-ultra.spec` and `packaging/notes/1.3.md`.
- `shellcheck -S warning` stays clean on `e lib/*.sh tests/run.sh`. All
  of `tests/run.sh` passes.
- Commits are plain one-line messages, made with
  `git -c user.name=kalshux -c user.email=kalshux@users.noreply.github.com`,
  with no attribution lines.

## Review Focus

1. **Two real packages typed together** (`install vlc gimp`) must stay two
   packages. Joining words only happens through the alias table or when
   the joined name exists. Test: Task 4.
2. **NixOS configs in unusual shapes**: the stock commented-out example,
   a list on one line, no `with pkgs;`, or no list at all. e must either
   edit correctly or refuse and leave the file untouched. It must never
   leave a half-edited file. Test: Task 5.
3. **A missing check tool** (no nix-instantiate, no visudo): the edit
   still happens with a backup, and e says it couldn't check the file
   instead of claiming it's fine. Test: Task 2.
4. **Dry run with config commands**: `e -n set X to Y in pacman config`
   leaves the file and the backups folder untouched. Test: Task 3.
5. **Package existence unknown** (no package database, offline, or a
   manager e can't query): fall back to installing exactly what was
   typed, as 1.2 does, instead of claiming "not found". Test: Task 4.

---

### Task 1: Plugins

**Files:**
- Create: `lib/plugins.sh`
- Modify: `e`. Source the module next to the others (around line 136).
  Call the plugins right after the `_polite` block and before the first
  built-in matcher (about line 310). In `_explain` (around line 1315),
  add a case for `plugin`.
- Test: `tests/run.sh`

**Interfaces:**
- Produces: `_plugins_load` sources every `*.sh` file in
  `${E_PLUGIN_PATH:-/usr/share/e-ultra/plugins:/etc/e-ultra/plugins:${XDG_CONFIG_HOME:-$HOME/.config}/e-ultra/plugins}`,
  in that order.
- Produces: `_plugins_run` calls every function named `e_plugin_*`. It
  stops at the first one that sets `CMD`.
- Contract for plugin authors: a plugin reads `$I` (lowercased input)
  and `$INPUT`. It may set `CMD`, `INTENT` (it should start with
  `plugin`), `IS_DESTRUCTIVE` and `E_PLUGIN_WHY` (the explanation line).
  It may call any e helper (`_pkg`, `_q`, `_t`, `_cfg_*`).

- [ ] **Step 1:** Add a test. It writes
  `$XDG_CONFIG_HOME/e-ultra/plugins/hello.sh`, which defines
  `e_plugin_hello`: if `$I == "say hello"`, it sets
  `CMD="echo hello from plugin"`, `INTENT=plugin-hello` and
  `E_PLUGIN_WHY="Says hello."`. Assertions:
  `expect "echo hello from plugin" "say hello"` and
  `expect_says "Says hello." "say hello"`. Then remove the file and check
  `expect_not "hello from plugin" "show disk space"`.
- [ ] **Step 2:** Run `bash tests/run.sh`. The new checks should fail.
- [ ] **Step 3:** Implement `_plugins_load` and `_plugins_run`, and wire
  them into `e`. Plugins load before `set -f`. The old `E_HOOK` hook keeps
  working.
- [ ] **Step 4:** Run `bash tests/run.sh`. Everything should pass.
- [ ] **Step 5:** Commit with "Plugins: drop a script in ~/.config/e-ultra/plugins".

### Task 2: Safe config editing core

**Files:**
- Create: `lib/configs.sh`
- Test: `tests/run.sh` (call the functions directly with `source`)

**Interfaces:**
- `_cfg_path NAME`: prints the file for a name e knows, or NAME itself
  if it contains `/` or starts with `~`. Returns 1 for an unknown name.
  The known names:

  | Name | File |
  |---|---|
  | bash | `~/.bashrc` |
  | zsh | `~/.zshrc` |
  | fish | `~/.config/fish/config.fish` |
  | sway | `~/.config/sway/config` |
  | hyprland, hypr | `~/.config/hypr/hyprland.conf` |
  | i3 | `~/.config/i3/config` |
  | kitty | `~/.config/kitty/kitty.conf` |
  | alacritty | `~/.config/alacritty/alacritty.toml` |
  | foot | `~/.config/foot/foot.ini` |
  | waybar | `~/.config/waybar/config.jsonc` |
  | git | `~/.gitconfig` |
  | ssh | `~/.ssh/config` |
  | nvim, neovim | `~/.config/nvim/init.lua` |
  | pacman | `/etc/pacman.conf` |
  | makepkg | `/etc/makepkg.conf` |
  | mkinitcpio | `/etc/mkinitcpio.conf` |
  | fstab | `/etc/fstab` |
  | hosts | `/etc/hosts` |
  | hostname | `/etc/hostname` |
  | grub | `/etc/default/grub` |
  | sudoers | `/etc/sudoers` |
  | sshd | `/etc/ssh/sshd_config` |
  | nixos, nix | `${E_NIXOS_CONFIG:-/etc/nixos/configuration.nix}` |
  | dnf | `/etc/dnf/dnf.conf` |
  | apt | `/etc/apt/sources.list` |
  | environment | `/etc/environment` |
  | locale | `/etc/locale.conf` |

- `_cfg_backup FILE`: copies FILE into the backups folder (flattened
  name plus `.epoch`), adds a line to the index, and prints the backup
  path.
- `_cfg_check FILE`: returns 0 if the file is OK, 1 if it's broken (the
  reason goes to stdout), or 2 if it couldn't be checked. It picks the
  tool by file:

  | File | Check |
  |---|---|
  | `*.nix` | `nix-instantiate --parse` |
  | `*sudoers*` | `visudo -cf` |
  | `*sshd_config` | `sshd -t -f` |
  | `*fstab` | `findmnt --verify --tab-file` |
  | `*pacman.conf` | `pacman-conf --config` |
  | `*.json` | `python3 -m json.tool`, else `jq .` |
  | `*.toml` | python3 `tomllib` |
  | sway config | `sway -C -c` |
  | i3 config | `i3 -C -c` |
  | bash, `*.sh`, `/etc/default/grub` | `bash -n` |
  | zsh files | `zsh -n` |
  | `*.fish` | `fish -n` |
  | anything else | returns 2 |

- `_cfg_write FILE NEWFILE`: backs up FILE, copies NEWFILE over it (with
  `sudo tee` when FILE isn't writable), then runs `_cfg_check`. If the
  check returns 1, it restores the backup, prints "That change would
  break %s, so e put it back.", and returns 1. If the check returns 2, it
  prints "Couldn't check %s, but there's a backup: %s".
- `_cfg_restore_last [FILE]`: restores the newest backup, for FILE or
  for whatever was changed last. It prints what it restored, or "No
  backups yet." and returns 1.

- [ ] **Step 1:** Add tests, using a temp dir and
  `source "$ROOT/lib/configs.sh"` in a subshell:
  - Writing valid JSON over a JSON file returns 0, and the index has one
    line.
  - Writing `{"a":` over `{"a":1}` returns 1, and the file still reads
    `{"a":1}`.
  - With `PATH` set to a dir that has only coreutils and diff, a `.nix`
    write returns 0 and prints "Couldn't check".
  - `_cfg_restore_last` puts back the previous content.
  - `_cfg_path pacman` prints `/etc/pacman.conf`, and `_cfg_path nope`
    returns 1.
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement the functions above in `lib/configs.sh` and
  source it from `e`.
- [ ] **Step 4:** Run the tests. They should pass, and shellcheck should
  be clean.
- [ ] **Step 5:** Commit with "Back up and check config files before changing them".

### Task 3: Config commands

**Files:**
- Modify: `e`. Add a "CONFIG FILES" matcher block before the
  "SHOW / LIST" block. Add explanations to `_explain`, and add
  `config-*` to the confirm `case` using a new setting key.
- Modify: `lib/configs.sh`. Add `_cfg_edit` and `_cfg_set`.
- Modify: `lib/settings.sh`. Add the key `confirm_config` (default
  `yes`, label "Ask before changing config files").
- Test: `tests/run.sh`

**Interfaces:**
- Consumes: Task 2's `_cfg_path`, `_cfg_backup`, `_cfg_check`,
  `_cfg_write` and `_cfg_restore_last`.
- `_cfg_edit FILE`: backs up, then opens `${VISUAL:-${EDITOR:-nano}}`,
  or `sudoedit` if the file isn't writable. Afterwards it runs
  `_cfg_check`. If that returns 1, it asks "Undo your change? [Y/n]".
- `_cfg_set FILE KEY VALUE`: finds the first line matching
  `^[#;[:space:]]*KEY[[:space:]]*=`. It replaces that line with KEY and
  VALUE, keeping the original spacing around `=` and removing a comment
  mark. If there's no such line, it appends `KEY = VALUE`. The change is
  written through `_cfg_write`, and then `diff -u` of the old and new
  content is printed. For `*.nix` files it calls Task 5's `_nixos_set`
  instead.
- Phrases:

  | Phrase | Result |
  |---|---|
  | `edit|open|change <name> config`, `edit config for <name>`, `edit <path>` when it's a config path | `CMD="_cfg_edit <path>"`, `INTENT=config-edit` |
  | `set <key> to <value> in <name> config`, `set <key> = <value> in <name> config` | `CMD="_cfg_set <path> <key> <value>"`, `INTENT=config-set`, `IS_DESTRUCTIVE=true` |
  | `undo (last|my) config change`, `restore <name> config` | `CMD="_cfg_restore_last [path]"`, `INTENT=config-undo`, `IS_DESTRUCTIVE=true` |
  | `where is <name> config`, `show <name> config` | `CMD="cat <path>"`, `INTENT=config-show` |

- [ ] **Step 1:** Add tests:
  - `expect "_cfg_edit $HOME/.config/sway/config" "edit sway config"`
  - `expect "_cfg_set /etc/pacman.conf ParallelDownloads 10" "set ParallelDownloads to 10 in pacman config"`
  - `expect "_cfg_restore_last" "undo last config change"`
  - Functional `_cfg_set` on a temp file:
    - `#ParallelDownloads = 5` becomes `ParallelDownloads = 10`
    - `Color` is untouched
    - a missing key is appended
    - `key=value` style keeps no spaces
  - Dry run: `e -n set Color to yes in <tempfile> config` leaves the file
    and the backups folder unchanged.
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement the phrases, `_cfg_edit`, `_cfg_set`, the
  setting and the explanations. Translate the new strings.
- [ ] **Step 4:** Run the tests and shellcheck. They should pass.
- [ ] **Step 5:** Commit with "Edit, change and undo config files by name".

### Task 4: Installs that find the right name

**Files:**
- Create: `lib/pkgnames.sh` and `lib/pkgnames.tsv`
- Modify: `e`. In the install branch (around line 1037), run the result
  of `_pkg_list` through `_pkg_resolve`. In the failure hints (around
  line 1500), suggest names with `_pkg_suggest`.
- Test: `tests/run.sh`. Put stub `pacman`, `apt-cache` and `flatpak`
  scripts in `$SANDBOX/bin`, at the front of `PATH`, only for these
  tests.

**Interfaces:**
- `lib/pkgnames.tsv` has one app per line:
  `aliases<TAB>pacman<TAB>apt<TAB>dnf<TAB>nix<TAB>flatpak`. Aliases are
  separated by commas. `-` means the manager doesn't have it, and
  `aur:NAME` means it's in the AUR. Include at least these apps:
  - `f droid,fdroid,f-droid` gets `@android` in every column
  - play store
  - vs code
  - google chrome
  - obs studio
  - libre office
  - discord
  - spotify
  - steam
  - telegram
  - firefox
  - brave
  - android studio
  - zoom
  - vlc
  - gimp
  - claude code
  - node
  - python
  - java
  - docker
  - waydroid
- `_pkg_exists NAME`: returns 0 if NAME exists, 1 if it doesn't, or 2 if
  e can't tell. It uses the right tool for each manager:

  | Manager | Check |
  |---|---|
  | pacman | `pacman -Si` |
  | apt | `apt-cache show` |
  | dnf | `dnf info -q` |
  | zypper | `zypper -q info` |
  | xbps | `xbps-query -R` |
  | apk | `apk search -e` |
  | nix | `nix-instantiate --eval` on `(import <nixpkgs> {}).NAME.meta.name` |
  | brew | `brew info` |
  | anything else | returns 2 |

- `_pkg_resolve "w1 w2 ..."`: prints a space-separated list of resolved
  names. Each name is a package, or one of these markers:
  - `@android:NAME` for Android-only apps
  - `@aur:NAME` for apps only in the AUR
  - `@flatpak:ID` for apps only on Flathub
  - `@missing:WORD` for words it couldn't place

  It tries these in order:
  1. the longest alias match, scanning word runs left to right
  2. the words joined (`fdroid`), then hyphenated (`f-droid`)
  3. each word on its own

  If `_pkg_exists` returns 2 for everything, it prints the words
  unchanged.
- `_pkg_suggest WORD`: prints up to 5 names from `_pkg search`, filtered
  to names containing WORD.
- What `e` does with the result:
  - `@android:` sets `CMD="_e_android_app NAME"` (Task 6).
  - `@aur:` and `@flatpak:` set `CMD="_src_install aur|flathub NAME"`
    (Task 7).
  - `@missing:` prints "Can't find %s." with a "Did you mean: …" line
    from `_pkg_suggest`, then exits 1.

- [ ] **Step 1:** Add tests, with E_PKG_MGR=pacman and a stub `pacman`
  where `-Si` succeeds only for `vlc gimp obs-studio fdroidcl`:
  - `expect "pacman -S --needed --noconfirm vlc gimp" "install vlc gimp"`
  - `expect "obs-studio" "install obs studio"`
  - `expect "_e_android_app fdroid" "install f droid"`
  - `expect "_e_android_app fdroid" "install fdroid"`
  - `expect_says "Can't find" "install zzqx"`
  - With `E_PKG_MGR=unknown`, `install vlc` falls back to the typed name.
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement `lib/pkgnames.tsv`, `_pkg_exists`,
  `_pkg_resolve` and `_pkg_suggest`, and the handling in `e`. Translate
  the new strings.
- [ ] **Step 4:** Run the full suite. The existing install tests use
  E_PKG_MGR=apt with no apt database, so they take the "can't tell"
  path. They must still pass unchanged.
- [ ] **Step 5:** Commit with "Find the right package name before installing".

### Task 5: NixOS installs through configuration.nix

**Files:**
- Create: `lib/nixos.sh`
- Create: `tests/nixos/stock.nix`, `active.nix`, `oneline.nix`,
  `nolist.nix` (fixtures)
- Modify: `lib/distro.sh`. On NixOS, when the setting
  `nix_installs=config`, the nix-env and nix cases of `_pkg`
  change to:

  | Action | Command |
  |---|---|
  | install | `_nixos_install PKGS` |
  | remove | `_nixos_remove PKGS` |
  | update | `sudo nixos-rebuild switch --upgrade` |

- Modify: `lib/settings.sh`. Add the key `nix_installs`, which is
  `config` or `profile` (default `config`, label "NixOS: install through
  configuration.nix"). Only show it on NixOS.
- Test: `tests/run.sh`

**Interfaces:**
- Consumes: Task 2's `_cfg_backup`, `_cfg_check` and
  `_cfg_restore_last`. Consumes Task 4's `_pkg_exists`.
- `_nixos_is`: true if `${E_NIXOS_MARK:-/etc/NIXOS}` exists.
- `_nixos_add_pkgs FILE PKG...`: edits `environment.systemPackages`.
  - If the list is active, it adds each missing PKG on its own line
    before the closing `];`, with the same indent as the items. If the
    list has no `with pkgs;`, it uses `pkgs.PKG`.
  - If only the stock commented example exists, or there's no list, it
    adds
    `  environment.systemPackages = with pkgs; [\n    PKG\n  ];` before
    the last `}` of the file.
  - If it can't find the last `}`, it returns 1 without writing.
  - A PKG that's already there is skipped.
- `_nixos_remove_pkgs FILE PKG...`: deletes lines whose only token is
  `PKG` or `pkgs.PKG`, allowing a trailing `# comment`.
- `_nixos_set FILE OPTION VALUE`: replaces the value in an existing
  `OPTION = …;` line, or adds `  OPTION = VALUE;` before the last `}`.
- `_nixos_apply`: runs `sudo nixos-rebuild switch`. If that fails, it
  restores the newest backup of the config file through
  `_cfg_restore_last`, prints the rollback message below, and returns 1.
- `_nixos_install PKG...`:
  1. Checks each PKG with `_pkg_exists`.
  2. If any PKG has `meta.unfree == true` and allowUnfree isn't set,
     asks "%s isn't free software. Allow non-free apps in
     configuration.nix? [y/N]" and uses `_nixos_set` for
     `nixpkgs.config.allowUnfree true`.
  3. Edits the file through `_cfg_backup`, `_nixos_add_pkgs` and
     `_cfg_check`.
  4. Runs `_nixos_apply`. If the rebuild fails, it prints "The rebuild
     failed, so e put configuration.nix back." The system stays on its
     previous generation.
- `_nixos_remove PKG...`: the same flow, using `_nixos_remove_pkgs`.

- [ ] **Step 1:** Add tests that run on fixture copies, with
  `E_NIXOS_CONFIG` pointing at the copy:
  - The stock file gets a new active block containing `vlc`, and the
    commented example is untouched.
  - The active file gets `vlc` before `];` with the right indent, and a
    second add doesn't duplicate it.
  - The one-line list `[ vim git ]` becomes `[ vim git vlc ]`.
  - `nolist.nix` gets a new block.
  - Removing `vlc` brings back the original text.
  - `_nixos_set` sets `services.flatpak.enable true`, replacing an
    existing value or adding one.
  - Each result passes `nix-instantiate --parse` when that tool exists.
  - Dry run: with `E_NIXOS_MARK` set to a temp file and
    `E_PKG_MGR=nix-env`, `expect "_nixos_install vlc" "install vlc"`.
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement `lib/nixos.sh` and wire it into `_pkg` and
  settings. Translate the new strings.
- [ ] **Step 4:** Run the tests. Also parse every fixture result once by
  hand with the `nixos/nix` Docker image. They should pass.
- [ ] **Step 5:** Commit with "NixOS: install by editing configuration.nix, roll back if the rebuild fails".

### Task 6: Android apps through Waydroid

**Files:**
- Create: `lib/android.sh`
- Modify: `e`. Source it, add explanations, and handle the phrases
  `install android apps`, `run android apps` and `set up waydroid`.
- Test: `tests/run.sh`

**Interfaces:**
- Consumes: `_pkg_exists`, `_pkg`, `_nixos_set` and `_nixos_apply` (the
  rebuild step from Task 5), and `_src_install aur` (Task 7).
- `_e_android_app NAME`:
  1. Prints "%s is an Android app. e can run it with Waydroid, which
     runs Android apps on Linux." If the session isn't Wayland
     (`$WAYLAND_DISPLAY` is empty), it warns that Waydroid needs a
     Wayland desktop.
  2. Installs Waydroid if it's missing. NixOS uses `_nixos_set`
     `virtualisation.waydroid.enable true` and a rebuild. Other systems
     use their repos when `_pkg_exists waydroid`, then the AUR on
     pacman. Debian and Ubuntu use the official repo script
     (`https://repo.waydro.id`). Anything else gets a link to
     `https://docs.waydro.id`.
  3. Runs `sudo waydroid init` if `/var/lib/waydroid/waydroid.cfg` is
     missing (`-s GAPPS` for the Play Store).
  4. Starts the session in the background, then gets the app:
     - for F-Droid: downloads `https://f-droid.org/F-Droid.apk` to
       `~/Downloads` and runs `waydroid app install`
     - for the Play Store: tells you to sign in inside Waydroid

- [ ] **Step 1:** Add tests:
  - `expect "_e_android_app fdroid" "get f-droid"`
  - `expect "_e_android_app" "set up waydroid"`
  - `expect_says "Android app" "install f droid"` (no dry run, with a
    stubbed `waydroid` that's present and `WAYLAND_DISPLAY=wayland-0`,
    answering no)
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement `lib/android.sh` and the phrases. Translate
  the new strings.
- [ ] **Step 4:** Run the tests. They should pass.
- [ ] **Step 5:** Commit with "Android apps like F-Droid through Waydroid".

### Task 7: Install from other sources

**Files:**
- Create: `lib/sources.sh`
- Modify: `e`. In the install branch, before the plain install, match
  `^(install|get) (.+) from (aur|flathub|flatpak|ubuntu|debian|fedora|opensuse|alpine|void|arch)$`.
  Match the same for `remove|uninstall`.
- Test: `tests/run.sh`

**Interfaces:**
- `_src_install SRC NAME` and `_src_remove SRC NAME`:
  - **flathub and flatpak:** make sure flatpak is installed (through
    `_pkg install flatpak`, or `_nixos_set services.flatpak.enable true`
    on NixOS). Then run `flatpak remote-add --if-not-exists --user
    flathub https://dl.flathub.org/repo/flathub.flatpakrepo` and
    `flatpak install --user -y flathub NAME`. Use the flatpak ID from
    `pkgnames.tsv` when there is one.
  - **aur:** pacman systems only. Use `paru` or `yay` if present.
    Otherwise ask, then bootstrap yay-bin: `sudo pacman -S --needed git
    base-devel`, clone `https://aur.archlinux.org/yay-bin.git` into a
    temp dir, then `makepkg -si`. Then run `yay -S NAME`. Print "AUR
    packages are made by users, not checked by Arch."
  - **distros:** make sure podman and distrobox are installed (on NixOS:
    `virtualisation.podman.enable` and the distrobox package). Create the
    box `e-SRC` with `distrobox create --yes -n e-SRC -i IMAGE` if
    `distrobox list` doesn't show it. Then
    `distrobox enter e-SRC -- sudo PM install -y NAME`. Then try
    `distrobox-export --app NAME` and fall back to
    `distrobox-export --bin "$(command -v NAME)" --export-path ~/.local/bin`.
    The images are:

    | SRC | Image |
    |---|---|
    | ubuntu | `docker.io/library/ubuntu:24.04` |
    | debian | `docker.io/library/debian:stable` |
    | fedora | `registry.fedoraproject.org/fedora:latest` |
    | opensuse | `registry.opensuse.org/opensuse/tumbleweed:latest` |
    | alpine | `docker.io/library/alpine:latest` |
    | void | `ghcr.io/void-linux/void-glibc-full:latest` |
    | arch | `docker.io/library/archlinux:latest` |

- [ ] **Step 1:** Add tests:
  - `expect "_src_install flathub org.videolan.VLC" "install vlc from flathub"`
  - `expect "_src_install ubuntu htop" "install htop from ubuntu"`
  - `expect "_src_remove fedora htop" "remove htop from fedora"`
  - `expect "_src_install aur yay" "install yay from aur"`
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement `lib/sources.sh` and the phrases, including
  the `package-*` confirm intent. Translate the new strings.
- [ ] **Step 4:** Run the tests and shellcheck. They should pass.
- [ ] **Step 5:** Commit with "Install from the AUR, Flathub or other distros".

### Task 8: Coding with Claude Code or Ollama

**Files:**
- Modify: `lib/codegen.sh`. Replace the hardcoded `codellama` with
  `${E_SET[ai_model]:-qwen2.5-coder}`.
- Modify: `lib/settings.sh`. Add the key `ai_model` (label "Local AI
  model (Ollama)"). The menu prompts for text; it doesn't cycle values.
- Modify: `e`. Before the CODE GENERATION block, `^code (.+)$` and
  `^(write|make|build) .*(code|script|app|program|game|website).*` go to
  Claude Code when it's installed: `CMD="claude $(_q "$req")"` and
  `INTENT=code-ai`, run in the current folder. Without Claude Code they
  fall through to the existing codegen. With neither Claude Code nor
  Ollama, `e code …` prints how to get one: "e install claude code" or
  "e install ollama".
- Test: `tests/run.sh`

- [ ] **Step 1:** Add tests:
  - With a stub `claude` in PATH:
    `expect "claude 'a snake game in python'" "code a snake game in python"`
  - Without it: `expect_says "e install claude code" "code a snake game"`
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement it, and translate the new strings.
- [ ] **Step 4:** Run the tests. They should pass.
- [ ] **Step 5:** Commit with "e code hands your request to Claude Code or a local model".

### Task 9: e ultra updates itself

**Files:**
- Create: `lib/selfupdate.sh`
- Modify: `e`. Source the module, add the `--update` flag next to
  `-n|--dry-run` (around line 181), add the phrases below, add
  explanations, and add `self-update` to the `package-*` confirm group.
  After a successful `package-update`, call `_e_update_notice`.
- Test: `tests/run.sh`

**Interfaces:**
- The release source is `E_UPDATE_REPO` (default `kalshux/e-ultra-`).
  Tests can override these:
  - `E_UPDATE_API` (default
    `https://api.github.com/repos/$E_UPDATE_REPO/releases/latest`)
  - `E_UPDATE_DL` (default
    `https://github.com/$E_UPDATE_REPO/releases/download`)
  - `E_UPDATE_TARBALL` (default
    `https://github.com/$E_UPDATE_REPO/archive/refs/tags/v%s.tar.gz`)
- `_e_latest_version`: prints the newest release version without the
  leading `v`. It reads `tag_name` from `E_UPDATE_API` with curl or wget
  and a 10 second timeout. It returns 1 when offline.
- `_e_install_kind`: prints how this copy was installed:

  | Output | Meaning |
  |---|---|
  | `git` | there's a `.git` folder in e's folder |
  | `pacman`, `dpkg` or `rpm` | that package manager owns `$_E_DIR/e` |
  | `copy` | anything else (install.sh, or copied by hand) |

- `_e_self_update [check]`: compares `VERSION` with
  `_e_latest_version` using `sort -V`.
  - If this copy is up to date, it prints "e ultra %s is up to date."
  - With `check`, it only reports "e ultra %s is out (you have %s).
    Update with: e update yourself".
  - Otherwise it updates by install kind:

    | Kind | How it updates |
    |---|---|
    | `git` | `git -C dir pull --ff-only` |
    | `pacman` | `sudo pacman -U --noconfirm "$E_UPDATE_DL/v$V/e-ultra-$V-1-any.pkg.tar.zst"` |
    | `dpkg` | downloads `e-ultra_${V}-1_all.deb` to a temp dir, then `sudo apt-get install -y ./file` |
    | `rpm` | `sudo dnf install -y` with the rpm URL, or `sudo zypper install` |
    | `copy` | downloads and unpacks the tarball, copies `e` and `lib/` into `${_E_DIR}.new`, then swaps with `mv` (old copy to `.old`, new copy into place, then deletes `.old`). It uses sudo when the parent folder isn't writable. Because the running file is renamed, never overwritten, the running e never reads half a new file. |

    After updating, it prints "Updated e ultra to %s." and the release
    page link, then exits.
- `_e_update_notice`: runs `_e_self_update check` quietly with a 3
  second limit. It prints only when there's a newer version.
- Phrases:

  | Phrase | Result |
  |---|---|
  | `update|upgrade (yourself|itself|e|e ultra|e-ultra)`, `self update`, `e --update` | `CMD=_e_self_update`, `INTENT=self-update`, `IS_DESTRUCTIVE=true` |
  | `check for e ultra updates`, `is there a new e ultra`, `what version are you` | `CMD="_e_self_update check"`, `INTENT=self-check` |

- [ ] **Step 1:** Add tests:
  - `expect "_e_self_update" "update yourself"`
  - `expect "_e_self_update" "upgrade e ultra"`
  - `expect "_e_self_update check" "check for e ultra updates"`
  - Functional test: run `install.sh` into `$SANDBOX/prefix`. Build a
    tarball of this repo with `VERSION="9.9"` inside a folder named
    `e-ultra--9.9`. Set `E_UPDATE_API` to a `file://` JSON with
    `{"tag_name": "v9.9"}` and `E_UPDATE_TARBALL` to the tarball's
    `file://` URL, and set `confirm_install` to `no`. Then
    `$SANDBOX/prefix/bin/e update yourself` should print "Updated e ultra
    to 9.9", and `e --version` should then show 9.9.
  - A second run prints "is up to date".
  - When `E_UPDATE_API` points at a missing file, it prints "Can't reach
    GitHub" and leaves the install unchanged.
- [ ] **Step 2:** Run the tests. They should fail.
- [ ] **Step 3:** Implement `lib/selfupdate.sh`, the flag, the phrases
  and the notice. Translate the new strings.
- [ ] **Step 4:** Run the tests and shellcheck. They should pass.
- [ ] **Step 5:** Commit with "e update yourself".

### Task 10: Version 1.3, docs, release

**Files:**
- Modify: `e` (VERSION), `packaging/arch/PKGBUILD`,
  `packaging/fedora/e-ultra.spec`, `README.md` (sections: Config files,
  Apps from anywhere, NixOS, Android apps, Coding, Plugins)
- Create: `packaging/notes/1.3.md`
- Modify: `README.md`. Change the install links from 1.2 to 1.3.

- [ ] **Step 1:** Run the whole suite and shellcheck. Everything should
  pass.
- [ ] **Step 2:** Bump the version and write the release notes and
  README sections.
- [ ] **Step 3:** Commit with "Version 1.3" and push. Then ask kalshux
  to tap Run workflow on Release in the GitHub app.
