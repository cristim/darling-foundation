// Diagnostic: which methods of the core Foundation classes are implemented by the CFNetwork image (categories or overrides)?
// Uses the runtime's method lists and dladdr on each IMP (public API). MRC.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdio.h>
#include <string.h>

static void scan(Class cls, const char *label) {
    for (int meta = 0; meta < 2; meta++) {
        Class c = meta ? object_getClass(cls) : cls;
        unsigned n = 0;
        Method *ms = class_copyMethodList(c, &n);
        for (unsigned i = 0; i < n; i++) {
            Dl_info info;
            void *imp = (void *)method_getImplementation(ms[i]);
            if (dladdr(imp, &info) && info.dli_fname && strstr(info.dli_fname, "CFNetwork"))
                fprintf(stderr, "%s%s %s -> CFNetwork\n", meta ? "+" : "-", label, sel_getName(method_getName(ms[i])));
        }
        free(ms);
    }
}

int main(void) {
    @autoreleasepool {
        const char *names[] = { "NSObject", "NSString", "NSMutableString", "NSURL", "NSData", "NSDictionary", "NSArray", "NSNumber", "NSBundle",
            "NSFileManager", "NSDate", "NSUserDefaults", "NSPropertyListSerialization", "NSProcessInfo", "NSError", "NSRunLoop", "NSThread",
            "NSNotificationCenter", "NSOperationQueue", "NSValue", "NSSet", "NSCharacterSet", "NSLocale", "NSTimeZone", "NSUUID", NULL };
        for (int i = 0; names[i]; i++) {
            Class k = objc_getClass(names[i]);
            if (k) scan(k, names[i]);
        }
        const char *imgs[] = { "NSURL", "NSHost", "NSString" };
        for (int i = 0; i < 3; i++) fprintf(stderr, "image of %s: %s\n", imgs[i], class_getImageName(objc_getClass(imgs[i])));
    }
    fprintf(stderr, "PASSED\n");
    return 0;
}
