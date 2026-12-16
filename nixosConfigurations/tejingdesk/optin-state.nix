{
  hosts.tejingdesk.nixos.cfg = { config, lib, my, pkgs, ... }: lib.mkIf (! my.isBuildVm) {
    # Don't bother with the lecture or the need to keep state about who's been lectured
    security.sudo.extraConfig = "Defaults lecture=\"never\"";

    # point nixos-rebuild at my flake
    environment.etc."nixos/flake.nix".source = "/mnt/persist/tejing/flake/flake.nix";

    # switch-to-configuration refuses to operate without this tag
    environment.etc.NIXOS.text = "";

    # set machine id
    environment.etc.machine-id = lib.mkIf (! my.lib.isRepoLocked) {
      source = ./machine-id.secret;
      mode = "0644";
    };

    # keep hardware clock adjustment data
    environment.etc.adjtime.source = "/mnt/cache/tejingdesk/adjtime";

    # prevent tmpfiles.d warning about /var/log not being a symlink
    environment.etc."tmpfiles.d/var.conf".source = pkgs.runCommand "var.conf" { inputs = [ pkgs.gnused ]; } ''
      sed -e 's:^[^ ]\+ /var/log .\+$:L /var/log - - - - /mnt/cache/tejingdesk/logs:' ${config.systemd.package}/example/tmpfiles.d/var.conf > $out
    '';

    boot.initrd.systemd.mounts = [
      {
        name = "deviceroot.mount";
        after = [ "initrd-root-device.target" ];

        what = config.fileSystems."/".device;
        where = "/deviceroot";
        type = config.fileSystems."/".fsType;
        options = "subvol=/";
      }
    ];

    boot.initrd.systemd.services.create-root-subvolume = {
      wantedBy = [ "initrd.target" ];
      unitConfig.RequiresMountsFor = "/deviceroot";
      before = [ "sysroot.mount" ];
      serviceConfig.Type = "oneshot";
      description = "Root Subvolume Creator";

      path = [ pkgs.coreutils pkgs.gnugrep pkgs.btrfs-progs ];
      script = ''
        # do something sensible with leftover root subvolume, if present
        if [ -e /deviceroot/tejingdesk/root/new ]; then
          mv /deviceroot/tejingdesk/root/new /deviceroot/tejingdesk/root/root-$(($(ls /deviceroot/tejingdesk/root/ | grep -Eo '[0-9]+$' | sort -n | tail -n 1 ) + 1))
        fi

        # create new root subvolume
        btrfs subvolume create /deviceroot/tejingdesk/root/new

        # create needed directories
        mkdir -p /deviceroot/tejingdesk/root/new/var/lib/systemd

        # link state that's needed before tmpfiles.d is up and running
        ln -snfT /mnt/cache/tejingdesk/logs                /deviceroot/tejingdesk/root/new/var/log
        ln -snfT /mnt/persist/tejingdesk/nixos_id_maps     /deviceroot/tejingdesk/root/new/var/lib/nixos
        ln -snfT /mnt/cache/tejingdesk/systemd/random-seed /deviceroot/tejingdesk/root/new/var/lib/systemd/random-seed
        ln -snfT /mnt/cache/tejingdesk/systemd/timers      /deviceroot/tejingdesk/root/new/var/lib/systemd/timers
      '';
    };

    fileSystems."/var/lib/systemd/timesync" = {
      device = "/mnt/cache/tejingdesk/systemd/timesync";
      fsType = "none";
      options = [ "bind" ];
      neededForBoot = true;
    };

    boot.initrd.systemd.services.rename-root-subvolume = {
      wantedBy = [ "initrd.target" ];
      unitConfig.RequiresMountsFor = "/deviceroot";
      after = [ "sysroot.mount" ];
      serviceConfig.Type = "oneshot";
      description = "Root Subvolume Renamer";

      path = [ pkgs.coreutils pkgs.gnugrep ];
      script = ''
        # move new subvolume to unique name
        mv /deviceroot/tejingdesk/root/new /deviceroot/tejingdesk/root/root-$(($(ls /deviceroot/tejingdesk/root/ | grep -Eo '[0-9]+$' | sort -n | tail -n 1 ) + 1))
      '';
    };

    # clean up old root subvolumes periodically
    # leaves a minimum of 'keepAtLeast' copies
    # keeps anything whose successor is newer than 'cutoffDate'
    systemd.services.root-subvol-cleanup = let
      keepAtLeast = 5;
      cutoffDate = "30 days ago";
    in
      {
        description = "old root subvolume cleaner";
        startAt = "daily";
        script = ''
          set -euo pipefail
          cutoff="$(date -d ${lib.escapeShellArg cutoffDate} '+%s')"
          prev=$(date '+%s')
          count=${toString keepAtLeast}
          for f in $(ls -1Adt --time=birth /mnt/cache/tejingdesk/root/root-*);do
            cur="$(stat -c '%W' "$f")"
            if [ "$prev" -lt "$cutoff" ] && [ "$count" -lt 1 ]; then
              echo Removing subvolume "$f" recursively
              ${pkgs.btrfs-progs}/bin/btrfs subvolume list --sort=-path /mnt/cache/ | ${pkgs.gnused}/bin/sed -nE 's|^ID [0-9]+ gen [0-9]+ top level [0-9]+ path (.+)$|/mnt/cache/\1|;t ok;z;s/^$/Unrecognized line in output of "btrfs subvolume list". Failing./;w /dev/stderr'$'\n'''Q 1;:ok;\|^'"$f"'|p' | ${pkgs.findutils}/bin/xargs -d $'\n' ${pkgs.btrfs-progs}/bin/btrfs subvolume delete
            fi
            prev="$cur"
            count=$(($count - 1))
          done
        '';
      };
  };
}
