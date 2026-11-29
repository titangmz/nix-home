# Imperative packages

A personal Nix profile for packages installed by hand on one machine, without a switch and without touching git. Every profile has it, the server included. Home Manager declares that the profile exists and how it is wired in, never what it holds.

```bash
np install vlc                 # a bare name means nixpkgs#vlc
np install github:owner/repo#tool
np                             # list
np remove vlc
np upgrade                     # everything; or name packages
np history
np rollback
```

`np` is in [`modules/scripts`](../scripts/README.md). Any other command goes to `nix profile` for this profile.

The profile is `~/.local/state/nix/profiles/personal`, apart from the default profile that Home Manager installs into, so nothing installed by hand can collide with a switch.

- **Declared tools win.** The profile's `bin` is last on `PATH`, and its desktop entries are last in `XDG_DATA_DIRS`. `np install git` does not replace the Git this repo installs.
- **Versions follow the lock.** `nixpkgs` in the user flake registry is the nixpkgs in `flake.lock`, so `np install` reuses what the store already has, and so do `nix shell nixpkgs#...` and `nix run nixpkgs#...`. After `just update` and `just switch`, run `np upgrade`. Nothing upgrades the profile automatically. For a newer package, name the source: `np install github:NixOS/nixpkgs/nixos-unstable#vlc`.
- **Unfree packages install.** `np install` and `np upgrade` set `NIXPKGS_ALLOW_UNFREE=1` and pass `--impure`.
- **`just clean` deletes the profile's older versions**, like every other generation. What is installed stays; `np rollback` has nothing to return to afterwards.

A new command works in the same shell. Zsh completions that a package ships load in a new shell.

On Linux, launchers find a graphical app's desktop entry and icon. On macOS a graphical app installed this way does not appear in Spotlight or Launchpad; declare it in Home Manager instead, which copies it into place.

After the first switch that adds this module, open a new shell. On the NixOS desktop, log in again so the launcher's session has the new `PATH` and `XDG_DATA_DIRS`.
