// Creating NSXPCInterface objects for one protocol from several threads at once must not crash, and all of them share
// one proxy class: the class is created once (before the fix two threads could both try to register it and the loser
// called objc_registerClassPair(NULL)). 64 protocols, each used by 8 threads released together. MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>

#define PROTOCOLS 64
#define THREADS 8

@protocol B13RaceProtocol0
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol1
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol2
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol3
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol4
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol5
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol6
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol7
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol8
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol9
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol10
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol11
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol12
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol13
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol14
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol15
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol16
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol17
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol18
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol19
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol20
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol21
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol22
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol23
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol24
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol25
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol26
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol27
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol28
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol29
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol30
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol31
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol32
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol33
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol34
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol35
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol36
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol37
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol38
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol39
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol40
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol41
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol42
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol43
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol44
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol45
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol46
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol47
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol48
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol49
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol50
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol51
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol52
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol53
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol54
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol55
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol56
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol57
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol58
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol59
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol60
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol61
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol62
- (void)echo:(int)v reply:(void (^)(int))reply;
@end
@protocol B13RaceProtocol63
- (void)echo:(int)v reply:(void (^)(int))reply;
@end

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
        Protocol *list[PROTOCOLS] = { @protocol(B13RaceProtocol0), @protocol(B13RaceProtocol1), @protocol(B13RaceProtocol2), @protocol(B13RaceProtocol3), @protocol(B13RaceProtocol4), @protocol(B13RaceProtocol5), @protocol(B13RaceProtocol6), @protocol(B13RaceProtocol7), @protocol(B13RaceProtocol8), @protocol(B13RaceProtocol9), @protocol(B13RaceProtocol10), @protocol(B13RaceProtocol11), @protocol(B13RaceProtocol12), @protocol(B13RaceProtocol13), @protocol(B13RaceProtocol14), @protocol(B13RaceProtocol15), @protocol(B13RaceProtocol16), @protocol(B13RaceProtocol17), @protocol(B13RaceProtocol18), @protocol(B13RaceProtocol19), @protocol(B13RaceProtocol20), @protocol(B13RaceProtocol21), @protocol(B13RaceProtocol22), @protocol(B13RaceProtocol23), @protocol(B13RaceProtocol24), @protocol(B13RaceProtocol25), @protocol(B13RaceProtocol26), @protocol(B13RaceProtocol27), @protocol(B13RaceProtocol28), @protocol(B13RaceProtocol29), @protocol(B13RaceProtocol30), @protocol(B13RaceProtocol31), @protocol(B13RaceProtocol32), @protocol(B13RaceProtocol33), @protocol(B13RaceProtocol34), @protocol(B13RaceProtocol35), @protocol(B13RaceProtocol36), @protocol(B13RaceProtocol37), @protocol(B13RaceProtocol38), @protocol(B13RaceProtocol39), @protocol(B13RaceProtocol40), @protocol(B13RaceProtocol41), @protocol(B13RaceProtocol42), @protocol(B13RaceProtocol43), @protocol(B13RaceProtocol44), @protocol(B13RaceProtocol45), @protocol(B13RaceProtocol46), @protocol(B13RaceProtocol47), @protocol(B13RaceProtocol48), @protocol(B13RaceProtocol49), @protocol(B13RaceProtocol50), @protocol(B13RaceProtocol51), @protocol(B13RaceProtocol52), @protocol(B13RaceProtocol53), @protocol(B13RaceProtocol54), @protocol(B13RaceProtocol55), @protocol(B13RaceProtocol56), @protocol(B13RaceProtocol57), @protocol(B13RaceProtocol58), @protocol(B13RaceProtocol59), @protocol(B13RaceProtocol60), @protocol(B13RaceProtocol61), @protocol(B13RaceProtocol62), @protocol(B13RaceProtocol63) };
        for (int i = 0; i < PROTOCOLS; i++) {
            current = list[i];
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
