// NSBundleResourceRequest and NSFileProviderService.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSSet *tags = [NSSet setWithObjects:@"a", @"b", nil];
        NSBundleResourceRequest *r = [[NSBundleResourceRequest alloc] initWithTags:tags];
        CK([r.tags isEqualToSet:tags] && r.bundle == [NSBundle mainBundle], "tags and default bundle");
        CK(r.loadingPriority == 0.5, "default priority");
        r.loadingPriority = 2; CK(r.loadingPriority == 1, "priority clamped high");
        r.loadingPriority = -1; CK(r.loadingPriority == 0, "priority clamped low");
        CK(r.progress != nil, "progress exists");
        NSBundle *b = [NSBundle bundleWithPath:@"/System/Library/Frameworks/Foundation.framework"];
        NSBundleResourceRequest *r2 = [[NSBundleResourceRequest alloc] initWithTags:tags bundle:b];
        CK(r2.bundle == b, "explicit bundle");

        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        __block NSError *err = (NSError *)@"unset";
        [r beginAccessingResourcesWithCompletionHandler:^(NSError *e) { err = e; dispatch_semaphore_signal(sem); }];
        CK(dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)) == 0 && err == nil, "begin completes without error");
        CK(r.progress.completedUnitCount == r.progress.totalUnitCount, "progress complete");
        BOOL raised = NO;
        @try { [r beginAccessingResourcesWithCompletionHandler:^(NSError *e) {}]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "a request is used once");
        [r endAccessingResources];

        __block BOOL avail = NO;
        [r2 conditionallyBeginAccessingResourcesWithCompletionHandler:^(BOOL a) { avail = a; dispatch_semaphore_signal(sem); }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
        CK(avail, "conditional begin reports availability");

        NSBundleResourceRequest *empty = [[NSBundleResourceRequest alloc] initWithTags:[NSSet set]];
        [empty beginAccessingResourcesWithCompletionHandler:^(NSError *e) { err = e; dispatch_semaphore_signal(sem); }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
        CK(err && err.code == NSBundleOnDemandResourceInvalidTagError, "empty tags are invalid");
        raised = NO;
        @try { (void)[[NSBundleResourceRequest alloc] initWithTags:nil]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "nil tags raise");

        // file provider service
        Class cls = NSClassFromString(@"NSFileProviderService");
        CK(cls != Nil, "NSFileProviderService exists");
        id svc = [[cls alloc] performSelector:NSSelectorFromString(@"initWithName:") withObject:@"com.example.service"];
        CK(svc && [[svc name] isEqual:@"com.example.service"], "service name");
        __block NSError *perr = nil; __block id conn = (id)@"unset";
        [svc getFileProviderConnectionWithCompletionHandler:^(NSXPCConnection *c, NSError *e) { conn = c; perr = e; dispatch_semaphore_signal(sem); }];
        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC));
        CK(conn == nil && perr.code == NSFeatureUnsupportedError, "no connection without a provider");
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
