// A class that forwards unknown messages with -forwardInvocation: keeps doing so once an object of it is observed
// (its class becomes an NSKVONotifying_ subclass): the invocation reaches the original -forwardInvocation:. MRC.
#import <Foundation/Foundation.h>
#include <stdio.h>

@interface Fwd : NSObject { int _v; SEL _seen; }
@property int v;
@property SEL seen;
- (void)notImplemented;
@end
@implementation Fwd
@synthesize v = _v, seen = _seen;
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
        [f addObserver:o forKeyPath:@"v" options:0 context:NULL];
        [(id)f notImplemented];
        int ok = f.seen == @selector(notImplemented);
        fprintf(stderr, "%s: the original -forwardInvocation: receives the invocation of an observed object\n", ok ? "PASS" : "FAIL");
        [f removeObserver:o forKeyPath:@"v"];
        [f release]; [o release];
        return ok ? 0 : 1;
    }
}
