// NSMessagePortNameServer: in-process registry of message ports.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSMessagePortNameServer *s = [NSMessagePortNameServer sharedInstance];
        CK(s && s == [NSMessagePortNameServer sharedInstance] && [s isKindOfClass:[NSPortNameServer class]], "shared instance");
        NSPort *p = [[NSMessagePort alloc] init], *q = [[NSMessagePort alloc] init];
        CK([s portForName:@"t.a"] == nil, "unknown name");
        CK([s registerPort:p name:@"t.a"], "register");
        CK([s portForName:@"t.a"] == p && [s portForName:@"t.a" host:nil] == p && [s portForName:@"t.a" host:@""] == p, "lookup");
        CK([s portForName:@"t.a" host:@"example.org"] == nil, "remote host finds nothing");
        CK(![s registerPort:q name:@"t.a"], "duplicate name rejected");
        CK([s portForName:@"t.a"] == p, "first registration kept");
        CK([s registerPort:q forName:@"t.b"] && [s portForName:@"t.b"] == q, "registerPort:forName:");
        CK(![s registerPort:nil name:@"t.c"] && ![s registerPort:p name:nil], "nil arguments");
        CK([s removePortForName:@"t.a"] && [s portForName:@"t.a"] == nil, "remove");
        CK(![s removePortForName:@"t.a"] && ![s removePortForName:nil], "remove unknown");
        CK([s registerPort:q name:@"t.a"], "name reusable after removal");
        [s removePortForName:@"t.a"]; [s removePortForName:@"t.b"];
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
