#!/usr/bin/env bash
# Baixa as bases nas versoes testadas e aplica as correcoes do Moto G06.
set -euo pipefail
cd "$(dirname "$0")"
rm -rf build; mkdir build
git clone -q https://github.com/LizzaM1net/hyprland-android build/hyprland-android
git -C build/hyprland-android checkout -q 0bfcd47690a1bbcb5310777c58474c0b28de2934
git clone -q https://github.com/libhybris/libhybris build/libhybris
git -C build/libhybris checkout -q 7079712a42ea2754adf747e70c6cc75764c8596e
git -C build/libhybris apply ../../patches/libhybris-moto.patch
# MediaTek: o buffer tem 3 descritores e o dmabuf nao e o primeiro
python3 - <<'PY'
p='build/hyprland-android/packages/aquamarine/aquamarine-phone.patch'
s=open(p).read(); old='dup(h->data[0]);'; assert s.count(old)==1
new='dup([&]{ for (int i = 0; i < h->numFds; i++) { char p[64], l[16] = {}; snprintf(p, sizeof p, "/proc/self/fd/%d", h->data[i]); if (readlink(p, l, sizeof l - 1) > 0 && !__builtin_strncmp(l, "/dmabuf", 7)) return h->data[i]; } return h->data[0]; }());'
open(p,'w').write(s.replace(old,new))
PY
echo "pronto em build/"
