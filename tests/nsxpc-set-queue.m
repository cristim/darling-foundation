// QUIRK test (inference tier) for -[NSXPCConnection _setQueue:] (see the QUIRK note in src/NSXPCConnection.m): after the
// call, the connection's replies run on the given queue; a NULL queue is ignored and the connection keeps working.
#import <Foundation/Foundation.h>
#include <stdio.h>

@protocol B13Svc
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@interface B13Impl : NSObject <B13Svc, NSXPCListenerDelegate> @end
@implementation B13Impl
- (void)echo:(int)v reply:(void (^)(int))reply { reply(v); }
- (BOOL)listener:(NSXPCListener *)l shouldAcceptNewConnection:(NSXPCConnection *)c {
    c.exportedInterface = [NSXPCInterface interfaceWithProtocol:@protocol(B13Svc)];
    c.exportedObject = self; [c resume]; return YES; }
@end

@interface NSXPCConnection (B13SetQueue)
- (void)_setQueue:(dispatch_queue_t)queue;
@end

static int roundTrip(NSXPCConnection *c, int v, const void *queueKey, BOOL *onQueue) {
    __block int got = -1;
    __block BOOL on = NO;
    dispatch_semaphore_t s = dispatch_semaphore_create(0);
    id<B13Svc> proxy = [c remoteObjectProxyWithErrorHandler:^(NSError *e) { dispatch_semaphore_signal(s); }];
    [proxy echo:v reply:^(int r) { got = r; on = queueKey && dispatch_get_specific(queueKey) != NULL; dispatch_semaphore_signal(s); }];
    dispatch_semaphore_wait(s, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC));
    if (onQueue) *onQueue = on;
    return got;
}

int main(void) {
    @autoreleasepool {
        static char key;
        B13Impl *impl = [B13Impl new];
        NSXPCListener *l = [NSXPCListener anonymousListener];
        l.delegate = impl; [l resume];
        NSXPCConnection *c = [[NSXPCConnection alloc] initWithListenerEndpoint:l.endpoint];
        c.remoteObjectInterface = [NSXPCInterface interfaceWithProtocol:@protocol(B13Svc)];

        if (![c respondsToSelector:@selector(_setQueue:)]) { printf("FAIL _setQueue: missing\n"); return 1; }
        [c _setQueue:NULL];                                    // ignored
        dispatch_queue_t q = dispatch_queue_create("b13.xpc.set-queue", DISPATCH_QUEUE_SERIAL);
        dispatch_queue_set_specific(q, &key, &key, NULL);
        [c _setQueue:q];
        [c resume];

        BOOL onQueue = NO;
        int r = roundTrip(c, 42, &key, &onQueue);
        int ok = r == 42 && onQueue;
        printf("%s reply arrives on the queue given to _setQueue: (value %d, on queue %d)\n", ok ? "PASS" : "FAIL", r, onQueue);
        [c invalidate];
        return ok ? 0 : 1;
    }
}
