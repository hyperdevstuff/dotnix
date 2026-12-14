{ ... }:

{
  # Foot reads include anywhere in the file; HM's ini module can't express
  # a top-level include, so the config is written by hand. foot itself is
  # installed via modules/nixos/desktop.nix.
  xdg.configFile."foot/foot.ini".text = ''
    include=/home/hyper/.config/matugen/generated/foot-colors.ini

    [main]
    font=JetBrainsMono Nerd Font:size=12
    pad=12x12

    [cursor]
    style=beam

    [scrollback]
    lines=10000

    [bell]
    system=no
    urgent=no

    [csd]
    preferred=none

    [mouse]
    hide-when-typing=yes

    [colors-dark]
    alpha=0.94
    blur=yes
  '';
}
