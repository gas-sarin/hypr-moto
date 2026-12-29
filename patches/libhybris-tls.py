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
      '        *btls = calloc(1, 0x8000);\n')
s = open('q/linker_tls.cpp').read()
a = s.index('static void unregister_tls_module'); b = s.index('\n}', a)
open('q/linker_tls.cpp', 'w').write(s[:a] + s[a:b].replace('CHECK(mod.static_offset == SIZE_MAX);', '') + s[b:])
