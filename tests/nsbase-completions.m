// Public NSString, NSData, NSUUID, NSArray, NSValue, NSRegularExpression, NSSortDescriptor, NSProcessInfo,
// NSNumberFormatter, NSKeyedUnarchiver and NSObject methods that were declared but missing.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

@interface Box : NSObject { NSMutableArray *items; NSString *label; }
@property (retain) NSMutableArray *items;
@property (copy) NSString *label;
@end
@implementation Box
@synthesize items, label;
- (BOOL)validateLabel:(id *)v error:(NSError **)e { if ([*v length] > 3) { if (e) *e = [NSError errorWithDomain:@"t" code:1 userInfo:nil]; return NO; } return YES; }
@end
@interface Obs : NSObject @end
@implementation Obs @end

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        // NSString
        NSString *s = [[NSString alloc] initWithCString:"hello world" length:5];
        CK([s isEqualToString:@"hello"], "initWithCString:length: %s", [s UTF8String]);
        CK([[[NSString alloc] initWithCString:"abc"] isEqualToString:@"abc"], "initWithCString:");
        char *heap = strdup("xyz!");
        CK([[[NSString alloc] initWithCStringNoCopy:heap length:3 freeWhenDone:YES] isEqualToString:@"xyz"], "initWithCStringNoCopy");
        CK([[NSString stringWithCString:"legacy"] isEqualToString:@"legacy"], "stringWithCString:");
        NSError *err = nil;
        NSString *ok = [NSString stringWithValidatedFormat:@"%d items of %@" validFormatSpecifiers:@"%d %@" error:&err, 3, @"x"];
        CK([ok isEqualToString:@"3 items of x"] && !err, "validated format ok");
        NSString *bad = [NSString stringWithValidatedFormat:@"%s" validFormatSpecifiers:@"%d" error:&err, "x"];
        CK(!bad && [err code] == NSFormattingError, "validated format rejects %%s");
        NSString *pct = [NSString stringWithValidatedFormat:@"100%% of %ld" validFormatSpecifiers:@"%ld" error:&err, 5L];
        CK([pct isEqualToString:@"100% of 5"], "validated format %%%% and length modifier: %s", [pct UTF8String]);
        CK([[@"abc" variantFittingPresentationWidth:10] isEqualToString:@"abc"], "variantFittingPresentationWidth");
        NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:@"selbase-complete"];
        [[NSFileManager defaultManager] removeItemAtPath:dir error:NULL];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        [@"" writeToFile:[dir stringByAppendingPathComponent:@"alpha.txt"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        [@"" writeToFile:[dir stringByAppendingPathComponent:@"alpine.dat"] atomically:NO encoding:NSUTF8StringEncoding error:NULL];
        NSString *out = nil; NSArray *all = nil;
        NSUInteger n = [[dir stringByAppendingPathComponent:@"alp"] completePathIntoString:&out caseSensitive:YES matchesIntoArray:&all filterTypes:nil];
        CK(n == 2 && [out isEqualToString:[dir stringByAppendingPathComponent:@"alp"]] && [all count] == 2, "completePath common prefix n=%lu out=%s", (unsigned long)n, [out UTF8String]);
        n = [[dir stringByAppendingPathComponent:@"alp"] completePathIntoString:&out caseSensitive:YES matchesIntoArray:&all filterTypes:@[@"txt"]];
        CK(n == 1 && [[out lastPathComponent] isEqualToString:@"alpha.txt"], "completePath filter");
        n = [[dir stringByAppendingPathComponent:@"ALPH"] completePathIntoString:&out caseSensitive:NO matchesIntoArray:NULL filterTypes:nil];
        CK(n == 1, "completePath case-insensitive n=%lu", (unsigned long)n);
        n = [[dir stringByAppendingPathComponent:@"zzz"] completePathIntoString:&out caseSensitive:YES matchesIntoArray:NULL filterTypes:nil];
        CK(n == 0 && out == nil, "completePath no match");
        NSString *conv = nil; BOOL lossy = NO;
        NSStringEncoding enc = [NSString stringEncodingForData:[@"plain" dataUsingEncoding:NSUTF8StringEncoding] encodingOptions:nil convertedString:&conv usedLossyConversion:&lossy];
        CK(enc == NSUTF8StringEncoding && [conv isEqualToString:@"plain"] && !lossy, "detect utf8");
        enc = [NSString stringEncodingForData:[NSData dataWithBytes:"\xFF\xFE" "h\0i\0" length:6] encodingOptions:nil convertedString:&conv usedLossyConversion:&lossy];
        CK(enc == NSUTF16StringEncoding && [conv isEqualToString:@"hi"], "detect utf16 bom");
        const uint8_t badbytes[] = { 'a', 0xFF, 'b' };
        enc = [NSString stringEncodingForData:[NSData dataWithBytes:badbytes length:3] encodingOptions:@{NSStringEncodingDetectionSuggestedEncodingsKey: @[@(NSUTF8StringEncoding)], NSStringEncodingDetectionUseOnlySuggestedEncodingsKey: @YES, NSStringEncodingDetectionAllowLossyKey: @YES} convertedString:&conv usedLossyConversion:&lossy];
        CK(enc == NSUTF8StringEncoding && lossy && [conv isEqualToString:@"a�b"], "detect lossy");
        enc = [NSString stringEncodingForData:[NSData dataWithBytes:badbytes length:3] encodingOptions:@{NSStringEncodingDetectionUseOnlySuggestedEncodingsKey: @YES, NSStringEncodingDetectionSuggestedEncodingsKey: @[@(NSUTF8StringEncoding)], NSStringEncodingDetectionAllowLossyKey: @NO} convertedString:&conv usedLossyConversion:&lossy];
        CK(enc == 0 && conv == nil, "detect strict failure");
        CK([[@"alpha" commonPrefixWithString:@"alpine" options:0] isEqualToString:@"alp"] && [[@"ABc" commonPrefixWithString:@"abd" options:NSCaseInsensitiveSearch] isEqualToString:@"AB"] && [[@"x" commonPrefixWithString:@"y" options:0] length] == 0, "commonPrefixWithString:options:");
        // NSData
        NSData *d = [@"Hello" dataUsingEncoding:NSUTF8StringEncoding];
        CK([[d base64Encoding] isEqualToString:@"SGVsbG8="], "base64Encoding");
        CK([[[NSData alloc] initWithBase64Encoding:@"SGVs\nbG8="] isEqualToData:d], "initWithBase64Encoding ignores newline");
        __block int freed = 0;
        void *buf = malloc(8); memcpy(buf, "12345678", 8);
        NSData *nc = [[NSData alloc] initWithBytesNoCopy:buf length:8 deallocator:^(void *b, NSUInteger l) { freed++; free(b); }];
        CK([nc length] == 8 && (const void *)[nc bytes] == buf, "no-copy data shares the buffer");
        [nc release];
        CK(freed == 1, "deallocator ran %d", freed);
        // NSUUID
        NSUUID *u1 = [[NSUUID alloc] initWithUUIDString:@"00000000-0000-0000-0000-000000000001"];
        NSUUID *u2 = [[NSUUID alloc] initWithUUIDString:@"00000000-0000-0000-0000-000000000002"];
        CK([u1 compare:u2] == NSOrderedAscending && [u2 compare:u1] == NSOrderedDescending && [u1 compare:u1] == NSOrderedSame, "uuid compare");
        // NSArray from URL
        NSString *plist = [dir stringByAppendingPathComponent:@"a.plist"];
        [@[@"x", @2] writeToFile:plist atomically:NO];
        NSArray *fromURL = [[NSArray alloc] initWithContentsOfURL:[NSURL fileURLWithPath:plist] error:&err];
        CK([fromURL count] == 2 && [fromURL[0] isEqual:@"x"], "array initWithContentsOfURL:error:");
        NSError *e2 = nil;
        CK([[NSArray alloc] initWithContentsOfURL:[NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"nope.plist"]] error:&e2] == nil && e2, "array from missing file reports an error");
        // misc
        NSEdgeInsets ins = NSEdgeInsetsMake(1, 2, 3, 4);
        NSEdgeInsets back = [[NSValue valueWithEdgeInsets:ins] edgeInsetsValue];
        CK(back.top == 1 && back.left == 2 && back.bottom == 3 && back.right == 4, "edge insets round trip");
        CK([[NSRegularExpression escapedTemplateForString:@"a$1\\b"] isEqualToString:@"a\\$1\\\\b"], "escapedTemplate");
        [[NSSortDescriptor sortDescriptorWithKey:@"self" ascending:YES] allowEvaluation];
        CK([[[NSProcessInfo processInfo] userName] length] > 0 && ![[NSProcessInfo processInfo] isiOSAppOnVision], "process info user");
        // NSNumberFormatter state
        NSNumberFormatter *nf = [[NSNumberFormatter alloc] init];
        NSAttributedString *as = [[NSAttributedString alloc] initWithString:@"none"];
        [nf setAttributedStringForNil:as]; [nf setAttributedStringForZero:as]; [nf setAttributedStringForNotANumber:as];
        [nf setFormattingContext:NSFormattingContextStandalone]; [nf setMinimumGroupingDigits:2]; [nf setPartialStringValidationEnabled:YES];
        CK([[nf attributedStringForNil] isEqual:as] && [[nf attributedStringForZero] isEqual:as] && [[nf attributedStringForNotANumber] isEqual:as], "number formatter attributed strings");
        CK([nf formattingContext] == NSFormattingContextStandalone && [nf minimumGroupingDigits] == 2 && [nf isPartialStringValidationEnabled], "number formatter settings");
        NSNumberFormatter *nfc = [nf copy];
        CK([nfc minimumGroupingDigits] == 2, "settings are copied");
        // NSKeyedUnarchiver
        NSData *arr = [NSKeyedArchiver archivedDataWithRootObject:@[@"a", @"b"] requiringSecureCoding:YES error:NULL];
        NSArray *ua = [NSKeyedUnarchiver unarchivedArrayOfObjectsOfClass:[NSString class] fromData:arr error:&err];
        CK([ua count] == 2 && [ua[1] isEqual:@"b"], "unarchivedArrayOfObjectsOfClass");
        NSData *dict = [NSKeyedArchiver archivedDataWithRootObject:@{@"k": @"v"} requiringSecureCoding:YES error:NULL];
        NSDictionary *ud = [NSKeyedUnarchiver unarchivedDictionaryWithKeysOfClass:[NSString class] objectsOfClass:[NSString class] fromData:dict error:&err];
        CK([ud[@"k"] isEqual:@"v"], "unarchivedDictionaryWithKeysOfClass");
        CK([NSKeyedUnarchiver unarchivedArrayOfObjectsOfClass:[NSString class] fromData:dict error:&err] == nil && err, "array decode of a dictionary archive fails");
        id top = [NSKeyedUnarchiver unarchiveTopLevelObjectWithData:arr error:&err];
        CK([top isKindOfClass:[NSArray class]], "unarchiveTopLevelObjectWithData");
        // NSObject KVC
        Box *box = [[Box alloc] init];
        box.items = [NSMutableArray arrayWithObjects:@"one", @"two", nil]; box.label = @"ab";
        id lab = @"toolong"; err = nil;
        CK(![box validateValue:&lab forKey:@"label" error:&err] && err, "validateValue:forKey: calls validateLabel:error:");
        lab = @"ok"; CK([box validateValue:&lab forKey:@"label" error:NULL], "valid label");
        lab = @"x"; CK([box validateValue:&lab forKey:@"items" error:NULL], "no validator means valid");
        NSDictionary *vals = [box valuesForKeys:@[@"label"]];
        CK([vals[@"label"] isEqual:@"ab"], "valuesForKeys");
        [box takeValue:@"cd" forKeyPath:@"label"];
        CK([box.label isEqual:@"cd"], "takeValue:forKeyPath:");
        [box takeValuesFromDictionary:@{@"label": @"ef"}];
        CK([box.label isEqual:@"ef"], "takeValuesFromDictionary:");
        CK([[box valueAtIndex:1 inPropertyWithKey:@"items"] isEqual:@"two"], "valueAtIndex:inPropertyWithKey:");
        [box insertValue:@"three" inPropertyWithKey:@"items"];
        [box insertValue:@"zero" atIndex:0 inPropertyWithKey:@"items"];
        CK([box.items count] == 4 && [box.items[0] isEqual:@"zero"] && [box.items[3] isEqual:@"three"], "insertValue");
        [box replaceValueAtIndex:1 inPropertyWithKey:@"items" withValue:@"ONE"];
        [box removeValueAtIndex:0 fromPropertyWithKey:@"items"];
        CK([box.items count] == 3 && [box.items[0] isEqual:@"ONE"], "replace and remove");
        BOOL threw = NO;
        @try { [[[Obs alloc] init] observeValueForKeyPath:@"k" ofObject:box change:@{} context:NULL]; } @catch (NSException *e) { threw = [[e name] isEqualToString:NSInternalInconsistencyException]; }
        CK(threw, "unhandled observation raises");
        printf("nsbase-completions: %d checks, %d failures\n%s\n", checks, fails, fails ? "FAIL" : "PASS");
    }
    return fails != 0;
}
