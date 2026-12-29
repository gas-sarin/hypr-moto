#!/usr/bin/env bash
# Baixa o projeto base na versao testada e aplica as correcoes do Moto G06.
set -euo pipefail
cd "$(dirname "$0")"
rm -rf build; mkdir build
git clone -q https://github.com/LizzaM1net/hyprland-android build/base
git -C build/base checkout -q 0bfcd47690a1bbcb5310777c58474c0b28de2934
export HYBRIS_COMMIT=7079712a42ea2754adf747e70c6cc75764c8596e
cp patches/libhybris-tls.py build/base/packages/libhybris/
python3 - <<'PY'
import os
def troca(arq, velho, novo):
    s=open(arq).read(); assert s.count(velho)==1, (arq, velho); open(arq,'w').write(s.replace(velho,novo))
P='build/base/packages/'
troca(P+'libhybris/PKGBUILD', 'libhybris.git\'', 'libhybris.git#commit='+os.environ['HYBRIS_COMMIT']+'\'')
troca(P+'libhybris/PKGBUILD', '\tcd libhybris/hybris\n\t./autogen.sh\n', '\t(cd libhybris/hybris/common && python3 "$startdir/libhybris-tls.py")\n\tcd libhybris/hybris\n\t./autogen.sh\n')
# MediaTek: o buffer tem 3 descritores e o dmabuf nao e o primeiro
troca(P+'aquamarine/aquamarine-phone.patch', 'dup(h->data[0]);', 'dup([&]{ for (int i = 0; i < h->numFds; i++) { char p[64], l[16] = {}; snprintf(p, sizeof p, "/proc/self/fd/%d", h->data[i]); if (readlink(p, l, sizeof l - 1) > 0 && !__builtin_strncmp(l, "/dmabuf", 7)) return h->data[i]; } return h->data[0]; }());')
# o PKGBUILD confere o checksum do patch que acabamos de mudar
import hashlib
troca(P+'aquamarine/PKGBUILD', '648ebdc957e2b9d3d6baa3281f8908fc4161e346a1276b3c857876afa4f111ca',
      hashlib.sha256(open(P+'aquamarine/aquamarine-phone.patch','rb').read()).hexdigest())
# so o necessario para abrir o Hyprland
m='build/base/rootfs/makepkg-inner.sh'
s=open(m).read(); a=s.index('for p in hypr-udev-rules'); b=s.index('; do', a)
open(m,'w').write(s[:a]+'for p in hypr-udev-rules libhybris ws-egl aquamarine hyprland'+s[b:])
PY
echo "pronto em build/base"
