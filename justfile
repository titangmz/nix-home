set positional-arguments := true

# Open the interactive command menu (or list commands outside a terminal).
default:
    @bash ./scripts/menu.sh

# Apply a profile; name it once and later runs reuse it. The nixos profile switches the system too.
switch *args:
    ./scripts/switch.sh "$@"

# First-time setup: install Nix if needed, then apply a profile, for example `just bootstrap server`.
bootstrap profile:
    ./bootstrap.sh "$1"

# Delete old generations and everything in the Nix store they alone used. Rollbacks are lost.
clean:
    nix-collect-garbage -d
    # NixOS keeps system generations under root; refresh the boot menu once they are gone.
    if [ -e /etc/NIXOS ]; then sudo nix-collect-garbage -d && sudo /run/current-system/bin/switch-to-configuration boot; fi

# Update all flake inputs, then run the checks. Switch afterwards to apply.
update:
    nix flake update --flake "path:{{justfile_directory()}}"
    just check

# Format Nix files.
fmt:
    nix fmt

# Evaluate every machine's config, then build and run this machine's checks.
check:
    nix flake check --all-systems --no-build "path:{{justfile_directory()}}"
    nix flake check "path:{{justfile_directory()}}"

# Reload Hyprland after editing its checkout configuration.
reload:
    hyprctl reload config-only

# Reload the installed tmux configuration in the current server.
reload-tmux:
    tmux source-file "$HOME/.config/tmux/tmux.conf"

# Restart the wallpaper service after changing the local override.
wallpaper:
    systemctl --user restart desktop-wallpaper.service

# Configure screen order, main screen, and default workspaces with Gum.
setup-monitors *args:
    ./scripts/setup-monitors.sh "$@"

# Exit the current Hyprland session.
logout:
    hyprctl dispatch 'hl.dsp.exit()'

# Time one real switch, including build and activation output.
benchmark-switch:
    hyperfine --runs 10 --show-output 'just switch'
