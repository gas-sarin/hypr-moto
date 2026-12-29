#!/system/bin/sh
# Para a interface, pinta a tela direto pelo DRM e devolve o Android.
D=/data/local/tmp/gputest
echo $$ > /sys/fs/cgroup/cgroup.procs
echo kms > /sys/power/wake_lock
input keyevent KEYCODE_WAKEUP; sleep 3
for b in /sys/class/leds/lcd-backlight/brightness /sys/class/backlight/*/brightness; do [ -r $b ] && B=$b && V=$(cat $b) && break; done
echo "luz: $B=$V"
for s in zygote vendor.hwcomposer surfaceflinger; do setprop ctl.stop $s; sleep 2; done
[ -n "$B" ] && echo ${V:-500} > $B
BIN=kmstest timeout 40 sh $D/rodar.sh
echo "saida: $?"
for s in vendor.hwcomposer surfaceflinger zygote; do setprop ctl.start $s; sleep 2; done
setprop ctl.restart netd; setprop ctl.restart wificond; sleep 40
for s in vendor.hwcomposer surfaceflinger zygote; do
  e=$(getprop init.svc.$s); echo "$s $e"; [ "$e" = running ] || { sync; reboot; }
done
echo kms > /sys/power/wake_unlock
