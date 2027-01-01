#!/system/bin/sh
# Moto G06: abre o Hyprland sem limite de tempo (segurar volume menos sai, volume mais mostra/esconde o teclado) e devolve o Android.
T=/data/local/tmp
R=$T/rootfs
LOG=$T/hypr.log

# Uma sessao de cada vez: duas brigariam pela tela, pelo Wi-Fi e pelo som.
PID=$T/lornowo.pid
if [ "$1" != dentro ]; then
	velho=$(cat $PID 2>/dev/null)
	if [ -n "$velho" ] && grep -q abrir.sh /proc/$velho/cmdline 2>/dev/null; then
		echo "o Linux ja esta aberto (processo $velho)"; exit 1
	fi
	echo $$ > /sys/fs/cgroup/cgroup.procs
	exec unshare -m sh "$0" dentro
fi

echo $$ > $PID

# Os mounts precisam ficar so neste processo. Se nao ficarem, sai sem tocar em nada.
mount -o rprivate none / 2>/dev/null || mount --make-rprivate /
if awk '$5=="/"' /proc/self/mountinfo | grep -q 'shared:'; then
	echo "mounts ainda compartilhados, abortando"; exit 1
fi
[ -x $R/usr/bin/Hyprland ] || { echo "chroot nao encontrado em $R"; exit 1; }

for d in dev proc sys system vendor apex odm; do
	[ -d /$d ] || continue
	mkdir -p $R/$d && mount --rbind /$d $R/$d || { echo "falhou montar /$d"; exit 1; }
done
mkdir -p $R/dev/shm $R/run $R/tmp $R/root/.config/hypr
mount -t tmpfs tmpfs $R/dev/shm
mount -t tmpfs tmpfs $R/run

# O udev do chroot muda dono e permissao dos dispositivos de entrada, e o Android
# deixa de ler o toque. Por isso o chroot ganha uma COPIA de /dev/input.
mount -t tmpfs -o mode=755 tmpfs $R/dev/input && cp -a /dev/input/. $R/dev/input/ || { echo "falhou copiar /dev/input"; exit 1; }
[ -c $R/dev/input/event0 ] || { echo "copia de /dev/input vazia"; exit 1; }
# Seguranca extra: guarda as permissoes originais e repoe no fim.
stat -c '%a %u:%g %n' /dev/input/* > $T/input.antes
chmod 700 $R/run
chmod 1777 $R/tmp

# Instala os pacotes que faltarem, com o Android ainda ligado.
if [ ! -x $R/usr/bin/foot ] || [ ! -x $R/usr/bin/swaybg ] || [ ! -x $R/usr/bin/nmtui ] || [ ! -x $R/usr/bin/wpa_supplicant ] || [ ! -x $R/usr/bin/quickshell ] || [ ! -x $R/usr/bin/python3 ] || [ ! -x $R/usr/bin/pactl ] || [ ! -x $R/usr/bin/ffmpeg ] || [ ! -x $R/usr/bin/pulseaudio ] || [ ! -x $R/usr/bin/amixer ]; then
	L=$R/var/lib/pacman/local
	for p in $(ls $L | sed 's/-[^-]*-[^-]*$//' | sort | uniq -d); do
		for d in $(ls -d $L/$p-* | sort -V | sed '$d'); do
			[ "$(basename $d | sed 's/-[^-]*-[^-]*$//')" = "$p" ] && rm -rf "$d"
		done
	done
	rm -f $R/etc/resolv.conf
	echo "nameserver 1.1.1.1" > $R/etc/resolv.conf
	sed -i 's/^CheckSpace/#CheckSpace/' $R/etc/pacman.conf
	timeout 600 chroot $R /usr/bin/env -i PATH=/usr/bin /usr/bin/pacman -Sy --noconfirm --needed --disable-sandbox foot ttf-dejavu swaybg networkmanager wpa_supplicant quickshell qt6-wayland qt6-multimedia qt6-svg python libpulse ffmpeg pulseaudio alsa-utils
	[ -x $R/usr/bin/quickshell ] || { echo "nao consegui instalar os pacotes"; exit 1; }
fi

# NetworkManager cuida SO do Wi-Fi; dados moveis continuam com o Android.
mkdir -p $R/etc/NetworkManager/conf.d $R/etc/udev/rules.d
printf '[main]\nrc-manager=file\n[keyfile]\nunmanaged-devices=*,except:interface-name:wlan0\n[global-dns-domain-*]\nservers=1.1.1.1,8.8.8.8\n' > $R/etc/NetworkManager/conf.d/hypr.conf
# impede o udev do chroot de renomear interfaces de rede
ln -sfn /dev/null $R/etc/udev/rules.d/80-net-setup-link.rules

# quickshell recompilado no GitHub (pasta ~/qs do Termux)
H=/data/data/com.termux/files/home
if ls $H/qs/quickshell-*.pkg.tar.* >/dev/null 2>&1; then
	cp $H/qs/quickshell-*.pkg.tar.* $R/root/
	chroot $R /usr/bin/env -i PATH=/usr/bin /usr/bin/sh -c 'pacman -U --noconfirm --disable-sandbox /root/quickshell-*.pkg.tar.*' && rm -f $H/qs/quickshell-*
	rm -f $R/root/quickshell-*.pkg.tar.*
fi

# reserva os espacos por thread que os drivers do Android usam (ver reserva.c)
[ -f /data/data/com.termux/files/home/src/hypr-moto/libreserva.so ] && install -m644 /data/data/com.termux/files/home/src/hypr-moto/libreserva.so $R/usr/lib/libreserva.so
[ -f $R/usr/lib/libreserva.so ] || { echo "falta a libreserva.so"; exit 1; }

# pacotes novos do GitHub (pasta ~/pk do Termux): instala so eles, sem tocar no resto
P=/data/data/com.termux/files/home/pk
if ls $P/*.pkg.tar.* >/dev/null 2>&1; then
	cp $P/hyprland-[0-9]*.pkg.tar.* $P/ws-egl-[0-9]*.pkg.tar.* $R/root/
	chroot $R /usr/bin/env -i PATH=/usr/bin /usr/bin/sh -c 'pacman -U -dd --noconfirm --disable-sandbox --overwrite "*" /root/hyprland-[0-9]*.pkg.tar.* /root/ws-egl-[0-9]*.pkg.tar.*' \
		&& rm -rf $P || { echo "falhou instalar os pacotes novos"; exit 1; }
	rm -f $R/root/*.pkg.tar.*
fi

# Traz dos dotfiles do Termux: teclado, fonte, tema do foot e wallpaper.
H=/data/data/com.termux/files/home
[ -f $H/kb/wvkbd-mobintl ] && install -m755 $H/kb/wvkbd-mobintl $R/usr/bin/wvkbd-mobintl
[ -x $R/usr/bin/wvkbd-mobintl ] || { echo "falta o teclado em $H/kb/wvkbd-mobintl"; exit 1; }
mkdir -p $R/usr/share/fonts/jetbrains $R/root/.config/foot $R/root/.cache/tx
cp $H/.fonts/JetBrainsMono/*.ttf $R/usr/share/fonts/jetbrains/ 2>/dev/null || echo "AVISO: sem a JetBrainsMono"
cp $H/.config/foot/foot.ini $R/root/.config/foot/foot.ini 2>/dev/null
: > $R/root/.cache/tx/foot.ini
cp $H/.cache/tx/foot.ini $R/root/.cache/tx/foot.ini 2>/dev/null
rm -f $R/root/wallpaper
cp $H/.config/wallpaper $R/root/wallpaper 2>/dev/null || echo "AVISO: sem wallpaper"

# Cores do teclado: as mesmas do tema atual (como no tx-ctl).
cor() {
	c=$(sed -n "s/.*\"$1\" *: *\"#\([0-9a-fA-F]*\)\".*/\1/p" $H/.cache/tx/tema.json 2>/dev/null | head -1)
	echo ${c:-$2}
}
base=$(cor base 1a1b26); text=$(cor text c0caf5); rose=$(cor rose 7aa2f7)
iris=$(cor iris bb9af7); love=$(cor love f7768e); pine=$(cor pine 9d7cd8)

# Lornowo shell: copia o repositorio do Termux e instala dentro do chroot.
if [ -d $H/src/lornowo-shell ]; then
	rm -rf $R/root/src/lornowo-shell
	mkdir -p $R/root/src $R/root/.cache/lornowo
	cp -r $H/src/lornowo-shell $R/root/src/
	chroot $R /usr/bin/env -i PATH=/usr/bin HOME=/root /usr/bin/bash /root/src/lornowo-shell/install.sh
	cp $H/.cache/tx/tema.json $R/root/.cache/lornowo/tema.json 2>/dev/null
else
	echo "AVISO: sem $H/src/lornowo-shell"
fi
rm -f $R/root/qs.log

# fuso horario do Android (o chroot nasce em UTC)
TZA=$(getprop persist.sys.timezone)
[ -n "$TZA" ] && [ -f $R/usr/share/zoneinfo/$TZA ] && ln -sfn /usr/share/zoneinfo/$TZA $R/etc/localtime
# a barra desenha o proprio fundo e le o caminho deste arquivo
mkdir -p $R/root/.cache/lornowo
mkdir -p $R/root/Downloads $R/root/Documentos $R/root/Imagens $R/root/Músicas $R/root/Vídeos
for d in wallpapers-v wallpapers-h; do
	mkdir -p $R/root/wallpapers/$d
	for o in $H/.config/$d $H/wallpapers/$d; do [ -d $o ] && cp -u $o/* $R/root/wallpapers/$d/ 2>/dev/null; done
done
# a escolha feita na barra vale mais que o wallpaper do Termux
W=$(cat $R/root/.config/lornowo/wall-v 2>/dev/null)
[ -n "$W" ] && [ -f "$R$W" ] || W=/root/wallpaper
[ -f "$R$W" ] && echo "$W" > $R/root/.cache/lornowo/wallpaper

rm -f $R/tmp/lornowo-tela.log $R/tmp/lornowo-tela.ms $R/tmp/lornowo-modo $R/tmp/brilho-modo $R/tmp/lornowo-trancado $R/tmp/lornowo-fim $R/tmp/lornowo-longo $R/tmp/gov-*

cat > $R/root/inicio.sh <<EOF
export PATH=/root/.local/bin:\$PATH
export DBUS_SESSION_BUS_ADDRESS=\$(dbus-daemon --session --fork --print-address)
(
	QSG_INFO=1 quickshell -c lornowo > /root/qs.log 2>&1 &
	sleep 10
	# a janela de relatorio de crash tambem se chama quickshell: olha o log
	grep -q "has crashed" /root/qs.log || exit
	pkill -x quickshell
	echo "=== caiu com a GPU, tentando pela CPU" >> /root/qs.log
	QT_QUICK_BACKEND=software quickshell -c lornowo >> /root/qs.log 2>&1
) &
[ -f /root/wallpaper ] && swaybg -i /root/wallpaper -m fill &
wvkbd-mobintl -H 590 -L 260 --fn "DejaVu Sans Bold 22" --corner-radius 0 -R 0 --no-popup \\
	--bg $base --fg $base --fg-sp $base --press $iris --press-sp $love --swipe $pine \\
	--text $text --text-sp $rose --text-press $base --text-press-sp $base \\
	--text-swipe $base --text-swipe-sp $base &
gestos3 > /root/gestos.log 2>&1 &
pulseaudio -n --daemonize=no --exit-idle-time=-1 --use-pid-file=false --log-target=stderr \\
	-L "module-alsa-sink device=hw:0,0 sink_name=alto_falante tsched=0 mmap=0 ignore_dB=1 rate=48000 format=s16le channels=2" \\
	-L module-native-protocol-unix -L module-suspend-on-idle > /root/pa.log 2>&1 &
exec foot
EOF

cat > $R/root/.config/hypr/hyprland.lua <<'EOF'
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })
hl.config({
    debug = { enable_stdout_logs = true, disable_logs = false },
    misc = { disable_hyprland_logo = true },
    animations = { enabled = false },
})
hl.bind("XF86AudioLowerVolume", hl.dsp.exit(), { long_press = true })
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("pkill -RTMIN -x wvkbd-mobintl"))
hl.on("hyprland.start", function()
    hl.exec_cmd("sh /root/inicio.sh")
end)
EOF
# os dots mandam, se existirem
cp $H/src/dotfiles-arch/home/.config/hypr/hyprland.lua $R/root/.config/hypr/hyprland.lua 2>/dev/null

echo hypr > /sys/power/wake_lock
for b in /sys/class/leds/lcd-backlight/brightness /sys/class/backlight/*/brightness; do
	[ -r $b ] && B=$b && V=$(cat $b) && break
done
input keyevent KEYCODE_WAKEUP
sleep 3


for s in zygote vendor.hwcomposer surfaceflinger; do setprop ctl.stop $s; sleep 2; done
# O painel so acende quando o brilho MUDA: alterna entre dois valores no comeco.
[ "${V:-0}" -ge 40 ] || V=150
(for i in 1 2 3 4 5 6 7 8; do sleep 2; echo $((V - 10)) > $B; sleep 1; echo $V > $B; done) &

# udev dentro do chroot: sem ele o libinput nao aceita o toque nem os botoes.
chroot $R /usr/bin/env -i PATH=/usr/bin SYSTEMD_IN_CHROOT=0 /bin/sh -c \
	'/usr/lib/systemd/systemd-udevd --daemon; sleep 1; udevadm trigger --action=add --subsystem-match=input --subsystem-match=net --subsystem-match=rfkill; udevadm settle -t 10'

# Rede: as regras do Android terminam em "unreachable"; consulta a tabela principal antes.
ip rule add pref 9000 lookup main
ip -6 rule add pref 9000 lookup main
ip addr flush dev wlan0
ip link set wlan0 down
ip link set wlan0 up || { echo 1 > /dev/wmtWifi; sleep 2; ip link set wlan0 up; }
echo "wlan0: $(ip -br link show wlan0)"
chroot $R /usr/bin/env -i PATH=/usr/bin /bin/sh -c \
	'mkdir -p /run/dbus; dbus-uuidgen --ensure=/etc/machine-id; dbus-daemon --system --fork; wpa_supplicant -u -B -f /root/wpa.log; NetworkManager; sleep 3; nmcli -t device status'

# Som direto no chip (ALSA): o audio do Android para e devolve no fim.
SVC=$(getprop | sed -n 's/^\[init\.svc\.\([^]]*audio[^]]*\)\]: \[running\]$/\1/p')
for x in $SVC; do setprop ctl.stop $x; done
sleep 2
som() { chroot $R /usr/bin/env -i PATH=/usr/bin /usr/bin/amixer -c0 -q cset name="$1" "$2" || echo "som: falhou $1"; }
som 'ADDA_DL_CH1 DL1_CH1' 1
som 'ADDA_DL_CH2 DL1_CH2' 1
som 'DAC In Mux' 'Normal Path'
som 'LOL Mux' 'Playback'
som 'Ext_Speaker_Amp Switch' 1
som 'FSAMP Scene' MUSIC
som 'FSAMP Switch' On

chroot $R /usr/bin/env -i /bin/sh -c \
	'. /etc/profile.d/hypr-session.sh; export LANG=C.UTF-8 HOME=/root PATH=/root/.local/bin:/usr/bin LD_PRELOAD=/usr/lib/libreserva.so; cd /root; exec /usr/bin/Hyprland --i-am-really-stupid' > $LOG 2>&1
echo "saida do Hyprland: $?"
# Se a volta para o Android travar, reinicia o celular.
(sleep 200; sync; reboot) &
SEGURO=$!
pkill -KILL -x Hyprland
pkill -x systemd-udevd
pkill -f bin/gestos3
# desfaz a economia da tela apagada, caso tenha ficado ligada
for c in 4 5 6 7; do echo 1 > /sys/devices/system/cpu/cpu$c/online; done 2>/dev/null
for f in $R/tmp/gov-*; do [ -s "$f" ] && cat "$f" > /sys/devices/system/cpu/cpufreq/${f##*/gov-}/scaling_governor; done 2>/dev/null
pkill -x pulseaudio
som 'FSAMP Switch' Off
som 'Ext_Speaker_Amp Switch' 0
som 'LOL Mux' 'Open'
for x in $SVC; do setprop ctl.start $x; done
pkill -x NetworkManager
pkill -x wpa_supplicant
pkill -x dbus-daemon
ip addr flush dev wlan0
ip link set wlan0 down
while ip rule del pref 9000 2>/dev/null; do :; done
while ip -6 rule del pref 9000 2>/dev/null; do :; done
while ip rule del pref 9500 2>/dev/null; do :; done
stat -c '%a %u:%g %n' /dev/input/* > $T/input.depois
if cmp -s $T/input.antes $T/input.depois; then
	echo "entrada: permissoes intactas"
else
	echo "entrada: permissoes mudaram, repondo"
	while read m o n; do chown $o $n; chmod $m $n; done < $T/input.antes
fi

# pedido do menu de energia
case $(cat $R/tmp/lornowo-fim 2>/dev/null) in
	reiniciar) sync; reboot;;
	desligar) sync; reboot -p;;
esac

for s in vendor.hwcomposer surfaceflinger zygote; do setprop ctl.start $s; sleep 2; done
setprop ctl.restart netd
setprop ctl.restart wificond
sleep 40
ok=1
for s in vendor.hwcomposer surfaceflinger zygote; do
	e=$(getprop init.svc.$s); echo "$s $e"
	[ "$e" = running ] || ok=0
done
[ $ok = 1 ] || { sync; reboot; }
kill $SEGURO
echo hypr > /sys/power/wake_unlock
echo fim
