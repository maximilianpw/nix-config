# PLACEHOLDER until harry arrives: replace this file with the output of
#   nixos-generate-config --no-filesystems --show-hardware-config
# run on the laptop. Filesystems, swap and LUKS come from harry-disko.nix, so
# they must not be generated here. The values below are the usual set for a
# Framework 13 on Intel and only keep the configuration evaluable.
{
  config,
  lib,
  modulesPath,
  ...
}: {
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
  ];

  boot.initrd.availableKernelModules = ["xhci_pci" "thunderbolt" "nvme" "usb_storage" "sd_mod"];
  boot.initrd.kernelModules = [];
  boot.kernelModules = ["kvm-intel"];
  boot.extraModulePackages = [];

  networking.useDHCP = lib.mkDefault true;

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
