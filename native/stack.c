/*
 * Linked into every executable of the AmigaOS-hosted toolchain.
 *
 * The gcc driver starts cc1, as, ld, ... through libnix's execv(), i.e.
 * SystemTagList(), so every stage runs as a new process with the default
 * stack (4 KB unless the user raised it).  cc1 recurses deeply and needs far
 * more than that.  Referencing __stkinit pulls in libnix's swapstack module,
 * which moves the program onto a stack of __stack bytes before main() runs
 * whenever the one it was started with is smaller.
 */
#ifndef NATIVE_STACK
#define NATIVE_STACK (2UL * 1024 * 1024)
#endif

extern void __stkinit(void);
void *__stkinit_ref = __stkinit;
unsigned long __stack = NATIVE_STACK;
