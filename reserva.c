/* libreserva.so, usada com LD_PRELOAD nos programas da sessao.
 * Compilar: aarch64-linux-gnu-gcc -shared -fPIC -O2 -Wl,-z,max-page-size=65536 reserva.c -o libreserva.so
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <string.h>

/* 1. Reserva, no inicio da memoria por thread, os espacos que a bionic e os drivers do
 *    Android usam em posicao fixa (tp+16 a tp+144). */
__thread void *bionic_slots_reserva[16] __attribute__((tls_model("initial-exec"), used));

/* 2. O Qt feito para OpenGL de computador pede EGL_OPENGL_BIT, que o driver do Android nao
 *    tem. A unica excecao no Qt (qeglconvenience.cpp) e o fabricante conter "NVIDIA": ai ele
 *    usa OpenGL ES em tudo. Responde assim apenas em programas com Qt carregado. */
const char *eglQueryString(void *dpy, int name)
{
    static const char *(*real)(void *, int);
    if (!real) {
        void *egl = dlopen("libEGL.so.1", RTLD_LAZY);
        if (egl) real = (const char *(*)(void *, int))dlsym(egl, "eglQueryString");
        if (!real) return 0;
    }
    const char *s = real(dpy, name);
    if (name == 0x3053 /* EGL_VENDOR */ && s && !strcmp(s, "Android") && dlsym(RTLD_DEFAULT, "qVersion"))
        return "Android (OpenGL ES: NVIDIA rule for Qt)";
    return s;
}
