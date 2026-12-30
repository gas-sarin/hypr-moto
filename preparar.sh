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
# A bionic e o driver usam os primeiros espacos por thread do programa: reserva no Hyprland
H=P+'hyprland/PKGBUILD'
troca(H, '\tpatch -p1 < ../hyprland-phone.patch\n', '\tpatch -p1 < ../hyprland-phone.patch\n\tcat >> src/main.cpp <<"EOF"\n\nextern "C" { __attribute__((section(".tdata"), used)) __thread void* hypr_bionic_slots[16]; }\nEOF\n')
troca(H, '\tmake release PREFIX=/usr\n', '\tmake release PREFIX=/usr\n\t[ "$(readelf -sW build/Hyprland | awk \'$8=="hypr_bionic_slots"{print $2; exit}\')" = 0000000000000000 ] || { echo "bloco da bionic fora do lugar"; return 1; }\n')
# MediaTek, nos outros dois lugares: o teste de dmabuf do Hyprland e o envio do buffer pelos programas
def fd(h):
    return ('[&]{ for (int i = 0; i < '+h+'->numFds; i++) { char p[64], l[16] = {}; '
            'snprintf(p, sizeof p, "/proc/self/fd/%d", '+h+'->data[i]); '
            'if (readlink(p, l, sizeof l - 1) > 0 && !__builtin_strncmp(l, "/dmabuf", 7)) return '+h+'->data[i]; } '
            'return '+h+'->data[0]; }()')
antes = hashlib.sha256(open(P+'hyprland/hyprland-phone.patch','rb').read()).hexdigest()
troca(H, '\tcat >> src/main.cpp <<"EOF"', '\tsed -i -e "1i #include <cstdio>" -e "1i #include <unistd.h>" src/render/OpenGL.cpp\n\tcat >> src/main.cpp <<"EOF"')
troca(P+'hyprland/hyprland-phone.patch', 'EGL_DMA_BUF_PLANE0_FD_EXT,     handle->data[0],',
      'EGL_DMA_BUF_PLANE0_FD_EXT,     ' + fd('handle') + ',')
troca(P+'hyprland/PKGBUILD', antes, hashlib.sha256(open(P+'hyprland/hyprland-phone.patch','rb').read()).hexdigest())
W='build/base/ws-egl/'
C=W+'upstream/platforms/wayland/wayland_window_common.cpp'
troca(C, 'zwp_linux_buffer_params_v1_add(params, handle->data[0], 0, 0,', 'zwp_linux_buffer_params_v1_add(params, ' + fd('handle') + ', 0, 0,')
troca(C, '#include <hardware/gralloc.h>\n', '#include <hardware/gralloc.h>\n#include <cstdio>\n#include <unistd.h>\n')
# buffer linear (sem compressao da Mali), como o aquamarine ja pede
troca(W+'hypr/gralloc_ahb.cpp', 'desc.usage  = _gr_to_ahb_usage(usage);', 'desc.usage  = _gr_to_ahb_usage(usage) | AHARDWAREBUFFER_USAGE_CPU_READ_OFTEN;')
# so o necessario para abrir o Hyprland
m='build/base/rootfs/makepkg-inner.sh'
s=open(m).read(); a=s.index('for p in hypr-udev-rules'); b=s.index('; do', a)
open(m,'w').write(s[:a]+'for p in hypr-udev-rules libhybris ws-egl aquamarine hyprland'+s[b:])
PY
echo "pronto em build/base"
