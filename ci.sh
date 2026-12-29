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
