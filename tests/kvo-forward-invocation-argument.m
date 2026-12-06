// An object whose class forwards unknown messages with -forwardInvocation: keeps doing so once it is observed through a
// property whose setter type KVO cannot wrap with a typed implementation (a struct other than the common geometry
// ones): the observing subclass then installs its own -forwardInvocation:, which must hand the invocation to the
// original. MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdio.h>

typedef struct { int a, b, c; } B13Triple;

@interface Fwd : NSObject { B13Triple _t; SEL _seen; }
@property B13Triple t;
@property SEL seen;
- (void)notImplemented;
@end
@implementation Fwd
@synthesize t = _t, seen = _seen;
- (NSMethodSignature *)methodSignatureForSelector:(SEL)s {
    if (s == @selector(notImplemented)) return [NSMethodSignature signatureWithObjCTypes:"v@:"];
    return [super methodSignatureForSelector:s];
}
- (void)forwardInvocation:(NSInvocation *)inv { _seen = [inv selector]; }
@end

@interface Obs : NSObject @end
@implementation Obs
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)ctx { }
@end

int main(void) {
    @autoreleasepool {
        Fwd *f = [[Fwd alloc] init];
        Obs *o = [[Obs alloc] init];
        IMP original = class_getMethodImplementation([Fwd class], @selector(forwardInvocation:));
        [f addObserver:o forKeyPath:@"t" options:0 context:NULL];
        IMP observed = class_getMethodImplementation(object_getClass(f), @selector(forwardInvocation:));
        fprintf(stderr, "%s: the observing subclass has its own -forwardInvocation:\n", observed != original ? "PASS" : "FAIL (test setup does not reach the KVO path)");
        [(id)f notImplemented];
        int ok = f.seen == @selector(notImplemented);
        fprintf(stderr, "%s: the original -forwardInvocation: receives the invocation of an observed object\n", ok ? "PASS" : "FAIL");
        [f removeObserver:o forKeyPath:@"t"];
        [f release]; [o release];
        return ok && observed != original ? 0 : 1;
    }
}
