// CFLAGS: -framework Foundation -framework AppKit
// An application with a window, started with NSTask and nothing set, comes up.
#import <AppKit/AppKit.h>
#include <unistd.h>
int main(int argc, char **argv)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        if (argc > 1) {
            alarm(20);
            [NSApplication sharedApplication];
            [NSApp finishLaunching];
            printf("child: launched\n");
            NSWindow *w = [[NSWindow alloc] initWithContentRect:NSMakeRect(100, 100, 300, 200) styleMask:NSWindowStyleMaskTitled
                                                        backing:NSBackingStoreBuffered defer:NO];
            [w makeKeyAndOrderFront:nil];
            printf("child: window %d\n", [w isVisible]);
            return [w isVisible] ? 0 : 1;
        }
        NSTask *t = [NSTask launchedTaskWithLaunchPath:[[NSBundle mainBundle] executablePath] arguments:[NSArray arrayWithObject:@"child"]];
        [t waitUntilExit];
        printf("%s status %d\n", [t terminationStatus] == 0 ? "PASS" : "FAIL", [t terminationStatus]);
        return [t terminationStatus] != 0;
    }
}
