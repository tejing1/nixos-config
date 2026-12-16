{
  my.nixpkgs.allowUnfreePackages = [
    "nvidia-x11"
    "nvidia-kernel-modules"
    "nvidia-settings"
  ];

  hosts.tejingdesk.nixos.cfg = { lib, config, pkgs, my, ... }: {
    services.xserver.enable = true;

    # Disable Caps Lock
    services.xserver.xkb.options = "caps:none";

    # Use proprietary nvidia graphics driver
    services.xserver.videoDrivers = [ "nvidia" ];

    # GeForce GTX 970 is too old for the open drivers
    hardware.nvidia.open = false;
    hardware.nvidia.branch = "legacy_580";

    # Enable experimental nvidia_drm framebuffer console
    hardware.nvidia.modesetting.enable = true;
    boot.kernelParams = lib.mkIf (! my.isBuildVm) [ "nvidia-drm.fbdev=1" ];
    boot.initrd.availableKernelModules = lib.mkIf (! my.isBuildVm) [ "nvidia" "nvidia_modeset" "nvidia_drm" "nvidia_uvm" ];

    # 32-bit graphics libraries
    hardware.graphics.enable32Bit = true;

    environment.sessionVariables = {
      # I don't know why VA-API can't find the driver without this...
      LIBVA_DRIVER_NAME = "nvidia";

      # Seems to be necessary for the vaapi implementation to function due to an nvidia bug
      NVD_BACKEND = "direct";
    };
  };
}
