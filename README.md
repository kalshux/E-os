# e os

e os is a light Arch-based Linux for gaming and coding where you run the
whole system in plain words through [e ultra](https://github.com/kalshux/e-ultra-).
You type `e install steam`, `e set up coding` or `e change desktop to hyprland`
instead of learning package managers and config file paths.

Nothing is preinstalled except the desktop you pick and the e ultra app.
Everything else is one sentence away.

## Getting e os with e ultra

On any Linux or Windows computer with [e ultra](https://github.com/kalshux/e-ultra-)
2.0 or newer, the e os plugin downloads the newest ISO, checks it, and asks
whether to run it in a virtual machine or put it on a USB stick:

```
mkdir -p ~/.config/e-ultra/plugins
gh api repos/kalshux/E-os/contents/base/usr/share/e-ultra/plugins/e-os.sh \
  -H 'Accept: application/vnd.github.raw' > ~/.config/e-ultra/plugins/e-os.sh
e get e os
```

While this repository is private, the download needs GitHub access to it.
If `gh` is logged in to an account that can see it, e uses that. If not, e
asks once for a token: make a fine-grained one at
<https://github.com/settings/personal-access-tokens/new> with read-only
access to the Contents of kalshux/E-os. e keeps it in
`~/.config/e-ultra/e-os-token`, readable only by you, and forgets it if
GitHub stops accepting it.

A download that stops picks up where it left off the next time. A file that
doesn't match its checksum is deleted, and e says so.

## Installing e os

### What you need

- A 64-bit PC (x86_64). Both UEFI and older BIOS computers work.
- A USB stick of 2 GB or more. Everything on it is erased.
- A whole disk for e os. **Everything on that disk is erased.** Dual boot
  next to Windows isn't supported yet.
- Internet, by cable or Wi-Fi. The installer downloads the newest packages.
- Secure Boot turned off in the firmware settings.

### 1. Download the image

Get `e-os-x86_64.iso` (about 1.3 GB) and `e-os-x86_64.iso.sha256` from the
[latest release](https://github.com/kalshux/E-os/releases/tag/latest), or:

```
gh release download latest -R kalshux/E-os -p 'e-os-x86_64.iso*'
```

Check that it downloaded whole:

```
sha256sum -c e-os-x86_64.iso.sha256
```

On Windows, `certutil -hashfile e-os-x86_64.iso SHA256` prints the number
to compare with the one in the `.sha256` file.

### 2. Put it on a USB stick

With e ultra on Linux:

```
e burn e-os-x86_64.iso to usb
```

e looks in the current folder and in Downloads, and only ever writes to a
USB drive, never to a disk you use. Plain `e burn` lets you pick the file.

Without e ultra, use `dd` (replace `sdX` with your USB stick; check with
`lsblk` first):

```
sudo dd if=e-os-x86_64.iso of=/dev/sdX bs=4M status=progress conv=fsync oflag=direct
```

On Windows use [Rufus](https://rufus.ie) and pick **DD Image** mode when it
asks. On a Mac, [balenaEtcher](https://etcher.balena.io) works.

### 3. Start the computer from the USB stick

Plug the stick in, restart, and open the boot menu. The key depends on the
computer: usually F12, F11, F10, F8 or Esc right as it starts. Pick the USB
stick, then **e os live USB**.

If it doesn't show up, turn off Secure Boot in the firmware settings
(usually F2 or Del at start) and try again.

### 4. Run the installer

When the live USB is up, type:

```
e-os-install
```

(or `e install e os`). It asks, one at a time:

1. Wi-Fi, only if there's no internet yet
2. keyboard layout
3. language for e ultra and the system
4. time zone (it guesses one for you)
5. which disk to use. You type the disk's name again to confirm, because
   everything on it is erased. The USB stick isn't in the list.
6. desktop: KDE Plasma, GNOME, COSMIC, Xfce, Cinnamon, MATE, LXQt,
   Hyprland, Sway, i3, or none (console only)
7. extras: gaming (Steam, GameMode, MangoHud), coding (git and build
   tools), both or none
8. kernel: zen (recommended), lts or the plain Arch one
9. your username, password and the computer's name

Then it shows everything you picked, and nothing is changed until you type
`yes`. It takes a few minutes, depending on your internet.

### 5. First start

Take out the USB stick and restart. Log in with the username you picked;
the e ultra app opens. Things to try:

```
e set up coding
e change desktop to hyprland
e install steam
```

In a terminal you can also type a request without the `e`: lines that
aren't commands go to e.

Regular commands work as on any Arch system, so a project's install steps
work too. git, make and the compilers come installed. A command whose
program you don't have yet (`npm install`, `cargo build`, `docker run`)
gets that program installed first, then runs. Programs you install for
yourself with pip, pipx, cargo, go or gem run by name.

## Trying it in a virtual machine

With e ultra 2.0 or newer, `e get e os` asks, or:

```
e run e-os-x86_64.iso in a vm
```

e sets up QEMU (VirtualBox on Windows) and keeps the VM in `~/VMs`, so what
you install in it stays. `e start the e-os-x86_64 vm` starts it again.

With QEMU by hand on Linux:

```
qemu-img create -f qcow2 e-os.qcow2 30G
qemu-system-x86_64 -enable-kvm -m 4096 -smp 2 \
  -cdrom e-os-x86_64.iso -boot d -drive file=e-os.qcow2,if=virtio
```

Install to `/dev/vda`. Afterwards, start it without the `-cdrom` and `-boot d`
parts.

## Installing without questions

Every answer can come from a variable, so an install can run unattended:

```
E_OS_DISK=/dev/vda E_OS_DESKTOP=plasma E_OS_EXTRAS="gaming coding" \
E_OS_KERNEL=zen E_OS_USER=alex E_OS_PASSWORD=... E_OS_YES=1 e-os-install
```

The others are `E_OS_WIFI`, `E_OS_WIFI_PASS`, `E_OS_KEYMAP`, `E_OS_LANG`,
`E_OS_TZ`, `E_OS_HOSTNAME` and `E_OS_FIRMWARE` (uefi or bios).
`E_OS_DESKTOP` takes plasma, gnome, cosmic, xfce, cinnamon, mate, lxqt,
hyprland, sway, i3 or none. `E_OS_DRY=1` prints every command instead of
running it.

## Building the image

On a Linux machine with Docker:

```
docker run --rm --privileged -v "$PWD:/src" archlinux:latest bash /src/iso/ci.sh /src/out
```

The image lands in `out/`. CI builds it the same way and only publishes it
after it boots in a virtual machine (`tests/boot.sh`).

## License

MIT, by kalshux.
