#!/usr/bin/env bash
# Archinum archiso profile.
# shellcheck disable=SC2034

iso_name="archinum"
iso_label="ARCHINUM_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"
iso_publisher="Archinum <https://archinum.dev>"
iso_application="Archinum Live Desktop and Installer"
iso_version="$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y.%m.%d)"
install_dir="archinum"
bootmodes=('bios.syslinux'
           'uefi.systemd-boot')
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=('-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M')
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--auto-threads=logical' '--long' '-19')
# mkarchiso copies airootfs with --no-preserve=mode, so every mode that the
# live system depends on must be listed here. A trailing slash applies the
# mode recursively.
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/root/customize_airootfs.sh"]="0:0:755"
  ["/usr/share/archinum/bin/"]="0:0:755"
  ["/usr/share/archinum/install/"]="0:0:755"
  ["/usr/share/archinum/migrations/"]="0:0:755"
  ["/usr/share/archinum/default/scripts/"]="0:0:755"
  ["/usr/share/archinum/default/airootfs/"]="0:0:755"
)
