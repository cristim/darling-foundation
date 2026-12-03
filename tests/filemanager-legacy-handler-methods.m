// -homeDirectoryForCurrentUser, -getRelationship:..., and the legacy handler move/link/remove methods.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
@interface H : NSObject { @public int errors; } @end
@implementation H
- (BOOL)fileManager:(NSFileManager *)fm shouldProceedAfterError:(NSDictionary *)info { errors++; return NO; }
@end
int main(void)
{
    @autoreleasepool {
        NSFileManager *fm = [NSFileManager defaultManager];
        CK([[[fm homeDirectoryForCurrentUser] path] isEqualToString:NSHomeDirectory()], "home directory URL matches NSHomeDirectory");
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"fm-legacy-test"];
        [fm removeItemAtPath:dir error:NULL];
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSString *a = [dir stringByAppendingPathComponent:@"a"], *b = [dir stringByAppendingPathComponent:@"b"], *c = [dir stringByAppendingPathComponent:@"c"];
        [@"x" writeToFile:a atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        CK([fm movePath:a toPath:b handler:nil], "move succeeds");
        CK([fm linkPath:b toPath:c handler:nil], "link succeeds");
        H *h = [H new];
        CK(![fm movePath:a toPath:b handler:h] && h->errors == 1, "move of a missing item fails and reports once");
        CK([fm removeFileAtPath:c handler:nil] && [fm removeFileAtPath:b handler:nil], "remove succeeds");
        CK(![fm removeFileAtPath:b handler:nil], "remove of a missing item fails");
        NSURLRelationship rel = NSURLRelationshipOther;
        NSURL *du = [NSURL fileURLWithPath:dir isDirectory:YES], *bu = [NSURL fileURLWithPath:b];
        CK([fm getRelationship:&rel ofDirectoryAtURL:du toItemAtURL:bu error:NULL] && rel == NSURLRelationshipContains, "contains");
        CK([fm getRelationship:&rel ofDirectoryAtURL:du toItemAtURL:du error:NULL] && rel == NSURLRelationshipSame, "same");
        CK([fm getRelationship:&rel ofDirectoryAtURL:bu toItemAtURL:du error:NULL] && rel == NSURLRelationshipOther, "other");
        [fm removeItemAtPath:dir error:NULL];
        printf("%s: %d checks, %d failed\n", fails ? "FAIL" : "PASS", checks, fails);
    }
    return fails != 0;
}
