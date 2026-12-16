{
  hosts.tejingdesk.nixos.cfg = { config, lib, my, ... }: let
    inherit (lib) mkIf;
    inherit (my.lib) readSecret;
  in {
    boot.initrd.systemd.emergencyAccess = readSecret false ./pwhash.secret;
    users.users.root = {
      password = mkIf (config.users.users.root.hashedPassword == null) "password"; # Fallback for locked build
      hashedPassword = readSecret null ./pwhash.secret;
    };
  };
}
