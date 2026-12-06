// Diagnostic: where does +[NSURLSession sessionWithConfiguration:] fault? A SIGSEGV handler prints the faulting address,
// pc, lr and a frame-pointer walk, each resolved with dladdr (public API). Program code only, no hooks. MRC.
#define _XOPEN_SOURCE 600
#define _DARWIN_C_SOURCE
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <ucontext.h>
#include <unistd.h>

static void nameImage(const char *tag, uintptr_t addr);
static void show(const char *tag, void *addr) {
    Dl_info i;
    if (dladdr(addr, &i) && i.dli_fname)
        fprintf(stderr, "%s %p %s+0x%lx (%s)\n", tag, addr, i.dli_sname ? i.dli_sname : "?", (unsigned long)((char *)addr - (char *)(i.dli_saddr ? i.dli_saddr : i.dli_fbase)), i.dli_fname);
    else
        fprintf(stderr, "%s %p (no image)\n", tag, addr);
}

static void handler(int sig, siginfo_t *si, void *ucv) {
    ucontext_t *uc = (ucontext_t *)ucv;
    fprintf(stderr, "SIGSEGV addr=%p\n", si->si_addr);
    show("pc", (void *)uc->uc_mcontext->__ss.__pc);
    show("lr", (void *)uc->uc_mcontext->__ss.__lr);
    void **fp = (void **)uc->uc_mcontext->__ss.__fp;
    for (int n = 0; n < 12 && fp; n++) {
        void *ret = fp[1];
        show("frame", ret);
        void **next = (void **)fp[0];
        if (next <= fp) break;
        fp = next;
    }
    nameImage("pc", uc->uc_mcontext->__ss.__pc);
    // public libc++abi interface names (LLVM libc++abi sources): which export starts nearest below pc / the caller frame
    static const char *const names[] = { "_Znwm", "_Znam", "_ZdlPv", "_ZdaPv", "_ZdlPvm", "_ZdaPvm", "_ZnwmSt11align_val_t", "_ZdlPvSt11align_val_t",
        "_ZdlPvmSt11align_val_t", "_ZnwmRKSt9nothrow_t", "_ZdlPvRKSt9nothrow_t", "__cxa_guard_acquire", "__cxa_guard_release", "__cxa_guard_abort",
        "__cxa_throw", "__cxa_allocate_exception", "__cxa_free_exception", "__cxa_begin_catch", "__cxa_end_catch", "__cxa_rethrow",
        "__cxa_get_globals", "__cxa_get_globals_fast", "__cxa_current_exception_type", "__cxa_pure_virtual", "__cxa_atexit", "__cxa_finalize",
        "__dynamic_cast", "__gxx_personality_v0", "_ZSt9terminatev", "_ZSt13set_terminatePFvvE", "_ZSt14get_terminatev", "_ZSt15get_new_handlerv",
        "_ZSt15set_new_handlerPFvvE", "__cxa_demangle", "__cxa_vec_new", "__cxa_vec_delete", "__cxa_call_unexpected", "__cxa_bad_cast", NULL };
    static const uintptr_t targets[2] = { 0, 0 };
    (void)targets;
    uintptr_t pcv = uc->uc_mcontext->__ss.__pc;
    uintptr_t lrv = uc->uc_mcontext->__ss.__lr;
    for (int k = 0; k < 2; k++) {
        uintptr_t t = k ? lrv : pcv;
        const char *bn = NULL; uintptr_t ba = 0;
        for (int i = 0; names[i]; i++) {
            uintptr_t a = (uintptr_t)dlsym(RTLD_DEFAULT, names[i]);
            if (a && a <= t && a > ba) { ba = a; bn = names[i]; }
        }
        fprintf(stderr, "%s %p: nearest exported libc++abi name at or below: %s %p (+0x%lx)\n", k ? "lr" : "pc", (void *)t, bn ? bn : "(none)", (void *)ba, (unsigned long)(t - ba));
    }
    nameImage("frame2", 0x180654a60);
    _exit(139);
}

// The loaded image that starts last at or below addr (public dyld API), for addresses dladdr cannot name.
static void nameImage(const char *tag, uintptr_t addr) {
    const char *best = NULL;
    uintptr_t bestBase = 0;
    for (uint32_t i = 0; i < _dyld_image_count(); i++) {
        uintptr_t base = (uintptr_t)_dyld_get_image_header(i);
        if (base <= addr && base > bestBase) { bestBase = base; best = _dyld_get_image_name(i); }
    }
    fprintf(stderr, "%s %p is after the header of %s at %p (+0x%lx)\n", tag, (void *)addr, best ? best : "(none)", (void *)bestBase, (unsigned long)(addr - bestBase));
}

int main(void) {
    struct sigaction sa;
    memset(&sa, 0, sizeof sa);
    sa.sa_sigaction = handler;
    sa.sa_flags = SA_SIGINFO;
    sigaction(SIGSEGV, &sa, NULL);
    @autoreleasepool {
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration defaultSessionConfiguration];
        NSOperationQueue *q = [[NSOperationQueue alloc] init];
        fprintf(stderr, "variant A: explicit delegate queue %p\n", q);
        NSURLSession *s = [NSURLSession sessionWithConfiguration:c delegate:nil delegateQueue:q];
        fprintf(stderr, "A ok %p\n", s);
        fprintf(stderr, "variant B: nil delegate queue\n");
        s = [NSURLSession sessionWithConfiguration:c];
        fprintf(stderr, "B ok %p\n", s);
    }
    fprintf(stderr, "PASSED\n");
    return 0;
}
