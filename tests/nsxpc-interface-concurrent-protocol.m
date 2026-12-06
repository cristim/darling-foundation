// Creating NSXPCInterface objects for one protocol from several threads at once must not crash, and all of them share
// one proxy class: the class is created once (before the fix two threads could both try to register it and the loser
// called objc_registerClassPair(NULL)). Many fresh protocols, each used by 8 threads released together. MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>

#define PROTOCOLS 300
#define THREADS 8

static atomic_int ready;
static atomic_int go;
static Protocol *current;
static Class seen[THREADS];

static void *worker(void *arg) {
    long t = (long)arg;
    atomic_fetch_add(&ready, 1);
    while (!atomic_load(&go)) { }
    @autoreleasepool {
        NSXPCInterface *i = [NSXPCInterface interfaceWithProtocol:current];
        seen[t] = [i performSelector:@selector(_distantObjectClass)];
    }
    return NULL;
}

int main(void) {
    @autoreleasepool {
        for (int i = 0; i < PROTOCOLS; i++) {
            char name[64];
            snprintf(name, sizeof name, "B13RaceProtocol%d", i);
            Protocol *p = objc_allocateProtocol(name);
            if (p == NULL) { fprintf(stderr, "FAIL: protocol %s could not be allocated\n", name); return 1; }
            protocol_addMethodDescription(p, sel_registerName("ping"), "v@:", YES, YES);
            objc_registerProtocol(p);
            current = p;
            atomic_store(&ready, 0);
            atomic_store(&go, 0);
            pthread_t th[THREADS];
            for (long t = 0; t < THREADS; t++) { seen[t] = Nil; pthread_create(&th[t], NULL, worker, (void *)t); }
            while (atomic_load(&ready) < THREADS) { }
            atomic_store(&go, 1);
            for (int t = 0; t < THREADS; t++) pthread_join(th[t], NULL);
            for (int t = 0; t < THREADS; t++) {
                if (seen[t] == Nil || seen[t] != seen[0]) {
                    fprintf(stderr, "FAIL: protocol %d: interfaces do not share one proxy class (%p vs %p)\n", i, (void *)seen[t], (void *)seen[0]);
                    return 1;
                }
            }
        }
    }
    fprintf(stderr, "PASSED\n");
    return 0;
}
