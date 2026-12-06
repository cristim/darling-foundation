// Creating NSXPCInterface objects for one protocol from several threads at once must not crash: the proxy class that
// is shared by the interfaces of a protocol is created once (before the fix two threads could both try to register it
// and the loser called objc_registerClassPair(NULL)). Many fresh protocols, each used by several threads released
// together. MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdatomic.h>
#include <stdio.h>

#define PROTOCOLS 300
#define THREADS 8

static atomic_int ready;
static atomic_int go;

int main(void) {
    @autoreleasepool {
        Protocol *protocolList[PROTOCOLS];
        for (int i = 0; i < PROTOCOLS; i++) {
            char name[64];
            snprintf(name, sizeof name, "B13RaceProtocol%d", i);
            Protocol *p = objc_allocateProtocol(name);
            protocol_addMethodDescription(p, sel_registerName("ping"), "v@:", YES, YES);
            objc_registerProtocol(p);
            protocolList[i] = p;
        }
        dispatch_queue_t q = dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0);
        for (int i = 0; i < PROTOCOLS; i++) {
            atomic_store(&ready, 0);
            atomic_store(&go, 0);
            Protocol *proto = protocolList[i];
            dispatch_group_t g = dispatch_group_create();
            for (int t = 0; t < THREADS; t++) {
                dispatch_group_async(g, q, ^{
                    atomic_fetch_add(&ready, 1);
                    while (!atomic_load(&go)) { }
                    @autoreleasepool { (void)[NSXPCInterface interfaceWithProtocol:proto]; }
                });
            }
            while (atomic_load(&ready) < THREADS) { }
            atomic_store(&go, 1);
            dispatch_group_wait(g, DISPATCH_TIME_FOREVER);
            dispatch_release(g);
            char cname[96];
            snprintf(cname, sizeof cname, "__NSXPCInterfaceProxy_B13RaceProtocol%d", i);
            if (NSClassFromString([NSString stringWithUTF8String:cname]) == nil) {
                fprintf(stderr, "FAIL: proxy class for protocol %d was not created\n", i);
                return 1;
            }
        }
    }
    fprintf(stderr, "PASSED\n");
    return 0;
}
