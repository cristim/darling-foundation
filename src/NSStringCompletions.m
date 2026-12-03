// Public NSString methods declared in the public Foundation headers (C-string initialisers, validated format, path
// completion, encoding detection). Behaviour follows the header documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <stdlib.h>
#import <string.h>
#import <stdarg.h>

#pragma mark - NSString

// Conversion tokens ("d", "ld", "@", ...) of a format string, ignoring flags, width, precision and positions. Returns
// nil when a '%' is not followed by a complete specification.
static NSArray *DarlingFormatTokens(NSString *format)
{
    NSMutableArray *tokens = [NSMutableArray array];
    NSUInteger n = [format length];
    for (NSUInteger i = 0; i < n; i++)
    {
        if ([format characterAtIndex:i] != '%')
            continue;
        i++;
        if (i < n && [format characterAtIndex:i] == '%')
            continue;
        NSMutableString *token = [NSMutableString string];
        BOOL done = NO;
        for (; i < n && !done; i++)
        {
            unichar c = [format characterAtIndex:i];
            if (strchr("0123456789.-+ #*$'", (int)(c < 128 ? c : 0)) && c != 0)
                continue;
            if (c < 128 && strchr("hlqLzjtI", (int)c))
            {
                [token appendFormat:@"%C", c];
                continue;
            }
            [token appendFormat:@"%C", c];
            done = YES;
            i--;
        }
        if (!done)
            return nil;
        [tokens addObject:token];
    }
    return tokens;
}

static BOOL DarlingFormatIsValid(NSString *format, NSString *valid, NSError **error)
{
    NSArray *used = DarlingFormatTokens(format);
    NSArray *allowed = DarlingFormatTokens(valid);
    BOOL ok = used != nil && allowed != nil;
    for (NSString *t in used)
        if (ok && ![allowed containsObject:t])
            ok = NO;
    if (!ok && error)
        *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFormattingError userInfo:@{
            NSLocalizedDescriptionKey: @"The format contains a specifier that is not allowed.",
            NSDebugDescriptionErrorKey: [NSString stringWithFormat:@"format '%@' is not covered by '%@'", format, valid]}];
    return ok;
}

@implementation NSString (DarlingPublicCompletions)

- (instancetype)initWithCString:(const char *)bytes length:(NSUInteger)length
{
    return [self initWithBytes:bytes length:length encoding:[NSString defaultCStringEncoding]];
}

- (instancetype)initWithCString:(const char *)bytes
{
    return [self initWithCString:bytes length:strlen(bytes)];
}

- (instancetype)initWithCStringNoCopy:(char *)bytes length:(NSUInteger)length freeWhenDone:(BOOL)freeBuffer
{
    id result = [self initWithCString:bytes length:length];
    if (freeBuffer)
        free(bytes);
    return result;
}

- (instancetype)initWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid locale:(id)locale arguments:(va_list)args error:(NSError **)error
{
    if (error)
        *error = nil;
    if (!DarlingFormatIsValid(format, valid, error))
    {
        [self release];
        return nil;
    }
    return [self initWithFormat:format locale:locale arguments:args];
}

- (instancetype)initWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid arguments:(va_list)args error:(NSError **)error
{
    return [self initWithValidatedFormat:format validFormatSpecifiers:valid locale:nil arguments:args error:error];
}

- (instancetype)initWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid error:(NSError **)error, ...
{
    va_list args;
    va_start(args, error);
    id result = [self initWithValidatedFormat:format validFormatSpecifiers:valid locale:nil arguments:args error:error];
    va_end(args);
    return result;
}

- (instancetype)initWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid locale:(id)locale error:(NSError **)error, ...
{
    va_list args;
    va_start(args, error);
    id result = [self initWithValidatedFormat:format validFormatSpecifiers:valid locale:locale arguments:args error:error];
    va_end(args);
    return result;
}

+ (instancetype)stringWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid error:(NSError **)error, ...
{
    va_list args;
    va_start(args, error);
    id result = [[[self alloc] initWithValidatedFormat:format validFormatSpecifiers:valid locale:nil arguments:args error:error] autorelease];
    va_end(args);
    return result;
}

+ (instancetype)localizedStringWithValidatedFormat:(NSString *)format validFormatSpecifiers:(NSString *)valid error:(NSError **)error, ...
{
    va_list args;
    va_start(args, error);
    id result = [[[self alloc] initWithValidatedFormat:format validFormatSpecifiers:valid locale:[NSLocale currentLocale] arguments:args error:error] autorelease];
    va_end(args);
    return result;
}

// The documentation describes strings with width variants (a stringsdict "NSStringVariableWidthRuleType" rule
// resolved at lookup time); a string that carries no variant is its own best fit.
- (NSString *)variantFittingPresentationWidth:(NSInteger)width
{
    return [[self copy] autorelease];
}

// Filename completion: matches are the entries of the directory part whose names start with the last path
// component (case-insensitively when asked), optionally restricted to the given extensions. The result is the
// number of matches, the output name is the longest common prefix of the matches (with a trailing slash when the
// only match is a directory), and the array holds the full path of every match.
- (NSUInteger)completePathIntoString:(NSString **)outputName caseSensitive:(BOOL)flag matchesIntoArray:(NSArray **)outputArray filterTypes:(NSArray *)filterTypes
{
    NSString *path = [self stringByExpandingTildeInPath];
    NSString *dir = [path stringByDeletingLastPathComponent];
    NSString *prefix = [path lastPathComponent];
    if ([self hasSuffix:@"/"])
    {
        dir = path;
        prefix = @"";
    }
    if ([dir length] == 0)
        dir = [self hasPrefix:@"/"] ? @"/" : @".";
    NSArray *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:NULL];
    NSMutableArray *matches = [NSMutableArray array];
    NSStringCompareOptions opts = flag ? 0 : NSCaseInsensitiveSearch;
    for (NSString *name in [names sortedArrayUsingSelector:@selector(compare:)])
    {
        if ([prefix length] && ![name hasPrefix:prefix] && !(opts && [name rangeOfString:prefix options:(NSAnchoredSearch | NSCaseInsensitiveSearch)].location != NSNotFound))
            continue;
        if (filterTypes)
        {
            BOOL ext = NO;
            for (NSString *type in filterTypes)
                if ([[name pathExtension] caseInsensitiveCompare:type] == NSOrderedSame)
                    ext = YES;
            if (!ext)
                continue;
        }
        [matches addObject:[dir stringByAppendingPathComponent:name]];
    }
    if (outputArray)
        *outputArray = matches;
    if (outputName)
    {
        NSString *common = nil;
        for (NSString *m in matches)
            common = common ? [common commonPrefixWithString:m options:opts] : m;
        BOOL isDir = NO;
        if ([matches count] == 1 && [[NSFileManager defaultManager] fileExistsAtPath:common isDirectory:&isDir] && isDir)
            common = [common stringByAppendingString:@"/"];
        *outputName = common;
    }
    return [matches count];
}

static NSString *DarlingDecodeLossyUTF8(NSData *data)
{
    NSMutableString *out = [NSMutableString string];
    const uint8_t *p = [data bytes];
    NSUInteger n = [data length], i = 0;
    while (i < n)
    {
        uint8_t b = p[i];
        int len = b < 0x80 ? 1 : (b >> 5) == 6 ? 2 : (b >> 4) == 14 ? 3 : (b >> 3) == 30 ? 4 : 0;
        BOOL ok = len && i + len <= n;
        for (int k = 1; ok && k < len; k++)
            ok = (p[i + k] & 0xC0) == 0x80;
        if (ok)
        {
            NSString *s = [[NSString alloc] initWithBytes:p + i length:len encoding:NSUTF8StringEncoding];
            if (s) { [out appendString:s]; [s release]; i += len; continue; }
        }
        [out appendString:@"�"];
        i++;
    }
    return out;
}

// Detection by byte order mark, then the suggested encodings, then a fixed list of common encodings (UTF-8,
// UTF-16, ASCII, Windows or Mac Latin); a lossy UTF-8 conversion is the last resort when lossy conversion is allowed
// (the default), otherwise 0 is returned.
+ (NSStringEncoding)stringEncodingForData:(NSData *)data encodingOptions:(NSDictionary *)opts convertedString:(NSString **)string usedLossyConversion:(BOOL *)lossy
{
    if (string) *string = nil;
    if (lossy) *lossy = NO;
    NSArray *suggested = opts[NSStringEncodingDetectionSuggestedEncodingsKey];
    NSArray *disallowed = opts[NSStringEncodingDetectionDisallowedEncodingsKey];
    if ((suggested && ![suggested isKindOfClass:[NSArray class]]) || (disallowed && ![disallowed isKindOfClass:[NSArray class]]))
        [NSException raise:NSInvalidArgumentException format:@"+[NSString stringEncodingForData:encodingOptions:convertedString:usedLossyConversion:]: encoding option arrays must be NSArrays"];
    BOOL only = [opts[NSStringEncodingDetectionUseOnlySuggestedEncodingsKey] boolValue];
    BOOL allowLossy = opts[NSStringEncodingDetectionAllowLossyKey] ? [opts[NSStringEncodingDetectionAllowLossyKey] boolValue] : YES;
    BOOL windows = [opts[NSStringEncodingDetectionFromWindowsKey] boolValue];
    NSMutableArray *candidates = [NSMutableArray array];
    const uint8_t *b = [data bytes];
    NSUInteger n = [data length];
    if (n >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) [candidates addObject:@(NSUTF8StringEncoding)];
    else if (n >= 4 && b[0] == 0xFF && b[1] == 0xFE && b[2] == 0 && b[3] == 0) [candidates addObject:@(NSUTF32LittleEndianStringEncoding)];
    else if (n >= 4 && b[0] == 0 && b[1] == 0 && b[2] == 0xFE && b[3] == 0xFF) [candidates addObject:@(NSUTF32BigEndianStringEncoding)];
    else if (n >= 2 && ((b[0] == 0xFF && b[1] == 0xFE) || (b[0] == 0xFE && b[1] == 0xFF))) [candidates addObject:@(NSUTF16StringEncoding)];
    [candidates addObjectsFromArray:suggested ?: @[]];
    if (!only)
    {
        [candidates addObjectsFromArray:@[@(NSUTF8StringEncoding), @(NSASCIIStringEncoding), @(windows ? NSWindowsCP1252StringEncoding : NSMacOSRomanStringEncoding), @(NSISOLatin1StringEncoding)]];
    }
    for (NSNumber *c in candidates)
    {
        if ([disallowed containsObject:c])
            continue;
        NSString *s = [[NSString alloc] initWithData:data encoding:[c unsignedIntegerValue]];
        if (s)
        {
            if (string) *string = [s autorelease];
            else [s release];
            return [c unsignedIntegerValue];
        }
    }
    if (allowLossy && ![disallowed containsObject:@(NSUTF8StringEncoding)])
    {
        if (string) *string = DarlingDecodeLossyUTF8(data);
        if (lossy) *lossy = YES;
        return NSUTF8StringEncoding;
    }
    return 0;
}

@end
