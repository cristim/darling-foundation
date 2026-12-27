// CFLAGS: -framework Foundation -framework AppKit
// Where an application that shows a window crashes.
#import <AppKit/AppKit.h>
#include <dlfcn.h>
#include <signal.h>
#include <string.h>
#include <sys/ucontext.h>
#include <unistd.h>
static void show(const char *what, void *address)
{
    Dl_info info;
    if (dladdr(address, &info) && info.dli_fname != NULL)
        printf("%s %p %s %s + %ld\n", what, address, strrchr(info.dli_fname, '/') + 1,
               info.dli_sname ? info.dli_sname : "?", (long)((char *)address - (char *)info.dli_saddr));
    else
        printf("%s %p\n", what, address);
}
static void crashed(int sig, siginfo_t *info, void *context)
{
    printf("signal %d code %d address %p\n", sig, info->si_code, info->si_addr);
#if __arm64__
    _STRUCT_ARM_THREAD_STATE64 *ss = &((ucontext_t *)context)->uc_mcontext->__ss;
    show("pc", (void *)ss->__pc);
    show("lr", (void *)ss->__lr);
    for (int i = 0; i < 29; i++)
        printf("x%d %llx%s", i, (unsigned long long)ss->__x[i], i % 4 == 3 ? "\n" : "  ");
    printf("\n");
    unsigned int *code = (unsigned int *)ss->__pc;
    for (int i = -4; i < 3; i++)
        printf("code %+d %08x\n", i, code[i]);
    void **fp = (void **)ss->__fp;
    for (int i = 0; i < 40 && fp != NULL && ((uintptr_t)fp & 7) == 0; i++) {
        show("frame", fp[1]);
        if ((void **)fp[0] <= fp)
            break;
        fp = (void **)fp[0];
    }
#endif
    _exit(3);
}
int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    struct sigaction action = {0};
    action.sa_sigaction = crashed;
    action.sa_flags = SA_SIGINFO;
    sigaction(SIGSEGV, &action, NULL);
    sigaction(SIGBUS, &action, NULL);
    @autoreleasepool {
        alarm(30);
        [NSApplication sharedApplication];
        [NSApp finishLaunching];
        NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 300, 200) styleMask:NSWindowStyleMaskTitled
                                                    backing:NSBackingStoreBuffered defer:NO];
        printf("made\n");
        [w orderFront:nil];
        printf("in front\n");
        [w makeKeyWindow];
        printf("key\nPASS\n");
    }
    return 0;
}
