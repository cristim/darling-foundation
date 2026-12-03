// Public NSData, NSUUID, NSArray, NSValue, NSRegularExpression, NSTimeZone, NSLocale, NSSortDescriptor, NSNumberFormatter
// and NSProcessInfo methods declared in the public Foundation headers. Behaviour follows the header documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <stdlib.h>
#import <string.h>
#import <stdarg.h>

#pragma mark - NSData

@interface NSData (DarlingNoCopyInit)
- (id)initWithBytes:(void *)bytes length:(NSUInteger)length copy:(BOOL)shouldCopy deallocator:(void (^)(void *, NSUInteger))deallocator;
@end

@implementation NSData (DarlingPublicCompletions)

- (instancetype)initWithBytesNoCopy:(void *)bytes length:(NSUInteger)length deallocator:(void (^)(void *bytes, NSUInteger length))deallocator
{
    return [self initWithBytes:bytes length:length copy:NO deallocator:deallocator];
}

- (NSString *)base64Encoding
{
    return [self base64EncodedStringWithOptions:0];
}

- (instancetype)initWithBase64Encoding:(NSString *)base64String
{
    return [self initWithBase64EncodedString:base64String options:NSDataBase64DecodingIgnoreUnknownCharacters];
}

@end

#pragma mark - NSUUID, NSArray, NSValue, NSRegularExpression, NSTimeZone, NSLocale, NSSortDescriptor, NSProcessInfo

@implementation NSUUID (DarlingPublicCompletions)

- (NSComparisonResult)compare:(NSUUID *)other
{
    uuid_t a, b;
    [self getUUIDBytes:a];
    [other getUUIDBytes:b];
    int r = memcmp(a, b, sizeof(uuid_t));
    return r < 0 ? NSOrderedAscending : r > 0 ? NSOrderedDescending : NSOrderedSame;
}

@end

@implementation NSArray (DarlingPublicCompletions)

- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error
{
    NSData *data = [NSData dataWithContentsOfURL:url options:0 error:error];
    id plist = data ? [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:NULL error:error] : nil;
    if (![plist isKindOfClass:[NSArray class]])
    {
        if (data && error && !*error)
            *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSPropertyListReadCorruptError userInfo:@{NSLocalizedDescriptionKey: @"The file is not a property list array."}];
        [self release];
        return nil;
    }
    return [self initWithArray:plist];
}

@end

@implementation NSValue (DarlingPublicCompletions)

+ (NSValue *)valueWithEdgeInsets:(NSEdgeInsets)insets
{
    return [NSValue valueWithBytes:&insets objCType:@encode(NSEdgeInsets)];
}

- (NSEdgeInsets)edgeInsetsValue
{
    NSEdgeInsets insets;
    [self getValue:&insets];
    return insets;
}

@end

@implementation NSRegularExpression (DarlingPublicCompletions)

// Documented: backslash and dollar sign are escaped, the two characters with special meaning in a template.
+ (NSString *)escapedTemplateForString:(NSString *)string
{
    NSMutableString *out = [NSMutableString stringWithCapacity:[string length]];
    for (NSUInteger i = 0; i < [string length]; i++)
    {
        unichar c = [string characterAtIndex:i];
        if (c == '\\' || c == '$')
            [out appendString:@"\\"];
        [out appendFormat:@"%C", c];
    }
    return out;
}

@end

@implementation NSSortDescriptor (DarlingPublicCompletions)

// A descriptor decoded with secure coding must be allowed before it evaluates; this implementation evaluates every
// descriptor, so allowing is already the state of affairs.
- (void)allowEvaluation
{
}

@end

@implementation NSProcessInfo (DarlingPublicCompletions)

- (NSString *)userName { return NSUserName(); }
- (NSString *)fullUserName { return NSFullUserName(); }
- (BOOL)isiOSAppOnVision { return NO; }

@end

#pragma mark - NSNumberFormatter

// State the formatter keeps for the caller. It is stored in the formatter's attribute dictionary under its own
// keys, as the other settings are, and is copied with the formatter; the string-producing paths do not consult it.
@implementation NSNumberFormatter (DarlingPublicCompletions)

#define DARLING_NF_OBJECT(getter, setter, key) \
- (id)getter { return _attributes[key]; } \
- (void)setter:(id)value { if (value) _attributes[key] = value; else [_attributes removeObjectForKey:key]; }

DARLING_NF_OBJECT(attributedStringForNil, setAttributedStringForNil, @"attributedStringForNil")
DARLING_NF_OBJECT(attributedStringForNotANumber, setAttributedStringForNotANumber, @"attributedStringForNotANumber")
DARLING_NF_OBJECT(attributedStringForZero, setAttributedStringForZero, @"attributedStringForZero")
DARLING_NF_OBJECT(roundingBehavior, setRoundingBehavior, @"roundingBehavior")
#undef DARLING_NF_OBJECT

- (NSFormattingContext)formattingContext
{
    return (NSFormattingContext)[_attributes[@"formattingContext"] integerValue];
}

- (void)setFormattingContext:(NSFormattingContext)context
{
    _attributes[@"formattingContext"] = @(context);
}

- (BOOL)isPartialStringValidationEnabled
{
    return [_attributes[@"partialStringValidationEnabled"] boolValue];
}

- (void)setPartialStringValidationEnabled:(BOOL)enabled
{
    _attributes[@"partialStringValidationEnabled"] = @(enabled);
}

- (NSUInteger)minimumGroupingDigits
{
    return [_attributes[@"minimumGroupingDigits"] unsignedIntegerValue];
}

- (void)setMinimumGroupingDigits:(NSUInteger)digits
{
    _attributes[@"minimumGroupingDigits"] = @(digits);
}

@end

#pragma mark - NSTimeZone, NSLocale

@implementation NSTimeZone (DarlingPublicCompletions)

// The version of the installed time zone database: the "+VERSION" file or the first comment line of tzdata.zi in the
// zoneinfo directory. nil when the installation carries neither.
+ (NSString *)timeZoneDataVersion
{
    NSString *dir = @"/usr/share/zoneinfo";
    NSString *version = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:@"+VERSION"] encoding:NSUTF8StringEncoding error:NULL];
    if (!version)
    {
        NSString *zi = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:@"tzdata.zi"] encoding:NSUTF8StringEncoding error:NULL];
        NSString *first = [[zi componentsSeparatedByString:@"\n"] firstObject];
        if ([first hasPrefix:@"# version "])
            version = [first substringFromIndex:[@"# version " length]];
    }
    return [version stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

@end

@implementation NSLocale (DarlingPublicCompletions)

- (NSString *)localizedStringForCalendarIdentifier:(NSString *)calendarIdentifier
{
    return [(NSString *)CFLocaleCopyDisplayNameForPropertyValue((CFLocaleRef)self, kCFLocaleCalendarIdentifier, (CFStringRef)calendarIdentifier) autorelease];
}

@end
