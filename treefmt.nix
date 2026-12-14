{
  pkgs,
  treefmt-nix,
  zig,
}:
treefmt-nix.lib.evalModule pkgs {
  projectRootFile = "flake.nix";
  programs = {
    alejandra.enable = true;
    deadnix.enable = true;
    statix = {
      enable = true;
      disabled-lints = ["repeated_keys"];
    };
    zig = {
      enable = true;
      package = zig;
    };
  };
  settings.formatter = {
    statix.priority = 1;
    deadnix.priority = 2;
    alejandra.priority = 3;
  };
}
