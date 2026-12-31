# hypr-moto: Linux no Moto G06 sem a interface do Android

Meta: depender o mínimo do Android e ter a experiência de um Linux mobile de verdade.

## Funciona (testado no aparelho)
- Hyprland na Mali-G52, chroot Arch em /data/local/tmp/rootfs, volta para o Android
- Toque, botões, teclado, Wi-Fi (NetworkManager), dados móveis, brilho
- Lornowo shell (Quickshell) na GPU, gestos de borda

## Feito, falta testar
- Bloqueio com PIN, limite de tentativas, animações e economia
- 3 dedos, menu de apps, miniaturas animadas, menu de energia, borda de cima, ~/wallpapers

## Fila
1. Áudio direto no ALSA + PipeWire (o PulseAudio do Termux falhou: OpenSL ES error 9)
2. Vibração e resposta tátil
3. Bateria: economia e super economia, automática, aviso de bateria baixa, suspensão real
4. Usuário sem root e pastas da pessoa
5. Sair do Termux: tudo numa pasta própria
6. Barra customizável (colada na borda), 3 botões, dock, mais temas
7. Opções do compositor nos ajustes; clima
8. Giro automático e trava; gestos de balançar (sensores)
9. Roteador / ponto de acesso
10. Firefox ESR ajustado para celular; Pamac
11. App de relógio e alarmes; iniciar no boot (sem root, segue para o Android)

## Difíceis / incertos
- Telefonia e SMS (ofono), GPS, Bluetooth (kernel sem HCIVHCI), câmera, leitor de QR
- Digital (serviço do Android), apps Android (Waydroid)

## Notas técnicas
- MediaTek: o dmabuf do buffer não é o primeiro descritor
- libreserva.so: reserva de TLS para a bionic e regra do Qt para OpenGL ES
- Segfault do Hyprland ao sair
