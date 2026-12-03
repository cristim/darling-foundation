// Copyright (C) 2026 Darling Team
//
// Guest test: NSItemProvider registration of data, file, item and object representations, and loading them back.
#import <Foundation/Foundation.h>

static int failures;

static void report(const char *name, BOOL ok)
{
    printf("%s: %s\n", ok ? "PASS" : "FAIL", name);
    if (!ok)
        failures++;
}

@interface Note : NSObject <NSItemProviderWriting, NSItemProviderReading> { @public NSString *text; }
@end
@implementation Note
+ (NSArray *)writableTypeIdentifiersForItemProvider { return @[@"com.example.note"]; }
+ (NSArray *)readableTypeIdentifiersForItemProvider { return @[@"com.example.note"]; }
- (NSArray *)writableTypeIdentifiersForItemProvider { return @[@"com.example.note"]; }
- (NSProgress *)loadDataWithTypeIdentifier:(NSString *)t forItemProviderCompletionHandler:(void (^)(NSData *, NSError *))done
{
    done([text dataUsingEncoding:NSUTF8StringEncoding], nil);
    return nil;
}
+ (instancetype)objectWithItemProviderData:(NSData *)data typeIdentifier:(NSString *)t error:(NSError **)e
{
    Note *n = [[[Note alloc] init] autorelease];
    n->text = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    return n;
}
@end

int main(void)
{
    @autoreleasepool {
        NSItemProvider *p = [[NSItemProvider alloc] init];
        report("a new provider has no types", [[p registeredTypeIdentifiers] count] == 0 && ![p hasItemConformingToTypeIdentifier:@"public.text"]);
        [p registerDataRepresentationForTypeIdentifier:@"public.text" visibility:NSItemProviderRepresentationVisibilityAll loadHandler:^NSProgress *(void (^done)(NSData *, NSError *)) {
            done([@"hello" dataUsingEncoding:NSUTF8StringEncoding], nil);
            return nil;
        }];
        report("registered type", [[p registeredTypeIdentifiers] isEqual:@[@"public.text"]] && [p hasItemConformingToTypeIdentifier:@"public.text"]);
        report("an unregistered type is not available", ![p hasItemConformingToTypeIdentifier:@"public.png"]);
        __block NSData *data = nil;
        [p loadDataRepresentationForTypeIdentifier:@"public.text" completionHandler:^(NSData *d, NSError *e) { data = [d retain]; }];
        report("load data", [data isEqualToData:[@"hello" dataUsingEncoding:NSUTF8StringEncoding]]);
        __block NSError *err = nil;
        [p loadDataRepresentationForTypeIdentifier:@"public.png" completionHandler:^(NSData *d, NSError *e) { err = [e retain]; }];
        report("loading an unregistered type fails", [[err domain] isEqualToString:NSItemProviderErrorDomain] && [err code] == NSItemProviderItemUnavailableError);
        __block NSURL *fileURL = nil; __block BOOL existed = NO;
        [p loadFileRepresentationForTypeIdentifier:@"public.text" completionHandler:^(NSURL *u, NSError *e) { fileURL = [u retain]; existed = [[NSFileManager defaultManager] fileExistsAtPath:[u path]]; }];
        report("a data representation loads as a temporary file", fileURL && existed && ![[NSFileManager defaultManager] fileExistsAtPath:[fileURL path]]);
        // Items.
        NSItemProvider *item = [[NSItemProvider alloc] initWithItem:@"value" typeIdentifier:@"public.plain-text"];
        __block id got = nil;
        [item loadItemForTypeIdentifier:@"public.plain-text" options:nil completionHandler:^(id i, NSError *e) { got = [i retain]; }];
        report("initWithItem:typeIdentifier: then loadItem", [got isEqual:@"value"]);
        [item registerItemForTypeIdentifier:@"public.other" loadHandler:^(NSItemProviderCompletionHandler done, Class c, NSDictionary *o) { done((id)[NSNumber numberWithInt:[o[@"n"] intValue] + 1], nil); }];
        [item loadItemForTypeIdentifier:@"public.other" options:@{@"n": @41} completionHandler:^(id i, NSError *e) { got = [i retain]; }];
        report("an item load handler receives the options", [got isEqual:@42]);
        __block NSInteger missingCode = 0;
        [item loadItemForTypeIdentifier:@"public.none" options:nil completionHandler:^(id i, NSError *e) { missingCode = [e code]; }];
        report("an unavailable item reports the error code", missingCode == NSItemProviderItemUnavailableError);
        __block NSData *itemData = nil;
        [[[NSItemProvider alloc] initWithItem:[@"bytes" dataUsingEncoding:NSUTF8StringEncoding] typeIdentifier:@"public.data"] loadDataRepresentationForTypeIdentifier:@"public.data" completionHandler:^(NSData *d, NSError *e) { itemData = [d retain]; }];
        report("an item that is data loads as data", [itemData length] == 5);
        // Files.
        NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"nsitemprovider-file.txt"];
        [@"file contents" writeToFile:path atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        NSItemProvider *fp = [[NSItemProvider alloc] initWithContentsOfURL:[NSURL fileURLWithPath:path]];
        report("initWithContentsOfURL: sets the suggested name", [[fp suggestedName] isEqualToString:@"nsitemprovider-file.txt"]);
        report("a file provider offers the file URL type", [fp hasItemConformingToTypeIdentifier:@"public.file-url"] && [[fp registeredTypeIdentifiersWithFileOptions:NSItemProviderFileOptionOpenInPlace] isEqual:@[@"public.data"]]);
        __block NSURL *inPlaceURL = nil; __block BOOL inPlace = NO;
        [fp loadInPlaceFileRepresentationForTypeIdentifier:@"public.data" completionHandler:^(NSURL *u, BOOL ip, NSError *e) { inPlaceURL = [u retain]; inPlace = ip; }];
        report("in place loading returns the file itself", [[inPlaceURL path] isEqualToString:path] && inPlace);
        __block NSData *fileData = nil;
        [fp loadDataRepresentationForTypeIdentifier:@"public.data" completionHandler:^(NSData *d, NSError *e) { fileData = [d retain]; }];
        report("a file representation loads as data", [fileData isEqualToData:[@"file contents" dataUsingEncoding:NSUTF8StringEncoding]]);
        report("initWithContentsOfURL: nil is nil", [[NSItemProvider alloc] initWithContentsOfURL:nil] == nil);
        // Objects.
        Note *note = [[Note alloc] init];
        note->text = @"remember";
        NSItemProvider *op = [[NSItemProvider alloc] initWithObject:note];
        report("object registration", [[op registeredTypeIdentifiers] isEqual:@[@"com.example.note"]] && [op canLoadObjectOfClass:[Note class]]);
        __block Note *loaded = nil;
        [op loadObjectOfClass:[Note class] completionHandler:^(id o, NSError *e) { loaded = [o retain]; }];
        report("object round trip", [loaded->text isEqualToString:@"remember"]);
        report("an object of another kind cannot be loaded", ![p canLoadObjectOfClass:[Note class]]);
        NSItemProvider *copy = [op copy];
        report("copies keep the registrations", [[copy registeredTypeIdentifiers] isEqual:[op registeredTypeIdentifiers]]);
        // Preview.
        __block id preview = nil;
        [p setPreviewImageHandler:^(NSItemProviderCompletionHandler done, Class c, NSDictionary *o) { done((id)@"image", nil); }];
        [p loadPreviewImageWithOptions:nil completionHandler:^(id i, NSError *e) { preview = [i retain]; }];
        report("preview image handler", [preview isEqual:@"image"]);
    }
    printf("%s\n", failures ? "FAIL" : "PASS");
    return failures != 0;
}
