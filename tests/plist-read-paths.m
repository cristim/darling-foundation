// Diagnostic: ways to read a property list from a file path / file URL, with the result of each (non-nil or the error).
// Run once per CFNetwork policy to see which path differs. MRC.
#import <Foundation/Foundation.h>
#include <stdio.h>
#define printf(...) fprintf(stderr, __VA_ARGS__)

int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *path = argc > 1 ? [NSString stringWithUTF8String:argv[1]] : @"/Applications/Xcode.app/Contents/version.plist";
        NSURL *url = [NSURL fileURLWithPath:path];
        NSError *err = nil;
        NSData *d1 = [NSData dataWithContentsOfFile:path];
        printf("NSData dataWithContentsOfFile: %s\n", d1 ? "ok" : "nil");
        NSData *d2 = [NSData dataWithContentsOfURL:url];
        printf("NSData dataWithContentsOfURL: %s\n", d2 ? "ok" : "nil");
        NSData *d3 = [NSData dataWithContentsOfURL:url options:0 error:&err];
        printf("NSData dataWithContentsOfURL:options:error: %s %s\n", d3 ? "ok" : "nil", err ? [[err description] UTF8String] : "");
        printf("NSDictionary dictionaryWithContentsOfFile: %s\n", [NSDictionary dictionaryWithContentsOfFile:path] ? "ok" : "nil");
        printf("NSDictionary dictionaryWithContentsOfURL: %s\n", [NSDictionary dictionaryWithContentsOfURL:url] ? "ok" : "nil");
        err = nil;
        printf("NSDictionary dictionaryWithContentsOfURL:error: %s\n", [NSDictionary dictionaryWithContentsOfURL:url error:&err] ? "ok" : "nil");
        id pl = d1 ? [NSPropertyListSerialization propertyListWithData:d1 options:0 format:NULL error:&err] : nil;
        printf("NSPropertyListSerialization: %s\n", pl ? "ok" : "nil");
        err = nil;
        printf("NSString stringWithContentsOfURL: %s\n", [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&err] ? "ok" : "nil");
        NSURLRequest *req = [NSURLRequest requestWithURL:url];
        NSURLResponse *resp = nil;
        err = nil;
        NSData *d4 = [NSURLConnection sendSynchronousRequest:req returningResponse:&resp error:&err];
        printf("NSURLConnection sync on file URL: %s %s\n", d4 ? "ok" : "nil", err ? [[err description] UTF8String] : "");
        CFDataRef cd = NULL; SInt32 ec = 0;
        Boolean b = CFURLCreateDataAndPropertiesFromResource(kCFAllocatorDefault, (CFURLRef)url, &cd, NULL, NULL, &ec);
        printf("CFURLCreateDataAndPropertiesFromResource: %d data=%s err=%d\n", b, cd ? "ok" : "nil", (int)ec);
        id bundle = [NSBundle bundleWithPath:@"/Applications/Xcode.app"];
        printf("NSBundle infoDictionary: %s\n", [bundle infoDictionary] ? "ok" : "nil");
    }
    printf("PASSED\n");
    return 0;
}
