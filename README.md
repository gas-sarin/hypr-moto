# hypr-moto

Hyprland direto na tela do Moto G06 (MT6768, Mali-G52, Android 15, root), em chroot Arch.
Base: https://github.com/LizzaM1net/hyprland-android

## Ja testado no aparelho
- GPU via libhybris: GLES 3.2, desenho em AHardwareBuffer.
- Tela por DRM (`/dev/dri/card0`, 720x1640) com page flip.
- Parar e religar a interface sem reiniciar: zygote, vendor.hwcomposer, surfaceflinger; depois reiniciar netd e wificond.

## Correcoes necessarias
- Bloco TLS da bionic em tp-8, slots reservados no executavel e `glibc.pthread.rseq=0`.
- `/system/lib64` antes de `/vendor` no caminho do libhybris.
- Escolher o descritor `/dmabuf` do buffer (nao o primeiro).

## Falta
1. Compilar no GitHub Actions (workflow `build`, ainda nao validado).
2. Ajustar `launch.sh` para os nomes de servico deste aparelho.
3. Chroot, toque, teclado virtual, internet e dotfiles.
