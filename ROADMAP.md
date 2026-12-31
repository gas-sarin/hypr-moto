# hypr-moto: Linux no Moto G06 sem a interface do Android

## Funciona (testado no aparelho, 29/12/2026)
- Hyprland 0.57.2 na Mali-G52, chroot Arch ARM montado pelo GitHub Actions
- Toque, botões de volume, teclado (wvkbd com o patch dos dotfiles), foot, wallpaper
- Volta para o Android pelo volume menos, sem reiniciar

## Como abrir
`abrir.sh` em /data/local/tmp. Teclado: workflow `teclado`.

## Próximas etapas
1. Rede dentro da sessão (Wi-Fi primeiro)
2. Barra e painéis: portar o Quickshell dos dotfiles-termux para o Hyprland
3. Painéis no estilo Noctalia (Wi-Fi, Bluetooth, dados, energia, brilho, bateria)
4. Vibração, som e volume
5. Ricing e uso diário (abertura fácil, suspensão, bloqueio)
6. Ligação, SMS, dados móveis
7. Bluetooth e câmera (os mais incertos)

## Direção
Usar serviços padrão do Linux (NetworkManager, PipeWire, BlueZ, ofono) sempre que der,
para os painéis do Noctalia v4 (Quickshell, licença MIT) servirem de base com pouca mudança.

## Pendências
- Hyprland dá segfault ao sair (139)
- Notificações de aviso do Hyprland na abertura
- `launch.sh` do projeto original não é usado

## GPU nos programas
Causa: descritor errado do buffer MediaTek (dmabuf funciona). Falta recompilar o quickshell para o Qt atual.

## Marco
Barra do Lornowo na GPU (Quickshell). Exigiu: fd certo do dmabuf MediaTek, libreserva.so (TLS e regra do Qt para OpenGL ES).

## Decisao de interface
So o modo de abas com cards. Remover o codigo dos paineis deslizantes na limpeza final.

## Pedidos
Som, Bluetooth, usuario sem root, camera, telefonia, Waydroid.
