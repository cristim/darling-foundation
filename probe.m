// -performSelector:onThread:withObject:waitUntilDone: towards a thread that cannot run it. Public API only.
// One case per process: probe <case>. Prints booleans, no system texts.
#import <Foundation/Foundation.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

static const char *name;
static NSThread *target, *ranOn;
static volatile BOOL left, released;

static void hung(int sig) {
    printf("%s: hung\n", name);
    _exit(2);
}

@interface Probe : NSObject
@end
@implementation Probe
- (void) ping: (id) arg {
    ranOn = [NSThread currentThread];
}
- (void) leaveAfter: (NSNumber *) seconds {
    [NSThread sleepForTimeInterval: [seconds doubleValue]];
    left = YES;
}
- (void) serve: (id) arg {
    [[NSRunLoop currentRunLoop] addPort: [NSPort port] forMode: NSDefaultRunLoopMode];
    [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 1]];
}
@end

@interface Counted : Probe
@end
@implementation Counted
- (void) dealloc {
    released = YES;
    [super dealloc];
}
@end

static const char *where(void) {
    if (ranOn == nil) return "nowhere";
    if (ranOn == [NSThread mainThread]) return "main";
    return ranOn == target ? "target" : "other";
}

static void perform(Probe *probe, NSThread *thread, BOOL wait, BOOL modes) {
    @try {
        if (modes)
            [probe performSelector: @selector(ping:) onThread: thread withObject: nil waitUntilDone: wait
                             modes: [NSArray arrayWithObject: NSDefaultRunLoopMode]];
        else
            [probe performSelector: @selector(ping:) onThread: thread withObject: nil waitUntilDone: wait];
        printf("%s: returned, ran %s\n", name, where());
    } @catch (NSException *e) {
        printf("%s: raised, destinationInvalid %s, invalidArgument %s, ran %s\n", name,
               [[e name] isEqualToString: NSDestinationInvalidException] ? "equal" : "not equal",
               [[e name] isEqualToString: NSInvalidArgumentException] ? "equal" : "not equal", where());
    }
}

int main(int argc, char **argv) {
    @autoreleasepool {
        setvbuf(stdout, NULL, _IONBF, 0);
        name = argc > 1 ? argv[1] : "none";
        signal(SIGALRM, hung);
        alarm(10);

        Probe *probe = [Probe new];
        BOOL wait = strstr(name, "nowait") == NULL, modes = strstr(name, "modes") != NULL;

        if (strcmp(name, "finished-retain") == 0) {
            // Is the receiver of a perform that cannot run given back?
            @autoreleasepool {
                target = [[NSThread alloc] initWithTarget: probe selector: @selector(leaveAfter:) object: @0];
                [target start];
                while (![target isFinished])
                    usleep(1000);
                usleep(300000);
                Counted *counted = [Counted new];
                perform(counted, target, NO, NO);
                [counted release];
            }
            usleep(500000);
            printf("%s: receiver released %s\n", name, released ? "yes" : "no");
            @autoreleasepool {
                [target release];
            }
            usleep(500000);
            printf("%s: receiver released after the thread object %s\n", name, released ? "yes" : "no");
            target = nil;
        } else if (strncmp(name, "finished", 8) == 0) {
            target = [[NSThread alloc] initWithTarget: probe selector: @selector(leaveAfter:) object: @0];
            [target start];
            while (![target isFinished])
                usleep(1000);
            usleep(300000);
            perform(probe, target, wait, modes);
        } else if (strncmp(name, "unstarted", 9) == 0) {
            target = [[NSThread alloc] initWithTarget: probe selector: @selector(serve:) object: nil];
            perform(probe, target, wait, modes);
            // Where does a queued perform go: to the main run loop, or to the thread once it starts?
            [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.5]];
            printf("%s: after the main run loop ran %s\n", name, where());
            [target start];
            while (![target isFinished])
                usleep(1000);
            printf("%s: after the thread ran %s\n", name, where());
        } else if (strncmp(name, "leaving", 7) == 0) {
            // The target ends during the wait and never runs its run loop.
            target = [[NSThread alloc] initWithTarget: probe selector: @selector(leaveAfter:) object: @1];
            [target start];
            perform(probe, target, wait, modes);
            BOOL afterMethod = left, finished = [target isFinished];
            printf("%s: back after the thread's method returned %s, thread finished %s\n", name,
                   afterMethod ? "yes" : "no", finished ? "yes" : "no");
        } else if (strncmp(name, "current", 7) == 0) {
            target = [NSThread currentThread];
            perform(probe, target, wait, modes);
            [[NSRunLoop currentRunLoop] runUntilDate: [NSDate dateWithTimeIntervalSinceNow: 0.5]];
            printf("%s: after the run loop ran %s\n", name, where());
        }
        printf("%s: end\n", name);
    }
    return 0;
}

// clang -w -fno-objc-arc -framework Foundation probe.m -o probe > build.log 2>&1 || echo compile failed
// for c in finished finished-modes finished-nowait finished-retain unstarted unstarted-modes unstarted-nowait \
//          leaving leaving-modes current current-nowait; do ./probe $c; echo "$c rc=$?"; done
