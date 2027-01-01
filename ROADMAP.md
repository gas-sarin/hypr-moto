# Lornowo no Moto G06: estado e próximos passos

Resumo curto. O plano detalhado (de outro modelo, não conferido item a item) está em `docs/PLANO.md`.

## Funciona (testado no aparelho)
- Hyprland e Lornowo na GPU Mali, toque, teclado, botões, volta para o Android
- Wi-Fi, dados móveis, brilho, alto-falante (ALSA direto, teste fora da sessão)

## No código, falta testar no aparelho
- Som e volume dentro da sessão
- Bloqueio, gestos após desbloquear, 3 dedos, menu de apps e de energia
- Modos de bateria e aviso
- Vibração, barra de botões, temporizador, tela que apagava após desbloquear

## Próximos
1. Testar a lista acima e corrigir o que falhar
2. Segurança da sessão: trava contra duas aberturas e instalação de pacotes sem atualização parcial
3. Fone e microfone
4. Usuário sem root
5. Sair da dependência do Termux
