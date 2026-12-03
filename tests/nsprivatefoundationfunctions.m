// _NSErrorWithFilePathErrnoAndVariant and NSRequestConcreteImplementation.
#import <Foundation/Foundation.h>
#import <errno.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

extern NSError *_NSErrorWithFilePathErrnoAndVariant(id path, int err, NSString *variant);
extern void NSRequestConcreteImplementation(id self, SEL _cmd, Class cls);

@interface Abstract : NSObject @end
@implementation Abstract - (void)run { NSRequestConcreteImplementation(self, _cmd, [Abstract class]); } @end

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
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
