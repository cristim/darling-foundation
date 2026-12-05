// NSIntegralRectWithOptions, _NSErrorWithFilePathErrnoAndVariant and NSRequestConcreteImplementation.
#import <Foundation/Foundation.h>
#import <errno.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define R(x, y, w, h) NSMakeRect(x, y, w, h)
static BOOL near(CGFloat a, CGFloat b) { return fabs(a - b) < 1e-9; }
static BOOL EQR(NSRect a, NSRect b) { return near(a.origin.x, b.origin.x) && near(a.origin.y, b.origin.y) && near(a.size.width, b.size.width) && near(a.size.height, b.size.height); }

extern NSError *_NSErrorWithFilePathErrnoAndVariant(id path, int err, NSString *variant);
extern void NSRequestConcreteImplementation(id self, SEL _cmd, Class cls);

@interface Abstract : NSObject @end
@implementation Abstract - (void)run { NSRequestConcreteImplementation(self, _cmd, [Abstract class]); } @end

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSRect r = R(10.4, 20.6, 30.3, 40.2); // max x 40.7, max y 60.8
        CK(NSEqualRects(NSIntegralRectWithOptions(r, 0), r), "no options leave the rect alone");
        NSRect o = NSIntegralRectWithOptions(r, NSAlignAllEdgesOutward);
        CK(EQR(o, R(10, 20, 31, 41)), "all edges outward: %s", [NSStringFromRect(o) UTF8String]);
        NSRect i = NSIntegralRectWithOptions(r, NSAlignAllEdgesInward);
        CK(EQR(i, R(11, 21, 29, 39)), "all edges inward: %s", [NSStringFromRect(i) UTF8String]);
        NSRect n = NSIntegralRectWithOptions(r, NSAlignAllEdgesNearest);
        CK(EQR(n, R(10, 21, 31, 40)), "all edges nearest: %s", [NSStringFromRect(n) UTF8String]);
        NSRect part = NSIntegralRectWithOptions(r, NSAlignMinXInward);
        CK(EQR(part, R(11, 20.6, 29.7, 40.2)), "one edge only: %s", [NSStringFromRect(part) UTF8String]);
        // width options apply when one edge is given
        NSRect w = NSIntegralRectWithOptions(r, NSAlignMinXOutward | NSAlignWidthOutward);
        CK(EQR(w, R(10, 20.6, 31, 40.2)), "min edge plus width outward: %s", [NSStringFromRect(w) UTF8String]);
        NSRect w2 = NSIntegralRectWithOptions(r, NSAlignMaxXInward | NSAlignWidthInward);
        CK(EQR(w2, R(10, 20.6, 30, 40.2)), "max edge plus width inward: %s", [NSStringFromRect(w2) UTF8String]);
        NSRect w3 = NSIntegralRectWithOptions(r, NSAlignWidthNearest | NSAlignHeightNearest);
        CK(EQR(w3, R(10.4, 20.6, 30, 40)), "sizes only: %s", [NSStringFromRect(w3) UTF8String]);
        // both edges given: width option ignored
        NSRect both = NSIntegralRectWithOptions(r, NSAlignAllEdgesOutward | NSAlignWidthInward);
        CK(EQR(both, o), "width ignored when both edges are given");
        // ties
        NSRect t = NSIntegralRectWithOptions(R(0.5, 0.5, 1, 1), NSAlignMinXNearest | NSAlignMinYNearest);
        CK(t.origin.x == 1 && t.origin.y == 1, "ties round up: %s", [NSStringFromRect(t) UTF8String]);
        NSRect tf = NSIntegralRectWithOptions(R(0.5, 0.5, 1, 1), NSAlignMinXNearest | NSAlignMinYNearest | NSAlignRectFlipped);
        CK(tf.origin.x == 1 && tf.origin.y == 0, "flipped ties on y round down: %s", [NSStringFromRect(tf) UTF8String]);
        // collapse
        NSRect c = NSIntegralRectWithOptions(R(0.2, 0.2, 0.5, 0.5), NSAlignAllEdgesInward);
        CK(c.size.width == 0 && c.size.height == 0, "inward collapse gives an empty rect: %s", [NSStringFromRect(c) UTF8String]);
        // integral rect stays put
        CK(EQR(NSIntegralRectWithOptions(R(1, 2, 3, 4), NSAlignAllEdgesInward), R(1, 2, 3, 4)), "integral rect is unchanged");

        // errors
        NSError *e = _NSErrorWithFilePathErrnoAndVariant(@"/nonexistent/x", ENOENT, @"Read");
        CK([e.domain isEqual:NSCocoaErrorDomain] && e.code == NSFileReadNoSuchFileError, "read ENOENT: %ld", (long)e.code);
        CK([e.userInfo[NSFilePathErrorKey] isEqual:@"/nonexistent/x"] && [e.userInfo[NSUnderlyingErrorKey] code] == ENOENT, "path and underlying error");
        CK([e.userInfo[@"NSUserStringVariant"] isEqual:@[@"Read"]], "variant recorded");
        e = _NSErrorWithFilePathErrnoAndVariant(@"/x", EACCES, @"Write");
        CK(e.code == NSFileWriteNoPermissionError, "write EACCES");
        e = _NSErrorWithFilePathErrnoAndVariant([NSURL fileURLWithPath:@"/tmp/u"], EEXIST, nil);
        CK(e.code == NSFileWriteFileExistsError && [e.userInfo[NSURLErrorKey] isKindOfClass:[NSURL class]] && [e.userInfo[NSFilePathErrorKey] isEqual:@"/tmp/u"] && e.userInfo[@"NSUserStringVariant"] == nil, "URL path, no variant");
        CK([[e localizedDescription] length] > 0, "description available");

        // concrete implementation
        BOOL raised = NO; NSString *reason = nil;
        @try { [[Abstract new] run]; } @catch (NSException *x) { raised = [x.name isEqual:NSInvalidArgumentException]; reason = x.reason; }
        CK(raised && [reason containsString:@"-[Abstract run]"], "NSRequestConcreteImplementation raises: %s", [reason UTF8String]);
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
