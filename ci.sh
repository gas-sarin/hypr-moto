#!/usr/bin/env bash
# Roda dentro do container Arch Linux ARM, com o projeto base em /work.
set -euo pipefail
sed -i 's/^#\?DisableSandboxSyscalls.*/DisableSandboxSyscalls/; s/^\[options\]/[options]\nDisableSandboxFilesystem\nDisableSandboxSyscalls/; s/^CheckSpace/#CheckSpace/' /etc/pacman.conf
pacman-key --init && pacman-key --populate archlinuxarm
pacman -Syu --noconfirm --ignore 'linux*'
lista=$(grep -vE '^\s*(#|$)' /work/rootfs/packages)
pacman -S --noconfirm --needed base-devel python libglvnd $(pacman -Slq | grep -xF "$lista")
# Os cabecalhos do NDK usam marcacoes de versao que so o cdefs.h da bionic define.
cat >> /usr/include/sys/cdefs.h <<'H'
#ifndef __INTRODUCED_IN
#define __INTRODUCED_IN(...)
#define __DEPRECATED_IN(...)
#define __REMOVED_IN(...)
#endif
H
cd /work && bash rootfs/makepkg-inner.sh
mkdir -p /work/saida && cp /home/builder/packages/*/*.pkg.tar.* /work/saida/

# Monta o chroot pronto, para nao instalar nada no celular.
pacman -S --noconfirm --needed arch-install-scripts
extra="mesa libglvnd libcanberra libei libx11 libxcb xcb-util xcb-util-errors xcb-util-keysyms xcb-util-wm xorg-xwayland libxfixes libxcursor libxcomposite libxrender libxres libsm libproxy sdbus-cpp hwdata"
nomes=$({ grep -vE '^\s*(#|$)' /work/rootfs/packages; printf '%s\n' $extra; } | sort -u)
R=/tmp/root
mkdir -p $R
pacstrap -C /etc/pacman.conf -M $R $(pacman -Slq | grep -xF "$nomes")
pacman --root $R --dbpath $R/var/lib/pacman -U -dd --noconfirm --overwrite '*' \
  $(ls /work/saida/*.pkg.tar.* | grep -vE 'hyprpm|-debug-')
install -Dm644 /work/rootfs/session/session-env.sh $R/etc/profile.d/hypr-session.sh
echo 'export GLIBC_TUNABLES=glibc.pthread.rseq=0' >> $R/etc/profile.d/hypr-session.sh
install -Dm644 /work/rootfs/session/hyprland-phone.lua $R/usr/share/hypr/hyprland-phone.lua
# falha aqui se faltar alguma biblioteca
chroot $R /usr/lib/ld-linux-aarch64.so.1 --list /usr/bin/Hyprland > /tmp/libs.txt
if grep 'not found' /tmp/libs.txt; then exit 1; fi
rm -rf $R/var/cache/pacman/pkg/* $R/usr/share/{doc,man,info,gtk-doc}
tar -C $R --numeric-owner -czf /work/saida/rootfs.tar.gz .
ls -lh /work/saida/rootfs.tar.gz
