# e os: stable, light, and kept up to date by itself

kalshux wants e os to feel like its own OS, "based on nothing" the way
TempleOS was, while still getting new software from other distros, and
without its creator having to look after it. kalshux asked to combine three
ideas:

1. Arch hidden underneath, with a robot testing updates before computers
   get them, and a way back from any change.
2. A small base that updates as one whole, with apps from Flathub, Nix and
   distro boxes.
3. Apps from every distro.

And kalshux set these conditions:

- Number 3 must never weaken 1 and 2: "a strong stable system".
- It must be as efficient as it is stable.
- Getting e os works like any distro's ISO: you get the ISO, then run it in
  a virtual machine or put it on a USB stick.
- Automatic updates are off unless you turn them on.
- It should be the best OS for what Linux users actually want.

This adds to `design.md`. Where the two disagree (the boot loader, how
updates work, where AUR apps go, dual boot), this one wins.

## What Linux users want

This draws on four sources: what people switching from Windows say, distro
reviews, why CachyOS and Bazzite took off, and what newcomers struggle with.
Links are at the end of this section.

| What people want | What e os does |
|---|---|
| Control: no forced updates and no surprises (a big reason people leave Windows) | Updates happen when you ask, unless you turn on automatic ones. e shows every change before making it. |
| Privacy: no telemetry, ads or accounts | Nothing about your computer is ever sent anywhere. The network is only used to download. |
| It never breaks | Versions, trial starts and going back (sections 2 to 4), and the robot (section 5) |
| Undo | Restore points for the system (section 3), and getting deleted files back (section 13) |
| Up-to-date apps | Arch is rolling, plus Flathub, Nix and other distros (section 7) |
| Hardware that just works: graphics, Wi-Fi, Bluetooth, laptops | The installer finds what the computer has and adds what it needs, older NVIDIA cards included (section 11) |
| Videos and music just play | Arch has the codecs other distros leave out, and video decoding uses the graphics card (section 11) |
| Every language shows properly | Fonts for the language you pick. Chinese and Korean had none; that's fixed now. |
| Encryption | An installer question (section 10) |
| Games: one-step setup, speed, and knowing what will run | `e set up gaming`, the zen kernel and tweaks, and `e will <game> work` (section 12) |
| Windows programs | `e run setup.exe`, through Bottles, outside the system (section 12) |
| Windows-only games, like Valorant | Their anti-cheat blocks Linux and virtual machines, so they run in Windows next to e os. `e play valorant` restarts into Windows for them, with Secure Boot kept on (sections 12 and 14). |
| Not too many confusing choices | Every installer question has a recommended answer, and e explains things in plain words |
| A good first start | A welcome page in the e ultra app: pick a browser and the basics, one tap each (section 11) |
| Backups | `e back up my files to <drive>` (section 13) |
| Keeping Windows | Installing next to it, in free space (section 14) |
| A graphical installer | Later: the next big step after this plan |
| Secure Boot | Supported: e os signs its own boot files, so Secure Boot can stay on (section 14) |

Sources:

- [switching for privacy](https://www.techradar.com/vpn/vpn-privacy-security/disenchanted-by-big-tech-why-everyday-people-are-switching-to-linux-to-take-back-control-of-their-privacy)
- [forced Windows updates and the end of Windows 10](https://www.neowin.net/forum/topic/1461602-gaming-first-linux-distro-delivers-1-pb-as-users-dodge-windows-11-%E2%80%94-bazzite-a-haven-for-win-10-refugees/)
- [distro reviews: NVIDIA, codecs, encryption, snapshots](https://www.techradar.com/best/best-linux-distros)
- [why CachyOS took off](https://boilingsteam.com/distro-for-gaming-cachy-os-takes-over/)
- [newcomer pain points](https://www.learnlinux.tv/5-things-i-hate-about-linux-lets-make-linux-great/)
- [too many choices](https://www.theregister.com/2025/12/22/what_linux_desktop_really_needs/)
- [Windows programs](https://hackaday.com/2024/12/31/why-2025-will-not-be-the-year-of-linux-on-the-desktop)
- [Vanguard on Linux: broken](https://www.gamingonlinux.com/anticheat/vendor/Vanguard)
- [Valorant needs Secure Boot and TPM 2.0 on Windows 11](https://support-valorant.riotgames.com/hc/articles/10088435639571)
- [Valorant isn't on GeForce NOW](https://www.sportskeeda.com/valorant/fact-check-can-play-valorant-nvidia-geforce-now)

## Goals

- **No update can leave a computer stuck.** If a new version doesn't get
  you to your desktop, the computer goes back to the one before.
- **Every change to the system can be undone.**
- **Apps from outside Arch's own repos can't change the system.**
- **Nothing is ever urgent for the creator.** A robot tests updates and
  reports problems, and computers stay on the last good version meanwhile.
- **As light and fast as now.** Nothing new runs all the time, background
  work never slows a game, and old versions never fill the disk.
- **Getting e os is one step**, and the same "VM or USB?" choice works for
  any ISO.
- **Private.** Nothing about your computer is ever sent anywhere.
- **Things just work:** graphics, Wi-Fi, Bluetooth, video, and text in every
  language e os offers.

## Not doing

- Blending whole distros into the system, Bedrock-style.
- A read-only system. Installing an app stays instant.
- Whole-system image downloads (A/B images, like SteamOS).
- A website with a download button. That needs a public repo; later.
- A graphical installer, or unlocking the disk with the TPM chip. These
  come later; the graphical installer is the next big step after this
  plan.
- Running games whose anti-cheat blocks Linux inside Linux, or hiding a
  virtual machine from that anti-cheat. That's what gets accounts banned.
- Still not: our own package mirror or package signing, or ARM.

## Would be a failure even if it works

- Anything from another distro able to change the system.
- Updates slowing the computer down while you play or work.
- e changing the system without asking. Automatic updates only happen if
  you turn them on.
- Anything about your computer being sent anywhere.
- Old versions quietly filling the disk.
- The creator having to act fast to keep computers working.

## Constraints

- This dev environment can't download Arch packages, so anything that needs
  them runs in GitHub Actions. Results can be read with `gh api`.
- E-os is private. Its release files need a GitHub login to download, and
  Actions minutes are limited (2,000 a month on GitHub Free).
- e ultra is public and holds no e os code or plans. Generic pieces (VMs,
  updating Flathub and boxes, Nix, AUR apps in a box) go in e ultra. e os's
  versions, boot, robot and updates stay in E-os.
- Scripts stay in bash. Commits are plain, as kalshux.
- e ultra's main branch must always pass its tests, because e os builds it
  from main.
- Nobody has installed e os yet, so the disk layout can change freely.

## Approaches

**Safe updates**

1. Restore points, then update the running system (Garuda, snapper). Simple,
   but a failed or cut-off update still half-breaks the system you're using.
2. **Build the next version beside the running one, switch on restart, and
   go back by itself if it fails** (Android, ChromeOS, openSUSE's
   transactional updates). The running system is never touched, and a power
   cut in the middle of an update costs nothing. **Chosen**, together with
   restore points from 1 for small changes like installing an app.
3. Whole-system images built by the robot (SteamOS, ChimeraOS). The same on
   every computer, but every update is a big download from a public place,
   and installing apps needs extra layers on top.

**Apps from other distros:** containers (distrobox), as decided before.

**Encryption**

1. GRUB unlocks the disk and reads kernels from btrfs. GRUB's support for
   today's LUKS2 is limited and slow, and you'd type the password twice.
2. **Copy each version's kernel to the FAT partition, and let the initramfs
   unlock the disk. Chosen.** One password, fast, and standard LUKS2.

**Getting e os**

- A website with a download button: needs a public repo.
- The release page alone: already there, but it leaves you alone with the
  ISO.
- **e ultra gets the ISO and offers a VM or a USB. Chosen**, and it works for
  any ISO you already have, too.

## The design

### 1. The disk

| Computer | Partitions (GPT) |
|---|---|
| UEFI | 1 GiB FAT32 at `/efi`, then btrfs, inside LUKS2 if you chose encryption |
| BIOS | 1 MiB BIOS boot, 1 GiB FAT32 at `/efi`, then btrfs, the same |

The FAT partition holds GRUB, its menu, GRUB's small state file
(`grubenv`), and a copy of each version's kernel and initramfs.

- GRUB can write its state file on FAT but not on btrfs, and going back by
  itself depends on it.
- GRUB never reads the btrfs partition, so that partition can be encrypted.
  The password is typed once at start, in the initramfs.
- BIOS computers get the same partition so both kinds work the same way.

| btrfs subvolume | Mounted at | Goes back with the system? |
|---|---|---|
| `@versions/N` | `/` | yes: each is a whole version of the system |
| `@home` | `/home` | no |
| `@cache` | `/var/cache` | no: one package cache, so each package downloads once |
| `@log` | `/var/log` | no: so you can see what went wrong |
| `@nix` | `/nix` | no |
| `@flatpak` | `/var/lib/flatpak` | no |

- Each version builds its kernel and initramfs in its own `/boot`, and e os
  copies them to `/efi/e-os/<checksum>/`.
  - Versions with the same files share one copy, and copies no version uses
    are deleted.
  - Going back always starts that version's own kernel, and a few kernels
    fit easily in 1 GiB.
- `/etc/fstab` doesn't name the root subvolume. The boot entry does
  (`rootflags=subvol=@versions/N`). Otherwise every version would try to
  remount the first one.
- The fallback initramfs is off. Versions do its job, and skipping it saves
  time and space on every kernel update.

### 2. Booting

GRUB on both UEFI and BIOS, replacing systemd-boot on UEFI. BIOS computers
need GRUB anyway. Its "start this one once" (`next_entry`) and "default"
(`saved_entry`) give the automatic way back on both kinds of computer, with
one mechanism.

e os writes the GRUB menu itself with a small script instead of
`grub-mkconfig`. The menu has the current version (the default), a waiting
update if there is one, and an "Earlier versions" submenu. The script
writes a new file and renames it into place, and never removes the current
default's entry. Entry names are plain: "e os", "e os (update ready)",
"before the update of 15 Dec", "before installing vlc (today 14:01)".

The menu stays hidden. At start there's a one-second pause where pressing
Esc shows it; many UEFI computers can't report a held key without that.
On UEFI, GRUB also goes in the fallback path (`EFI/BOOT/BOOTX64.EFI`),
because some firmware forgets its boot entries.

### 3. Versions and restore points

- A version is a btrfs snapshot of the whole system. Making one is instant,
  and it takes no space until files change.
- Before every change to the system, e os makes a restore point: a new
  version that copies the running one. A pacman hook does it, so changes
  made without e count too, and so does e's editing of system config files.
  Building a next version (section 4) doesn't make them.
- Each version has a small info file: its number, date, why it was made
  ("before installing vlc", "update to Arch day 2026-12-15"), and its Arch
  day and kernel.
- Kept: the current version, the one from before the last update, and the 5
  newest restore points. Older ones are deleted automatically, sooner if the
  disk gets under 15% free. systemd sometimes makes subvolumes inside a
  version (`/var/lib/machines`, `/var/lib/portables`), so deleting a version
  deletes those first.
- Going back needs a restart, since a running system can't be swapped. The
  version you leave becomes a restore point, so going back can be undone.
- If you start an older version from the menu and it works, e asks once
  whether to keep it.

### 4. Updates

Updates happen when you say `e update everything`. Automatic updates are off
until you say `e turn on auto updates`. Then they run weekly, or daily after
`e update every day`.

If the system is more than a week behind, e mentions it once, the next time
you use it. That check needs no network: it only compares dates.

An update goes like this:

1. **Pick the Arch day.** It's the newest day the robot passed. If the
   computer can't read that (GitHub is out of reach, or there's no token
   while E-os is private), it's yesterday's day, tested only on the computer
   itself. It's never older than the day the computer is on, except through
   undo.
2. **Pin to that day.**
   - Package lists only ever come from the Arch Linux Archive for that day
     (`archive.archlinux.org/repos/YYYY/MM/DD/`).
   - Package files come from a normal fast mirror first and the archive
     second. Each file name has its exact version in it and pacman checks
     signatures, so a mirror can only hand over the exact tested file.
   - Lists never come from a mirror, because mixing dates is what the
     ArchWiki warns about.
   - The running system's pacman follows the same rule: archive servers,
     plus a download command that tries a mirror first for package files.
     So installing an app never needs a refresh and never hits a file a
     mirror has dropped. Even `sudo pacman -Syu` typed in a terminal can't
     move the running system to an untested day.
3. **Build the next version.** Snapshot the running version and update the
   copy in a chroot, using the shared package cache. Then add e os's own
   packages (section 6).
   - It runs at the lowest CPU and disk priority.
   - It waits while gaming mode or GameMode is on, on battery under 30%, and
     on a metered connection.
4. **Check it.** Pacman succeeded. The kernel, the initramfs and the modules
   for its kernel are there, including DKMS modules (NVIDIA). If not, delete
   it, keep the current one, and say why.
5. **Offer it.** Add it to the menu as "update ready", set it to start once
   (`next_entry`), and tell the user: "An update is ready. It's used next
   time you restart."
6. **While it waits:**
   - Apps installed or removed in the running version are done in the
     waiting one too (pacman hook). If that fails, the waiting version is
     built again.
   - At shutdown, files changed in `/etc` and `/var/lib` since it was built
     are copied into it, except pacman's database. If the update also
     changed a file, your copy wins and the update's copy is kept as
     `.pacnew`, the way pacman does it.
7. **The trial start.** The new version starts once, with `panic=10` so a
   kernel panic restarts after 10 seconds. Falling to the emergency shell,
   or the login screen failing, restarts it too. Because the one-time start
   is used up, every one of those lands on the version before.
8. **Kept.** Once someone has been logged in for a minute and no important
   service has failed, it becomes the default. The previous version becomes
   "before the update of <date>". e says "e os updated to <day>" the next
   time it runs.
9. **Not kept.** The next start is the version before, and e says once: "The
   update didn't start properly, so e os went back to the version before
   it."
   - If it reached the login screen but was shut down before anyone logged
     in, it gets tried again at the next start.
   - If it failed, it's deleted and that Arch day is skipped on this
     computer. A newer day can still come.

On e os, the e os plugin answers `update everything`. It runs the steps
above, then e ultra's app updates (section 7).

### 5. The robot

This is GitHub Actions in E-os.

**Every day, if Arch has a new day:**

1. Build e os's packages from main, and the AUR packages e os ships
   (NVIDIA's legacy driver). Reuse the last build if nothing changed.
2. In the privileged Arch container, install e os onto a disk image with the
   installer's `E_OS_*` answers. It uses the last good day, KDE Plasma, and a
   test-only automatic login.
3. Update it to the new day with e os's own update script.
4. Start it in QEMU with KVM. Over the serial port, check that it gets to the
   login screen, that a session starts, and that the update is kept.
5. Once a week, also break a waiting version on purpose and check that the
   computer goes back by itself.
6. **Pass:**
   - Publish the day to the `channel` release: a `tested-day` file, plus e
     os's packages and a pacman database for them.
   - Close the robot's open issue if there is one.
7. **Fail:**
   - Open one issue, or add to the open one, with the day, the step that
     failed and the end of the log.
   - Computers stay on the last good day, and the issue closes itself when
     a later day passes.
   - When the fix has to come from e os (say Arch renamed a package), the
     issue says what changed. Nothing is urgent.

**Other desktops and the budget**
- The other desktops are covered by the existing package-name check every
  day, and each gets a full install in turn, as minutes allow.
- Budget: under about 800 Actions minutes a month while E-os is private.
- If E-os goes public, minutes stop mattering. But GitHub pauses scheduled
  workflows on public repos after 60 days without activity, so the robot
  would then commit the tested day to a file.

**The ISO:** after a passing day, if e os changed or the ISO is a week old,
rebuild the ISO from that day, boot-test it as now, and replace it in
`latest`. The ISO is always recent and tested. It records its day, so the
installer installs from that same day.

### 6. e os's own updates

e-os-base, e-os-app, e-ultra and the AUR packages e os ships come from the
`channel` release as a small pacman repository. They go into each next version with the Arch packages,
so they get the same test and the same way back. e ultra's self-update is
off on e os, because system updates bring it.

While E-os is private, downloads from it need a token:

- `e connect to e os updates` takes a fine-grained GitHub token with
  read-only access to E-os, or, after asking, the one from `gh auth token`.
  It's stored readable by root only (`/etc/e-os/github-token`).
- Without one, Arch updates still work (yesterday's day, tested on the
  computer itself), but e os's own packages don't update.

### 7. Apps from everywhere, outside the system

Plain `e install X` still tries Arch, then the AUR, then Flathub, then Nix
(new), then the other distros:

| Source | Where it goes | Goes back with the system? |
|---|---|---|
| Arch repos | the system, after a restore point | yes, and it's tested with it |
| AUR | an Arch box (`e-arch`) with an AUR helper inside | no |
| Flathub | per user, as now | no |
| Nix | per user (`nix profile`), with the store in `@nix` | no |
| Ubuntu, Debian, Fedora, openSUSE, Alpine, Void | one box per distro, as now | no |

- Boxes are rootless podman and distrobox, inside `/home`. Their apps go in
  the app menu and their commands in `~/.local/bin`, as now.
- AUR packages that only work inside the system go there, after e explains
  why and makes a restore point. That covers kernels, kernel modules and
  DKMS packages, drivers, firmware, and anything with system services or
  login parts. The builder sets the exact rule from package names and the
  paths a package installs.
- Nix itself is part of the system (from Arch's repos, so it's tested). It's
  installed the first time it's needed.
- `e update everything`, and automatic updates if they're on, also update
  Flathub apps, every box, Nix and the Arch box. They run at low priority,
  with the same pauses as the system update. They live outside the system,
  so updating them can't break it.

In e ultra (public), for any distro:

- `update everything` also updates Flathub, boxes and Nix when they're
  there.
- A `from nix` source.
- A setting that puts AUR apps in a box, which e os turns on.

### 8. Getting e os: the ISO, then a VM or a USB

e os stays a normal live ISO, like every distro's: `e-os-x86_64.iso` and
its `.sha256` in the `latest` release.

**Any ISO (e ultra, public):**

- `e try X.iso`, `e open X.iso` or `e install X.iso` asks: "Run it in a
  virtual machine, or put it on a USB stick to install it on a computer?"
  Plain `e try` picks the newest ISO in Downloads.
- **Virtual machine** (`e run X.iso in a vm`): a VM named after the ISO.
  - 4 GB of memory (half the computer's if that's less), half the CPU cores
    up to 4, and a 30 GB disk file that only takes the space that's written.
    UEFI, and KVM when it's there.
  - On Linux it uses QEMU with OVMF, installed if missing. On Windows it uses
    VirtualBox, installed with winget. The Windows path can't be tested
    here.
  - Disks live in `~/VMs`. `e start the <name> vm` starts it again without
    the ISO, keeping what you installed. `e delete the <name> vm` removes it
    after asking.
- **USB:** the `e burn` flow, as now.

**e os itself (the e os plugin):** `e install e os` or `e get e os`:

1. Download the newest tested ISO and its checksum into Downloads, picking
   up a cut-off download where it stopped. It uses `gh` if it's signed in;
   otherwise it asks once for a token and keeps it in your e ultra settings,
   where only you can read it.
2. Check the checksum.
3. Ask "VM or USB?" as above.

Where it works:
- On any computer with e ultra and the e os plugin. kalshux copies the
  plugin to `~/.config/e-ultra/plugins/` once, and the README says how.
- On the live USB, `install e os` still starts the installer.
- On an installed e os, it offers the ISO, to put on a USB for another
  computer or to try the newest one in a VM.

The e ultra app gets a "Try an ISO…" button.

### 9. New things to say to e

| You say | What happens |
|---|---|
| `update everything` | builds the next version and updates apps, then asks "An update is ready. Restart now?" |
| `list versions`, `show restore points` | the versions, newest first, with why each was made |
| `undo the last update`, `undo the last change` | that version starts next time; asks to restart |
| `go back to yesterday`, `go back to before installing vlc` | the same, for the version you name |
| `keep this version` | after starting an older one from the menu |
| `turn on auto updates`, `turn off auto updates`, `update every day`, `update every week` | the automatic update |
| `connect to e os updates` | stores the token while E-os is private |
| `install e os`, `get e os` | the ISO, then VM or USB |
| `try X.iso`, `run X.iso in a vm`, `start the X vm`, `delete the X vm` | e ultra, any ISO |
| `check my hardware` | adds drivers for hardware added later |
| `will <game> work` | says whether its anti-cheat allows Linux, and how well it runs |
| `run setup.exe` | runs a Windows program with Bottles |
| `play valorant` | restarts into Windows for a game that only runs there |
| `set up secure boot` | signs e os's boot files and enrolls its key, so Secure Boot can stay on |
| `bring back <file>`, `show my files from yesterday`, `delete <file> for good` | gets deleted or changed files back, or removes one for good |
| `back up my files to <drive>`, `restore my files from <drive>` | backs up to a USB or other drive, or restores from it |
| `set up my printer`, `set up my scanner` | installs and turns on printing or scanning |
| `allow <app> through the firewall` | opens what that app needs, like KDE Connect or Steam Remote Play |

e ultra's new sentences come in all its languages, as always. The e os
plugin's stay in English, like the rest of e os for now.

### 10. The installer

- The new disk layout, GRUB on both kinds of computer, and the first version
  as `@versions/1`.
- It installs from the Arch day the ISO was built from.
- **One new question after the disk:** "Encrypt the disk with a password?"
  - No by default; on a laptop, the installer recommends yes.
  - The password is asked twice and typed at every start.
  - If it's forgotten, the files are gone, and the installer says so.
  - Also `E_OS_ENCRYPT` and `E_OS_DISK_PASSWORD`.
- Every question has a recommended answer (KDE Plasma for the desktop), so
  pressing Enter all the way through gives a good system.
- Hardware detection (section 11) adds what this computer needs.
- It can install next to Windows (section 14) when there's free space for
  it.
- No question about automatic updates; they start off. The last screen
  mentions `e update everything` and `e turn on auto updates`.
- While E-os is private, one optional question: a token for e os updates.
  It can be left empty, and is also `E_OS_TOKEN`. It's never shown or
  logged.

### 11. Things just work

The installer looks at the hardware and adds what it needs, the way it
already picks graphics drivers. For hardware added later, `e check my
hardware` does the same.

- **Graphics:** as now (AMD, Intel, NVIDIA's open driver). NVIDIA cards
  older than the RTX 20 series, which the open driver doesn't support, get
  NVIDIA's legacy driver.
  - That driver is in the AUR, so the robot builds it into e os's own
    repository and tests it.
  - It goes in the system, since it's a driver.
- **Video on the graphics card,** for less CPU and longer battery: VA-API
  for Intel (`intel-media-driver`), AMD (part of mesa) and NVIDIA
  (`nvidia-vaapi-driver`).
- **Wi-Fi:** Broadcom cards that need `broadcom-wl` get it.
- **Bluetooth:** `bluez` and the desktop's Bluetooth settings, only if the
  computer has Bluetooth.
- **Laptops:** `power-profiles-daemon`, for the battery and performance
  modes in the desktop. Gaming mode switches it too.
- **Fonts:** the installer adds the fonts the chosen language needs.
- **Firewall:** `ufw`, on and blocking connections from outside, with no
  service running all the time. `e allow <app> through the firewall` opens
  what an app needs (KDE Connect, Steam Remote Play, LocalSend).
- **Printers and scanners, when you ask:**
  - `e set up my printer` installs CUPS and turns it on. Most recent
    printers work without a driver.
  - `e set up my scanner` does the same for scanning.
  - Nothing runs before that.
- **Wayland first:** desktops that support it start on Wayland, for smooth
  scaling and HDR on Plasma. i3 stays on X11.
- **The welcome page:** the first time the e ultra app opens, it offers:
  - a browser (Firefox, Chromium, Brave, Google Chrome, or none);
  - the usual everyday apps, one tap each;
  - "Set up gaming", "Set up coding" and "Set up my printer".

  Nothing is preinstalled: you pick. The page stays in the app's menu
  afterwards.

### 12. Games and Windows programs

The first two are e ultra (public), for any distro. The third is e os.

- **`e will <game> work`** looks the game up in two public lists:
  AreWeAntiCheatYet (whether its anti-cheat allows Linux) and ProtonDB (how
  well it runs). It answers in a sentence, like "No: its anti-cheat blocks
  Linux." or "Yes, very well (Platinum)." Only the game's name is looked up.
- **Windows programs:** `e run setup.exe` (or `e install setup.exe`) offers
  Bottles from Flathub and opens the file in it. Bottles runs many Windows
  programs in its own sandbox, outside the system. If there's a Linux
  version or a good Linux alternative, e suggests that first, as it does
  now.
- **Games whose anti-cheat blocks Linux** (Valorant, League of Legends and
  others):
  - They don't run under Proton or in a virtual machine. Tricks that hide a
    virtual machine from the anti-cheat are what get accounts banned, so e
    doesn't try.
  - With Windows next to e os (section 14), `e play valorant` asks, then
    restarts into Windows once (GRUB's `next_entry`). The restart after that
    comes back to e os.
  - Without Windows, e says why the game can't run and how installing next
    to Windows would work.

### 13. Your files

- **Getting deleted files back.**
  - Once a day, e os snapshots `/home`. That's instant, and takes no space
    until files change.
  - Snapshots are kept 7 days, or less if the disk gets under 15% free.
  - `e bring back <file>` and `e show my files from yesterday` find and
    restore files. `e delete <file> for good` also removes a file from the
    snapshots.
  - They're on the same disk, so they're not a backup.
- **Backups** (e ultra, public):
  - `e back up my files to <drive>` copies your home folder to a USB or
    other drive. After the first time, only the changes are copied.
  - `e back up my files every week` repeats it whenever that drive is
    plugged in.
  - `e restore my files from <drive>` brings them back.

### 14. Next to Windows

Many people coming from Windows want to keep it. This is for UEFI computers
only.

- First, shrink Windows in Windows' own Disk Management to make free space.
  Windows does that safely.
- When the installer finds free space and a Windows boot partition, it
  offers "Install next to Windows" as the recommended answer.
- It makes its own FAT partition and btrfs in the free space, and never
  changes or formats a partition that was already there.
- GRUB goes on the existing EFI partition as one more file, and the e os
  menu gets a "Windows" entry. Windows' own boot manager is left as it is.
- If Windows uses BitLocker, the installer says to have the recovery key
  ready, because a new boot entry can make Windows ask for it.
- Windows keeps the hardware clock in local time and Linux keeps it in UTC,
  which makes the clock wrong after switching. Next to Windows, e os uses
  local time too.

**Secure Boot stays on.** Valorant and some other anti-cheat games need
Secure Boot and TPM 2.0 on in Windows 11. Turning Secure Boot off and on in
the firmware for every switch would be miserable, so e os can start with it
on. This works on any UEFI computer, with or without Windows.

- `e set up secure boot` walks you through it:
  1. You put the firmware in Setup Mode once. e says where that usually is
     for common makers.
  2. e enrolls its own key next to Microsoft's (with `sbctl`), so Windows
     and graphics card firmware keep working.
  3. You turn Secure Boot on.
- Each version's kernel, initramfs and settings become one signed file on
  the FAT partition (a unified kernel image). GRUB is signed, with its
  modules built in. The trial start gets its own signed file with the trial
  settings.
- The keys are generated on the computer at install. They live in a
  subvolume that every version shares, readable by root only, and on the
  encrypted partition when encryption is on.
- After the keys change, BitLocker may ask for its recovery key once.
- TPM 2.0 is a firmware switch that Windows uses. e os leaves it alone.

### 15. Staying light

All in one place:

- Nothing new runs all the time. There's a pacman hook, a check that only
  runs on a trial start, a daily snapshot of `/home`, and the weekly update
  only if you turn it on.
- Printing, Bluetooth and the like are only installed when the computer has
  them or you ask.
- Background work runs at the lowest priority, and waits for gaming mode,
  low battery and metered connections.
- Versions take no space until files change, and cleanup keeps the disk at
  least 15% free.
- Package files come from fast mirrors, downloaded once into the shared
  cache, which still keeps 2 old copies of each package.
- No fallback initramfs, and the boot menu adds a one-second pause at most.
- One box per distro, and Flatpak and Nix share what they can.
- The robot only runs when Arch has a new day, and rebuilds the ISO at most
  weekly unless e os changed.

### 16. Testing

- **Here:**
  - shellcheck on every script.
  - Dry runs of the installer (new layout, GRUB, UEFI and BIOS).
  - Dry runs of the update script, every step, with btrfs, pacman and
    grub-editenv replaced by stand-ins that record what they were asked to
    do.
  - The menu script, with its output compared to what's expected.
  - Cleanup and carry-over.
  - Hardware detection with made-up `lspci` and `lsusb` output, like the
    existing graphics card tests.
  - In e ultra: tests for the VM sentences (with `-n`), for `update
    everything` with stand-in flatpak, distrobox and nix, and for `from nix`,
    on its existing CI (Ubuntu, Arch, Fedora, Windows).
- **The robot:** on every push to E-os, the same install, update, start and
  go-back checks as the daily run. Once a week it also installs with
  encryption (typing the password over the serial port) and next to a fake
  Windows disk.
- **Real hardware:** kalshux's first install.

### 17. Order of work

1. The ISO, then a VM or a USB. It's small and separate, and useful right
   away for trying e os in a VM.
2. The stable system: disk (with encryption), boot, versions, restore
   points, updates, trial starts and going back, and the new sentences.
   Tested by the robot on every push.
3. The robot's daily run, the `channel` release, the ISO from the tested
   day, e os's own updates and the token.
4. Apps: updating everything, Nix, and AUR apps in a box.
5. Things just work: hardware detection, video decoding, the firewall,
   printers, and the welcome page.
6. Games and Windows programs.
7. Your files: getting deleted files back, and backups.
8. Next to Windows, Secure Boot, and `e play` for Windows-only games.

## Left to the builder

- File and unit names, the menu's exact text, timeouts, priorities and other
  small numbers.
- How the robot runs the install and the checks inside the VM, and the
  test-only automatic login.
- The exact rule for which AUR packages have to go in the system.
- How the running system's pacman gets package files from a mirror first.
- Which browsers and everyday apps the welcome page offers.
- The ports `allow <app> through the firewall` knows.
- How `will <game> work` finds a game by its name.
- How `set up secure boot` explains Setup Mode for common firmware makers.

## Risks

- **New code at boot.** A bug in the menu script could stop a computer from
  starting. The script never removes the current default, writes the menu
  safely, and the robot tests it every day.
- **Carry-over can miss state kept in unusual places.** At worst, a setting
  changed after the update was built is missing in the new version. It's
  still in the version before.
- **The archive's speed.** Only lists and rare old files come from it, so it
  shouldn't matter. If it does, an archive mirror can be added.
- **NVIDIA:** a DKMS build failing in a next version means that version isn't
  offered.
- **The token:** a stolen token can read E-os. It's read-only, for one repo,
  and only root can read the file.
- **Actions minutes** while the repo is private, hence the budget.
- **Untested here:** the Windows VM path, and everything on real hardware.
- **Next to Windows** means working on a disk that has Windows on it. The
  installer never changes existing partitions and only uses free space, and
  the robot tests it with a fake Windows disk.
- **Encryption:** a forgotten disk password means the files are gone.
- **Game lookups** use two community-run websites. If they change, `will
  <game> work` says it can't tell instead of guessing.
- **Secure Boot setup happens in each computer's firmware, which differs
  between makers.** e explains, but some firmware is confusing. Keeping
  Microsoft's keys avoids the known case where removing them stops a
  graphics card from showing anything.
