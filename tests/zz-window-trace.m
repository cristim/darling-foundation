// CFLAGS: -framework Foundation -framework AppKit
// Where an application that shows a window crashes.
#import <AppKit/AppKit.h>
#include <execinfo.h>
#include <signal.h>
#include <unistd.h>
static void crashed(int sig, siginfo_t *info, void *context)
{
    void *frames[64];
    int n = backtrace(frames, 64);
    printf("signal %d code %d address %p\n", sig, info->si_code, info->si_addr);
    backtrace_symbols_fd(frames, n, 1);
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
