# Declarative root-disk layout for harry (Framework Laptop 13 Pro, 32 GB).
# One LUKS container holds LVM, so a single passphrase unlocks both the btrfs
# root and the swap volume hibernation resumes from. A swap LV, unlike a btrfs
# swapfile, needs no resume_offset that is only known after creation.
#
# Imported by machines/harry.nix, so it also generates harry's fileSystems,
# swapDevices, LUKS initrd entry and boot.resumeDevice.
#
# The drive is a Samsung 990 EVO Plus 2 TB. Before installing, replace
# REPLACE-WITH-SERIAL with its serial from `ls -l /dev/disk/by-id/nvme-Samsung*`
# (the entry without `_1` or `-part`; never a /dev/nvmeXnY kernel name). The
# placeholder is not a block device, so BOOTSTRAP.md's guard refuses to erase
# anything until it is replaced. Inspect the plan first:
#   nix run .#disko -- --dry-run --mode disko ./machines/hardware/harry-disko.nix
# The same command without `--dry-run` is destructive and asks for the new
# LUKS passphrase.
let
  btrfsOptions = ["compress=zstd" "noatime"];
in {
  disko.devices = {
    disk.main = {
      type = "disk";
      device = "/dev/disk/by-id/nvme-Samsung_SSD_990_EVO_Plus_2TB_REPLACE-WITH-SERIAL";
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = ["fmask=0077" "dmask=0077"];
            };
          };
          luks = {
            size = "100%";
            content = {
              type = "luks";
              name = "cryptroot";
              settings.allowDiscards = true;
              content = {
                type = "lvm_pv";
                vg = "pool";
              };
            };
          };
        };
      };
    };

    lvm_vg.pool = {
      type = "lvm_vg";
      lvs = {
        # RAM plus headroom so a full hibernation image always fits.
        swap = {
          size = "36G";
          content = {
            type = "swap";
            resumeDevice = true;
          };
        };
        # 100% sizes are created after fixed ones, so swap is carved out first.
        root = {
          size = "100%FREE";
          content = {
            type = "btrfs";
            extraArgs = ["-f"];
            subvolumes = {
              "@root" = {
                mountpoint = "/";
                mountOptions = btrfsOptions;
              };
              "@home" = {
                mountpoint = "/home";
                mountOptions = btrfsOptions;
              };
              "@nix" = {
                mountpoint = "/nix";
                mountOptions = btrfsOptions;
              };
              "@log" = {
                mountpoint = "/var/log";
                mountOptions = btrfsOptions;
              };
            };
          };
        };
      };
    };
  };
}
