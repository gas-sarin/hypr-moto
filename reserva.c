/* Reserva, no inicio da memoria por thread, os espacos que a bionic e os drivers do
 * Android usam em posicao fixa (tp+16 a tp+144). Usar com LD_PRELOAD. */
__thread void *bionic_slots_reserva[16] __attribute__((tls_model("initial-exec"), used));
