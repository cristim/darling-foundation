// Diagnostic: +[NSURLSession sharedSession] and a session made from a default configuration must not crash. In a guest that
// serves our Foundation next to the cache's CFNetwork (which implements NSURLSession). MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <stdio.h>
#define printf(...) fprintf(stderr, __VA_ARGS__)

int main(void) {
    @autoreleasepool {
        const char *names[] = { "NSHost", "NSNetService", "NSNetServiceBrowser", "NSURLSession", "NSURLSessionConfiguration", "NSURLRequest", "NSURLCache", "NSHTTPCookieStorage", "NSOperationQueue", "NSURLProtocol", "__NSURLSessionLocal" };
        for (unsigned i = 0; i < sizeof names / sizeof *names; i++) {
            Class k = objc_getClass(names[i]);
            printf("class %s -> %p image %s\n", names[i], k, k ? class_getImageName(k) : "(none)");
        }
        printf("step1 NSURLSessionConfiguration\n");
        NSURLSessionConfiguration *c = [NSURLSessionConfiguration defaultSessionConfiguration];
        printf("config %s\n", [[c description] UTF8String]);
        printf("step2 sessionWithConfiguration\n");
        NSURLSession *s = [NSURLSession sessionWithConfiguration:c];
        printf("session %p class %s\n", s, class_getName([s class]));
        printf("step3 sharedSession\n");
        NSURLSession *sh = [NSURLSession sharedSession];
        printf("shared %p class %s\n", sh, class_getName([sh class]));
    }
    printf("PASSED\n");
    return 0;
}
