// Tests that NSURL subclasses use NSObject refcounting rather than forwarding
// retain/release to _reserved (which over-released _reserved while keeping self alive).
#import <Foundation/Foundation.h>
#include <stdio.h>

static int deallocCount = 0;

@interface CustomURL : NSURL
@end

@implementation CustomURL
- (void)dealloc {
    deallocCount++;
    [super dealloc];
}
@end

static int failures = 0;
#define CHECK(cond, msg) do { \
    if (!(cond)) { \
        fprintf(stderr, "FAIL line %d: %s\n", __LINE__, (msg)); \
        failures++; \
    } \
} while (0)

int main(void) {
    NSAutoreleasePool *pool = [[NSAutoreleasePool alloc] init];

    deallocCount = 0;
    CustomURL *u = [[CustomURL alloc] initFileURLWithPath:@"/tmp/example.txt"];
    CHECK(u != nil, "CustomURL initFileURLWithPath succeeds");
    CHECK([u retainCount] == 1, "initial retainCount is 1");
    [u retain];
    CHECK([u retainCount] == 2, "retainCount after retain is 2");
    [u release];
    CHECK([u retainCount] == 1, "retainCount after first release is 1");
    CHECK(deallocCount == 0, "subclass not deallocated while retainCount == 1");
    // Re-retaining and accessing path after a retain+release cycle must not touch a freed _reserved.
    [u retain];
    CHECK([[u path] isEqualToString:@"/tmp/example.txt"], "path remains valid after retain/release cycle");
    [u release];
    [u release];
    CHECK(deallocCount == 1, "subclass deallocated when final release drops retainCount to 0");

    deallocCount = 0;
    CustomURL *u2 = [[CustomURL alloc] initWithString:@"https://example.com/a"];
    CHECK(u2 != nil, "CustomURL initWithString succeeds");
    [u2 retain];
    [u2 release];
    CHECK([[u2 absoluteString] isEqualToString:@"https://example.com/a"], "absoluteString valid after retain/release");
    [u2 release];
    CHECK(deallocCount == 1, "initWithString subclass deallocated on final release");

    [pool drain];
    if (failures == 0)
        printf("PASS: nsurl-subclass-refcount\n");
    return failures != 0;
}
