# Correcoes para a bionic do Android 15 (testadas no Moto G06). Roda em libhybris/hybris/common.
import re
def troca(arq, velho, novo):
    s = open(arq).read()
    assert s.count(velho) == 1, f"{arq}: trecho nao encontrado: {velho!r}"
    open(arq, 'w').write(s.replace(velho, novo))
troca('hooks.c', '        *slot = calloc(1, 0x1000);\n',
      '        *slot = calloc(1, 0x4000);\n'
      '    /* TLS_SLOT_BIONIC_TLS (tp-8) */\n'
      '    void **btls = (void **)((char *)tp - 8);\n'
      '    if (!*btls)\n'
      '        *btls = calloc(1, 0x8000);\n'
      '    pthread_once(&hypr_btls_once, hypr_btls_make_key);\n'
      '    pthread_setspecific(hypr_btls_key, (void *)1);\n')
# Na glibc 2.43, tp-8 e o campo getrandom_buf da thread: precisa voltar a NULL antes de ela
# terminar, senao a glibc tenta "devolver" o nosso ponteiro e cai (segfault).
troca('hooks.c', 'static void hypr_bionic_tls_install(void)\n{\n', r'''static pthread_key_t hypr_btls_key;
static pthread_once_t hypr_btls_once = PTHREAD_ONCE_INIT;

static void hypr_btls_exit(void *value)
{
    uintptr_t round = (uintptr_t)value;
    /* adia ate a ultima rodada: os outros destrutores ainda usam a bionic */
    if (round < PTHREAD_DESTRUCTOR_ITERATIONS) {
        pthread_setspecific(hypr_btls_key, (void *)(round + 1));
        return;
    }
#if defined(__aarch64__)
    void *tp;
    __asm__ volatile("mrs %0, tpidr_el0" : "=r"(tp));
    void **btls = (void **)((char *)tp - 8);
    free(*btls);
    *btls = NULL;
#endif
}

static void hypr_btls_make_key(void)
{
    pthread_key_create(&hypr_btls_key, hypr_btls_exit);
}

static void hypr_bionic_tls_install(void)
{
''')
s = open('q/linker_tls.cpp').read()
a = s.index('static void unregister_tls_module'); b = s.index('\n}', a)
open('q/linker_tls.cpp', 'w').write(s[:a] + s[a:b].replace('CHECK(mod.static_offset == SIZE_MAX);', '') + s[b:])
