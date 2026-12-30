{ ... }:
{
  imports = [
    ./universal
    ./secrets
    ./contabo-networking.nix
    ./gnome-desktop.nix
    ./lix.nix
    ./hyprland.nix
    ./remote-luks-key.nix
    ./fail2ban.nix
    ./firmware-update.nix
    ./openssh.nix
    ./autoupgrade.nix
    ./pkgs-unstable.nix
  ];
}
