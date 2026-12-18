{ my, ... }:

{
  my.nixpkgs.overlays = [
    my.overlays.gh-urxvt-fix-termenv
  ];

  users.tejing.hm.cfg = { lib, my, pkgs, ... }: {
    home.packages = builtins.attrValues {
      inherit (pkgs)
        github-cli
        git-absorb
        nixpkgs-review
        # perhaps this should be left to individual development environments?
        ruby
        ghc
        calc
      ;
      inherit (pkgs.rocqPackages)
        coq
      ;
    };

    programs.git = {
      enable = true;
      ignores = [ "*~" ".#*" "\\#*#" ];
      signing.key = "963D3AFB8AA4D693153C150046E96F6FF44F3D74";
      signing.signByDefault = true;
      settings = {
        user.name = "Jeff Huffman";
        user.email = "tejing@tejing.com";
        tag.gpgSign = true;
        gcrypt.publish-participants = true;
        gcrypt.participants = "963D3AFB8AA4D693153C150046E96F6FF44F3D74";
        gcrypt.gpg-args = "--quiet";
        init.defaultBranch = "master";
        push.default = "current";
        push.autosetupremote = true;
        branch.autosetupmerge = "simple";
        advice.detachedHead = false;
        checkout.guess = false;
      };
    };

    programs.direnv.enable = true;
    programs.direnv.nix-direnv.enable = true;
    programs.direnv.config.global = {
      # Regex that matches every string other than "using nix".
      log_filter = "^($|[^u].*$|u(($|[^s].*$|s(($|[^i].*$|i(($|[^n].*$|n(($|[^g].*$|g(($|[^ ].*$| (($|[^n].*$|n(($|[^i].*$|i(($|[^x].*$|x.+$)))))))))))))))))";
      hide_env_diff = true;
    };

    # Workaround for https://github.com/nix-community/nix-direnv/issues/786
    # Should be unnecessary once nix-direnv's version is greater than 3.2.0
    programs.direnv.stdlib = let
      cond = lib.versionAtLeast "3.2.0" pkgs.nix-direnv.version;
    in lib.mkIf (lib.warnIfNot cond "Remove obsolete workaround in ${__curPos.file} line ${toString __curPos.line}" cond) ''
      _nix_refresh_gcroots() { :; }
    '';

    # Retain build deps for building my moonlander firmware
    xdg.configFile.".moonlander-firmware-buildTools".source = my.pkgs.moonlander-firmware.buildTools;
  };
}
