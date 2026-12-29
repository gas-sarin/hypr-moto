#!/system/bin/sh
cd "${0%/*}" || exit 1
P=/system/lib64:/vendor/lib64/egl:/vendor/lib64/hw:/vendor/lib64:/odm/lib64:/system/lib64:/system_ext/lib64:/apex/com.android.runtime/lib64/bionic:/apex/com.android.runtime/lib64
for d in /apex/com.android.*/lib64; do P="$P:$d"; done
export HYBRIS_LD_LIBRARY_PATH="$P" HYBRIS_LINKER_DIR="$PWD/linker" HYBRIS_ANDROID_SDK_VERSION=29
export GLIBC_TUNABLES=glibc.pthread.rseq=0
exec ./ld-linux-aarch64.so.1 --library-path "$PWD/lib" ./${BIN:-gputest}
