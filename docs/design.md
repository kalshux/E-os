# e os design

## What it is

e os is a light Arch-based Linux for gaming and coding where you run the
whole system in plain words through e ultra. You type `e install steam`,
`e set up coding`, `e change desktop to hyprland` or `e edit sway config`
instead of learning package managers and config file paths.

It's for kalshux first. It's private for now, but built so other people
could install it later without changes to how it works.

A good result looks like this: boot the USB, answer a few questions, and a
few minutes later you're on the desktop you picked. The only app on it is
e ultra, and everything else is one sentence away.

## Goals

- **Nothing preinstalled except the e ultra app.** You get the base
  system, the kernel and firmware, drivers for your hardware, networking,
  sound, the desktop you picked, e ultra and the e ultra app. There's no
  browser, office suite, extra terminal or file manager unless a desktop
  needs one to work at all.
- **Fast, in the same spirit as CachyOS**: zen kernel, zram instead of a
  swap partition, btrfs with zstd compression, network and memory tweaks,
  native compiler flags for AUR builds, and automatic package cache
  cleanup.
- **Apps from everywhere**, with e picking the source. Plain
  `e install X` tries the Arch repos, then the AUR, then Flathub, then
  other distros. `e install X from ubuntu` asks a specific source
  directly.
- **e ultra controls everything**: apps, updates, desktops, gaming and
  coding setup, any config file (with a backup and undo) and writing code
  from a description.
- **A simple installer**: a few questions, then it wipes one disk and
  installs.
- **The e ultra app in the app launcher**, with a box where you say what
  you want, quick buttons, and a built-in terminal where e runs.

## Not in the first version

- Dual boot or picking your own partitions. The installer only does
  "wipe this whole disk". That's the main thing to add next.
- Bedrock-style blending of whole distros. Other distros live in
  containers instead (see Approaches).
- Our own package mirror, package signing or Secure Boot.
- ARM computers.
- A graphical installer. The installer runs as a text menu in the live
  USB.

## Things that would make it a failure even if it works

- Bloat sneaking back in as "just one more default app".
- e changing or deleting anything without showing the command and asking
  first.
- A package from another distro being able to break the main system.

## Constraints

- This dev environment can't download Arch packages, so the Arch packages
  and the ISO are built by GitHub Actions in an Arch container. I can't
  see the Actions results from here, so kalshux has to tell me if a build
  fails.
- The repo is private. Actions artifact storage on a free private repo is
  500 MB and an ISO is over 1 GB, so the ISO goes into a GitHub release
  (release files don't count toward that limit and can be up to 2 GB).
  Only the repo owner can download it while the repo is private.
- Nothing can be tested on real hardware from here. The first real
  install will be kalshux's, on a spare PC or in a VM.
- e ultra is written in bash. New e os scripts stay in bash, except the
  app, which needs a GUI toolkit.
- Commits are plain and made as kalshux.

## Approaches (for "based off everything")

1. **Blend whole distros together, like Bedrock.** This is the closest to
   the idea, but it's what makes Bedrock fragile: one distro's update can
   break another. It's also months of work that would mostly rebuild
   Bedrock. Rejected.
2. **Each distro in its own container (distrobox).** This is safe, and
   apps show up in the launcher like normal apps, but on its own it
   misses the AUR and Flathub.
3. **e picks the source** (chosen by kalshux): the Arch repos, then the
   AUR, then Flathub, then distrobox containers for Ubuntu, Debian,
   Fedora, openSUSE, Alpine and Void. `from <source>` forces one. Tools
   are installed the first time they're needed (podman and distrobox,
   flatpak, an AUR helper), never in advance.

## The design

### What's in the repo

```
installer/e-os-install     the installer that runs on the live USB
base/                      files that become the e-os-base package:
  usr/bin/                   e-os-desktop, e-os-setup, e-os-gamemode
  usr/share/e-os/            desktop package lists, shell integration
  usr/share/e-ultra/plugins/ the e os plugin for e ultra
  usr/lib/...                speed tweaks, os-release, pacman hooks
app/                       the e ultra app (C with GTK4, libadwaita, VTE)
packages/                  PKGBUILDs: e-ultra, e-os-base, e-os-app
iso/                       changes on top of Arch's own live ISO profile
.github/workflows/         builds packages and the ISO
```

### The installed system

The installed system gets:

- `base` and the kernel (zen by default; LTS or the standard kernel if
  you pick it), plus `linux-firmware` and CPU microcode
- btrfs tools, NetworkManager, sudo and nano
- git and base-devel (make, gcc and the rest): projects' install steps
  take them for granted
- zram-generator and pacman-contrib
- drivers for your graphics card, picked automatically (AMD, Intel or
  NVIDIA)
- PipeWire for sound (desktops only)
- the desktop you picked, in its smallest form, and its login screen
- e ultra, e-os-base and e-os-app

Pacman gets multilib (needed for Steam), parallel downloads and color
turned on.

`/etc/profile.d/e-os-paths.sh` puts the folders where pip, pipx, cargo, go
and gem install your own programs on PATH, and lets `pip install` put
packages in your own folder. With sudo, Arch's guard that keeps pip away
from the system's Python stays.

### The installer

The installer asks, in this order:

1. If you're offline, which Wi-Fi network to join (using iwctl, which the
   live USB already has)
2. Your keyboard layout
3. Your language: one of e ultra's ten languages, which also sets the
   system language
4. Your time zone
5. Which disk to wipe. It lists your disks, leaves out the USB you
   booted from, and makes you type the disk's name to confirm.
6. Which desktop you want
7. Extras. The default is nothing; you can pick gaming, coding or both.
8. Which kernel: zen (recommended), LTS or standard
9. Username, password and computer name

It then shows a summary and asks one last time before it touches the
disk.

How the disk is set up:

- **Partitions:** GPT. UEFI computers get a 1 GiB EFI partition at
  `/boot`. Older BIOS computers get a 1 MiB BIOS boot partition. The rest
  of the disk is btrfs.
- **btrfs subvolumes:** `@` for the system, `@home`, `@cache` for
  `/var/cache` and `@log` for `/var/log`. They're mounted with
  `compress=zstd:1,noatime`.
- **Swap:** none on disk. zram is used instead.
- **Boot loader:** systemd-boot on UEFI, GRUB on BIOS.

Other details:

- The installer writes a log to `/var/log/e-os-install.log`.
- `E_OS_DRY=1` prints every command instead of running it.
- `E_OS_*` variables can answer every question. That's used for testing
  and for unattended installs.
- `e install e os` and `install e os` start it on the live USB.

### Desktops

Each desktop gets its smallest package set, its own login screen, and no
terminal or file manager, because the e ultra app has a terminal built
in.

| Desktop | Login screen |
|---|---|
| KDE Plasma | SDDM |
| GNOME | GDM |
| COSMIC | cosmic-greeter |
| Xfce | LightDM |
| Cinnamon | LightDM |
| MATE | LightDM |
| LXQt | SDDM |
| Hyprland | greetd with tuigreet |
| Sway | greetd with tuigreet |
| i3 | LightDM |
| None | console only, with e ultra |

Tiling desktops (Hyprland, Sway, i3) get a small starter config so that
Super+Enter opens the e ultra app and the app opens when you log in.
Without that, you'd log in to an empty screen with nothing to click.

The package lists live in one file. Both the installer and
`e change desktop to X` use it. The CI build checks that every package
name in it still exists in Arch, so a renamed package fails the build
instead of failing a real install.

### Speed tweaks (in e-os-base)

| Tweak | What it does |
|---|---|
| zram | zstd compression, up to 16 GB, high priority |
| sysctl tuning | swappiness to match zram, less cache pressure, smaller dirty write limits |
| BBR with fq | faster network congestion control |
| journald limit | logs capped at 200 MB |
| paccache hook | keeps only 2 old versions of each package |
| fstrim.timer | trims SSDs weekly |
| makepkg config | `-march=native` and all CPU cores for AUR builds |
| zen kernel | lower latency, and it's the default |

The os-release file says e os, with `ID_LIKE=arch` so Arch tools still
work. A pacman hook puts it back after `filesystem` updates.

### e ultra changes (public e-ultra repo, version 1.3)

- **Installs that don't fail confusingly.** Before installing, e checks
  that the name exists. It joins words that make one app name ("f droid"
  becomes fdroid, "obs studio" becomes obs-studio) and knows names that
  differ between distros. If the name still isn't found, e searches and
  offers the closest matches, then Flathub, instead of handing you a
  package manager error.
- **Android apps.** F-Droid, the Play Store and other Android-only apps
  can't install directly. e explains that, offers to set up Waydroid
  (which runs Android apps on Linux), and then installs F-Droid inside
  it.
- **NixOS done properly.**
  - On NixOS, `e install X` adds X to `environment.systemPackages` in
    `/etc/nixos/configuration.nix` and runs `nixos-rebuild switch`.
    Flake setups work too.
  - Unfree apps need `nixpkgs.config.allowUnfree = true`. e asks before
    adding it.
  - Flatpak and Waydroid are turned on through their NixOS options.
  - Installing to your nix profile instead is a setting.
- **Config edits that can't break the system.** Every change follows the
  same steps:
  1. Back up the file.
  2. Make the change.
  3. Check the file with the right tool: `nix-instantiate --parse`,
     `visudo -c`, `sshd -t`, `findmnt --verify`, `pacman-conf`, or a
     JSON or TOML parser.
  4. If the check fails, or the NixOS rebuild fails, put the backup back
     automatically and say what went wrong.
- **Plugins.** e loads plugins from `/usr/share/e-ultra/plugins`,
  `/etc/e-ultra/plugins` and `~/.config/e-ultra/plugins`. A plugin can
  claim a request before e's own rules see it. This keeps e os features
  out of e ultra itself.
- **Config files.**
  - `e edit <name> config` opens a file e knows by name (sway, hyprland,
    i3, kitty, bash, pacman, fstab, grub, hosts and others) or any path.
    System files open with sudoedit.
  - `e set <key> to <value> in <name> config` changes one setting and
    shows the diff.
  - `e undo config change` restores the last backup.
  - Every edit is backed up first, in `~/.local/share/e-ultra/backups`.
- **Apps from other sources.** `e install X from aur`, `from flathub`, or
  `from ubuntu`, `debian`, `fedora`, `opensuse`, `alpine` or `void`
  (through distrobox and podman). Apps from containers are exported to
  the app launcher, and command-line tools go to `~/.local/bin`. This
  works on any distro, not just e os.
- **Coding.** e already makes starter code from templates and can ask
  Ollama.
  - If Claude Code is installed, `e code <what you want>` opens it with
    your request in the current folder.
  - Otherwise e uses Ollama with a current coding model (configurable).
  - With neither, e explains how to get one.
- **Tests.** The test suite grows to cover all of this, and the new
  release is cut with the existing release workflow.

### The e os plugin

| You say | What happens |
|---|---|
| `install e os` | starts the installer (live USB only) |
| `change desktop to X`, `install X desktop` | runs `e-os-desktop X`: installs the packages, switches the login screen and writes the starter config for tiling desktops |
| `set up gaming` | runs `e-os-setup gaming`: Steam, GameMode, MangoHud, 32-bit drivers for your GPU and fonts, and suggests Heroic and Lutris |
| `set up coding` | runs `e-os-setup coding`: git, base-devel, then a pick of editors, languages, containers, GitHub CLI, and Claude Code or Ollama |
| `gaming mode on` / `gaming mode off` | runs `e-os-gamemode`: switches the power profile or CPU governor to performance and back |
| plain `install X` | tries the Arch repos, then the AUR, then suggests Flathub or a distro box, and says where the app came from. It always asks before using the AUR, because AUR packages are made by users and not checked by Arch. |
| `update everything` | runs pacman, then flatpak and distrobox if you use them, then updates e ultra from its latest public release if that's newer |

### Typing plain words in the terminal

In interactive bash, zsh and fish, a line whose first word isn't a
command goes to e. So `show disk space` works without typing `e`.
Scripts aren't affected, because this only applies to interactive
shells.

### The e ultra app

- **What it's made of:** C with GTK4, libadwaita and VTE. It's a few MB
  on top of GTK.
- **App ID:** `io.github.kalshux.EUltra`. It's in the app launcher as
  "e ultra".
- **Layout:**
  - a header
  - a big "Tell e what you want" box
  - rows of quick buttons: Apps, Gaming, Coding, Desktop, System,
    Config files and e ultra settings
  - a terminal underneath where e runs, so sudo passwords and "run
    it?" questions work normally
- **Buttons** just send plain sentences to e. Buttons that need a name,
  like "Install an app…", put the start of the sentence in the box so
  you can finish typing it.

```
┌ e ultra ──────────────────────────────────────────┐
│  [ Tell e what you want…                    ] [Go]│
│  Apps     [Install…] [Remove…] [Update everything]│
│  Gaming   [Set up gaming] [Gaming mode on] [off]  │
│  Coding   [Set up coding] [Code something…]       │
│  Desktop  [KDE ▾] [Switch]                        │
│  System   [Disk space] [RAM] [Clean up] [Restart] │
│  Configs  [sway ▾] [Edit] [Undo last change]      │
├───────────────────────────────────────────────────┤
│ $ e 'set up gaming'                               │
│   → sudo pacman -S steam gamemode …   Run it? [y/N]│
└───────────────────────────────────────────────────┘
```

### Build and release

The workflow runs on pushes to main that change these files, or by hand.
It runs in an Arch container in privileged mode and:

1. installs archiso and base-devel
2. checks every package name in the desktop and setup lists
3. builds e-ultra (from the public repo's main branch), e-os-base and
   e-os-app with makepkg, as a regular user
4. puts them in a local pacman repo
5. copies Arch's releng live profile and applies `iso/` on top. That
   adds the packages, the welcome text and the e os name, and puts the
   local repo inside the ISO so the installer can install our packages.
6. runs mkarchiso
7. uploads the ISO to the release named `latest`, replacing the old
   file

The live USB boots to a console. It shows a welcome message, and e ultra
works there too.

After installing, updates work like this:

- Arch packages update through pacman.
- e ultra updates from its public releases.
- The e os packages can update from the e-os releases once the repo is
  public. Until then, a new ISO is how to get them.

### Testing

- shellcheck on every script
- the installer run in dry-run mode for UEFI, BIOS, NVMe and SATA disks
  and every desktop
- the e ultra test suite, extended
- the app compiled and screenshotted here
- the ISO build in Actions
- a real install by kalshux in a VM or on a spare PC

## Left to the builder

- exact package lists within the rules above
- wording, the icon, the app's look and the welcome text
- small defaults, such as the zram cap and the journald limit

## Risks

- **Hardware:** nothing has been tested on real hardware yet.
- **NVIDIA:** cards older than the RTX 20 series aren't supported by
  NVIDIA's open driver, and would need an AUR driver.
- **Package names:** Arch renames packages from time to time. The CI
  check catches this before a release.
- **Private repo:** while it stays private, only kalshux can download
  the ISO.
