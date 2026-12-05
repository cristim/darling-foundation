// Public methods of NSBundle, NSUndoManager, NSProgress, NSUserDefaults, NSXMLParser, NSURL, NSURLComponents, NSDate,
// NSCalendarDate, NSDateFormatter, NSScanner, NSIndexPath, NSMutableData, NSByteCountFormatter, NSTask, NSRunLoop,
// NSProxy, NSFileManager, NSCoder, NSStream, NSOrthography and NSXMLNode that the public headers declare and that
// were missing. Behaviour follows the header documentation; deprecated methods are kept for existing callers.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

#pragma mark - NSBundle

@implementation NSBundle (DarlingPublicCompletions)

+ (NSURL *)URLForResource:(NSString *)name withExtension:(NSString *)ext subdirectory:(NSString *)subpath inBundleWithURL:(NSURL *)bundleURL
{
    return [[NSBundle bundleWithURL:bundleURL] URLForResource:name withExtension:ext subdirectory:subpath];
}

+ (NSArray *)URLsForResourcesWithExtension:(NSString *)ext subdirectory:(NSString *)subpath inBundleWithURL:(NSURL *)bundleURL
{
    return [[NSBundle bundleWithURL:bundleURL] URLsForResourcesWithExtension:ext subdirectory:subpath];
}

// The directory is the bundle (or plain resource directory) to look in.
+ (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext inDirectory:(NSString *)bundlePath
{
    return [[NSBundle bundleWithPath:bundlePath] pathForResource:name ofType:ext];
}

+ (NSArray *)preferredLocalizationsFromArray:(NSArray *)localizationsArray forPreferences:(NSArray *)preferencesArray
{
    return [(NSArray *)CFBundleCopyLocalizationsForPreferences((CFArrayRef)localizationsArray, (CFArrayRef)preferencesArray) autorelease];
}

- (NSAttributedString *)localizedAttributedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)tableName
{
    return [[[NSAttributedString alloc] initWithString:[self localizedStringForKey:key value:value table:tableName]] autorelease];
}

// Looks the key up in the table (Localizable.strings by default) of each given localization in order; the first
// localization that has the key wins. Without a hit the value is returned, or the key when the value is empty.
- (NSString *)localizedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)tableName localizations:(NSArray *)localizations
{
    NSString *table = [tableName length] ? tableName : @"Localizable";
    for (NSString *localization in localizations)
    {
        NSURL *url = [self URLForResource:table withExtension:@"strings" subdirectory:nil localization:localization];
        NSDictionary *strings = url ? [NSDictionary dictionaryWithContentsOfURL:url] : nil;
        NSString *found = strings[key];
        if (found)
            return found;
    }
    return [value length] ? value : key;
}

@end

#pragma mark - NSUndoManager

static char DarlingUndoDiscardableKey, DarlingUndoUserInfoKey, DarlingUndoNextDiscardableKey;

@interface NSUndoManager (DarlingActionState)
- (id)_darlingGroupForStack:(NSMutableArray *)stack;
@end

@implementation NSUndoManager (DarlingPublicCompletions)

- (NSUInteger)undoCount { return [_undoStack count]; }
- (NSUInteger)redoCount { return [_redoStack count]; }

// Action state lives on the undo group that holds the action: the group being recorded for the setters, the most
// recent group of the undo or redo stack for the queries.
- (id)_darlingGroupForStack:(NSMutableArray *)stack
{
    return [stack lastObject];
}

- (void)setActionIsDiscardable:(BOOL)discardable
{
    id group = _currentGroup ?: [_undoStack lastObject];
    if (group)
        objc_setAssociatedObject(group, &DarlingUndoDiscardableKey, @(discardable), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (BOOL)undoActionIsDiscardable
{
    return [objc_getAssociatedObject([_undoStack lastObject], &DarlingUndoDiscardableKey) boolValue];
}

- (BOOL)redoActionIsDiscardable
{
    return [objc_getAssociatedObject([_redoStack lastObject], &DarlingUndoDiscardableKey) boolValue];
}

- (void)setActionUserInfoValue:(id)value forKey:(NSString *)key
{
    id group = _currentGroup ?: [_undoStack lastObject];
    if (!group)
        return;
    NSMutableDictionary *info = objc_getAssociatedObject(group, &DarlingUndoUserInfoKey);
    if (!info)
    {
        info = [NSMutableDictionary dictionary];
        objc_setAssociatedObject(group, &DarlingUndoUserInfoKey, info, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (value)
        info[key] = value;
    else
        [info removeObjectForKey:key];
}

- (id)undoActionUserInfoValueForKey:(NSString *)key
{
    return [(NSDictionary *)objc_getAssociatedObject([_undoStack lastObject], &DarlingUndoUserInfoKey) objectForKey:key];
}

- (id)redoActionUserInfoValueForKey:(NSString *)key
{
    return [(NSDictionary *)objc_getAssociatedObject([_redoStack lastObject], &DarlingUndoUserInfoKey) objectForKey:key];
}

@end

#pragma mark - NSProgress

static NSMutableArray *DarlingPublishedProgress;
static NSMutableArray *DarlingProgressSubscribers;
static char DarlingProgressOldKey, DarlingProgressUnpublishKey;

@interface DarlingProgressSubscriber : NSObject
{
@public
    NSString *path;
    NSProgressUnpublishingHandler (^handler)(NSProgress *);
}
@end

@implementation DarlingProgressSubscriber
- (void)dealloc { [path release]; [handler release]; [super dealloc]; }
@end

static BOOL DarlingSubscriberMatches(DarlingProgressSubscriber *sub, NSProgress *progress)
{
    NSString *p = [[[progress fileURL] URLByStandardizingPath] path];
    return p && ([p isEqualToString:sub->path] || [p hasPrefix:[sub->path stringByAppendingString:@"/"]]);
}

static void DarlingDeliver(DarlingProgressSubscriber *sub, NSProgress *progress, BOOL old)
{
    objc_setAssociatedObject(progress, &DarlingProgressOldKey, @(old), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSProgressUnpublishingHandler unpublish = sub->handler(progress);
    if (unpublish)
    {
        NSMutableArray *list = objc_getAssociatedObject(progress, &DarlingProgressUnpublishKey);
        if (!list)
        {
            list = [NSMutableArray array];
            objc_setAssociatedObject(progress, &DarlingProgressUnpublishKey, list, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [list addObject:[[unpublish copy] autorelease]];
    }
}

// Publishing is delivered to the subscribers of this process: there is no system service to carry progress between
// processes, so only subscribers in the publishing process hear of it.
@implementation NSProgress (DarlingPublicCompletions)

- (BOOL)isOld
{
    return [objc_getAssociatedObject(self, &DarlingProgressOldKey) boolValue];
}

- (void)publish
{
    @synchronized([NSProgress class])
    {
        if (!DarlingPublishedProgress) DarlingPublishedProgress = [[NSMutableArray alloc] init];
        if ([DarlingPublishedProgress indexOfObjectIdenticalTo:self] != NSNotFound)
            return;
        [DarlingPublishedProgress addObject:self];
        for (DarlingProgressSubscriber *sub in [[DarlingProgressSubscribers copy] autorelease])
            if (DarlingSubscriberMatches(sub, self))
                DarlingDeliver(sub, self, NO);
    }
}

- (void)unpublish
{
    NSArray *handlers = nil;
    @synchronized([NSProgress class])
    {
        [DarlingPublishedProgress removeObjectIdenticalTo:self];
        handlers = [[objc_getAssociatedObject(self, &DarlingProgressUnpublishKey) copy] autorelease];
        objc_setAssociatedObject(self, &DarlingProgressUnpublishKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (NSProgressUnpublishingHandler h in handlers)
        h();
}

+ (id)addSubscriberForFileURL:(NSURL *)url withPublishingHandler:(NSProgressPublishingHandler)handler
{
    DarlingProgressSubscriber *sub = [[[DarlingProgressSubscriber alloc] init] autorelease];
    sub->path = [[[url URLByStandardizingPath] path] copy];
    sub->handler = [handler copy];
    @synchronized([NSProgress class])
    {
        if (!DarlingProgressSubscribers) DarlingProgressSubscribers = [[NSMutableArray alloc] init];
        [DarlingProgressSubscribers addObject:sub];
        for (NSProgress *progress in [[DarlingPublishedProgress copy] autorelease])
            if (DarlingSubscriberMatches(sub, progress))
                DarlingDeliver(sub, progress, YES);
    }
    return sub;
}

+ (void)removeSubscriber:(id)subscriber
{
    @synchronized([NSProgress class])
    {
        [DarlingProgressSubscribers removeObjectIdenticalTo:subscriber];
    }
}

@end

#pragma mark - NSUserDefaults, NSXMLParser

@implementation NSUserDefaults (DarlingPublicCompletions)

- (BOOL)objectIsForcedForKey:(NSString *)key
{
    return CFPreferencesAppValueIsForced((CFStringRef)key, kCFPreferencesCurrentApplication);
}

- (BOOL)objectIsForcedForKey:(NSString *)key inDomain:(NSString *)domain
{
    return CFPreferencesAppValueIsForced((CFStringRef)key, (CFStringRef)domain);
}

@end

static char DarlingXMLPolicyKey, DarlingXMLAllowedKey;

@implementation NSXMLParser (DarlingPublicCompletions)

// The stream is read to its end when the parser is created, then parsed as data.
- (instancetype)initWithStream:(NSInputStream *)stream
{
    NSMutableData *data = [NSMutableData data];
    [stream open];
    uint8_t buffer[4096];
    NSInteger n;
    while ((n = [stream read:buffer maxLength:sizeof(buffer)]) > 0)
        [data appendBytes:buffer length:(NSUInteger)n];
    [stream close];
    return [self initWithData:data];
}

// This parser never resolves external entities, which is the documented default policy (Never); the setting and
// the allowed URL set are kept for callers that read them back.
- (NSXMLParserExternalEntityResolvingPolicy)externalEntityResolvingPolicy
{
    return (NSXMLParserExternalEntityResolvingPolicy)[objc_getAssociatedObject(self, &DarlingXMLPolicyKey) unsignedIntegerValue];
}

- (void)setExternalEntityResolvingPolicy:(NSXMLParserExternalEntityResolvingPolicy)policy
{
    objc_setAssociatedObject(self, &DarlingXMLPolicyKey, @(policy), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (NSSet *)allowedExternalEntityURLs
{
    return objc_getAssociatedObject(self, &DarlingXMLAllowedKey);
}

- (void)setAllowedExternalEntityURLs:(NSSet *)urls
{
    objc_setAssociatedObject(self, &DarlingXMLAllowedKey, urls, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

@end

#pragma mark - NSURL, NSURLComponents

// Percent-encodes what is not valid in a URL string: every byte outside the unreserved, reserved and '%' characters,
// leaving existing %XX escapes alone.
static NSString *DarlingEncodeInvalidURLCharacters(NSString *string)
{
    const char *allowed = "-._~:/?#[]@!$&'()*+,;=";
    NSData *utf8 = [string dataUsingEncoding:NSUTF8StringEncoding];
    const uint8_t *b = [utf8 bytes];
    NSUInteger n = [utf8 length];
    NSMutableString *out = [NSMutableString stringWithCapacity:n];
    for (NSUInteger i = 0; i < n; i++)
    {
        uint8_t c = b[i];
        BOOL keep = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c < 128 && c != 0 && strchr(allowed, c));
        if (c == '%' && i + 2 < n && isxdigit(b[i + 1]) && isxdigit(b[i + 2]))
            keep = YES;
        if (keep)
            [out appendFormat:@"%c", c];
        else
            [out appendFormat:@"%%%02X", c];
    }
    return out;
}

@implementation NSURL (DarlingPublicCompletions)

+ (instancetype)URLWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [[[self alloc] initWithString:URLString encodingInvalidCharacters:encodingInvalidCharacters] autorelease];
}

- (instancetype)initWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [self initWithString:(encodingInvalidCharacters && URLString) ? DarlingEncodeInvalidURLCharacters(URLString) : URLString];
}

@end

@implementation NSURLComponents (DarlingPublicCompletions)

+ (instancetype)componentsWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [[[self alloc] initWithString:URLString encodingInvalidCharacters:encodingInvalidCharacters] autorelease];
}

- (instancetype)initWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [self initWithString:(encodingInvalidCharacters && URLString) ? DarlingEncodeInvalidURLCharacters(URLString) : URLString];
}

// The host as it appears in the URL string. Internationalized host names are not converted to Punycode here, so
// this equals the percent-encoded host.
- (NSString *)encodedHost
{
    return [self percentEncodedHost];
}

- (void)setEncodedHost:(NSString *)host
{
    [self setPercentEncodedHost:host];
}

@end

#pragma mark - NSDate, NSCalendarDate, NSDateFormatter

static NSString * const DarlingDefaultCalendarFormat = @"%Y-%m-%d %H:%M:%S %z";

static BOOL DarlingScanInt(NSString *s, NSUInteger *pos, NSUInteger maxDigits, NSInteger *out)
{
    NSUInteger i = *pos, digits = 0;
    NSInteger v = 0;
    while (i < [s length] && digits < maxDigits && [s characterAtIndex:i] >= '0' && [s characterAtIndex:i] <= '9')
    {
        v = v * 10 + ([s characterAtIndex:i] - '0');
        i++;
        digits++;
    }
    if (!digits)
        return NO;
    *pos = i;
    *out = v;
    return YES;
}

static BOOL DarlingScanName(NSString *s, NSUInteger *pos, NSArray *names, NSInteger *index)
{
    for (NSUInteger k = 0; k < [names count]; k++)
    {
        NSString *name = names[k];
        if ([s length] - *pos >= [name length] && [[s substringWithRange:NSMakeRange(*pos, [name length])] caseInsensitiveCompare:name] == NSOrderedSame)
        {
            *pos += [name length];
            *index = (NSInteger)k;
            return YES;
        }
    }
    return NO;
}

// Parses a string by an NSCalendarDate calendar format (%Y %y %m %d %e %H %I %M %S %F %p %b %B %a %A %j %z %Z %%).
// Whitespace in the format matches any run of whitespace. Fields the format does not name default to the current
// year, January, the 1st and midnight. The result is nil when the string does not match the whole format.
static NSCalendarDate *DarlingParseCalendarDate(NSString *string, NSString *format)
{
    NSArray *monthsLong = @[@"January", @"February", @"March", @"April", @"May", @"June", @"July", @"August", @"September", @"October", @"November", @"December"];
    NSArray *monthsShort = @[@"Jan", @"Feb", @"Mar", @"Apr", @"May", @"Jun", @"Jul", @"Aug", @"Sep", @"Oct", @"Nov", @"Dec"];
    NSArray *daysLong = @[@"Sunday", @"Monday", @"Tuesday", @"Wednesday", @"Thursday", @"Friday", @"Saturday"];
    NSArray *daysShort = @[@"Sun", @"Mon", @"Tue", @"Wed", @"Thu", @"Fri", @"Sat"];
    NSDateComponents *now = [[NSCalendar currentCalendar] components:NSCalendarUnitYear fromDate:[NSDate date]];
    NSInteger year = [now year], month = 1, day = 1, hour = 0, minute = 0, second = 0, millis = 0, dayOfYear = 0, pm = -1;
    NSTimeZone *zone = nil;
    NSUInteger pos = 0, len = [string length];
    for (NSUInteger f = 0; f < [format length]; f++)
    {
        unichar fc = [format characterAtIndex:f];
        if (fc == ' ' || fc == '\t' || fc == '\n')
        {
            while (pos < len && isspace((int)[string characterAtIndex:pos])) pos++;
            continue;
        }
        if (fc != '%')
        {
            if (pos >= len || [string characterAtIndex:pos] != fc) return nil;
            pos++;
            continue;
        }
        if (++f >= [format length]) return nil;
        unichar spec = [format characterAtIndex:f];
        NSInteger v = 0;
        switch (spec)
        {
            case '%': if (pos >= len || [string characterAtIndex:pos] != '%') return nil; pos++; break;
            case 'Y': if (!DarlingScanInt(string, &pos, 4, &year)) return nil; break;
            case 'y': if (!DarlingScanInt(string, &pos, 2, &v)) return nil; year = v < 70 ? 2000 + v : 1900 + v; break;
            case 'm': if (!DarlingScanInt(string, &pos, 2, &month)) return nil; break;
            case 'd': case 'e': while (pos < len && [string characterAtIndex:pos] == ' ') pos++; if (!DarlingScanInt(string, &pos, 2, &day)) return nil; break;
            case 'H': if (!DarlingScanInt(string, &pos, 2, &hour)) return nil; break;
            case 'I': if (!DarlingScanInt(string, &pos, 2, &hour)) return nil; break;
            case 'M': if (!DarlingScanInt(string, &pos, 2, &minute)) return nil; break;
            case 'S': if (!DarlingScanInt(string, &pos, 2, &second)) return nil; break;
            case 'F': if (!DarlingScanInt(string, &pos, 3, &millis)) return nil; break;
            case 'j': if (!DarlingScanInt(string, &pos, 3, &dayOfYear)) return nil; break;
            case 'p':
                if (!DarlingScanName(string, &pos, @[@"AM", @"PM"], &v)) return nil;
                pm = v;
                break;
            case 'B': if (!DarlingScanName(string, &pos, monthsLong, &v)) return nil; month = v + 1; break;
            case 'b': if (!DarlingScanName(string, &pos, monthsShort, &v)) return nil; month = v + 1; break;
            case 'A': if (!DarlingScanName(string, &pos, daysLong, &v)) return nil; break;
            case 'a': if (!DarlingScanName(string, &pos, daysShort, &v)) return nil; break;
            case 'z':
            {
                if (pos >= len) return nil;
                unichar sign = [string characterAtIndex:pos];
                if (sign != '+' && sign != '-') return nil;
                pos++;
                NSInteger hh, mm;
                if (!DarlingScanInt(string, &pos, 2, &hh) || !DarlingScanInt(string, &pos, 2, &mm)) return nil;
                zone = [NSTimeZone timeZoneForSecondsFromGMT:(sign == '-' ? -1 : 1) * (hh * 3600 + mm * 60)];
                break;
            }
            case 'Z':
            {
                NSUInteger start = pos;
                while (pos < len && isalpha((int)[string characterAtIndex:pos])) pos++;
                if (pos == start) return nil;
                zone = [NSTimeZone timeZoneWithAbbreviation:[string substringWithRange:NSMakeRange(start, pos - start)]];
                if (!zone) return nil;
                break;
            }
            default: return nil;
        }
    }
    if (pos != len)
        return nil;
    if (pm == 1 && hour < 12) hour += 12;
    if (pm == 0 && hour == 12) hour = 0;
    if (month < 1 || month > 12 || day < 1 || day > 31 || hour > 24 || minute > 59 || second > 60)
        return nil;
    if (!zone)
        zone = [NSTimeZone defaultTimeZone];
    NSCalendarDate *date;
    if (dayOfYear > 0)
        date = [[[NSCalendarDate alloc] initWithYear:year month:1 day:1 hour:hour minute:minute second:second timeZone:zone] autorelease];
    else
        date = [[[NSCalendarDate alloc] initWithYear:year month:(NSUInteger)month day:(NSUInteger)day hour:hour minute:minute second:second timeZone:zone] autorelease];
    if (dayOfYear > 0)
        date = [date dateByAddingYears:0 months:0 days:dayOfYear - 1 hours:0 minutes:0 seconds:0];
    return [[[NSCalendarDate alloc] initWithTimeIntervalSinceReferenceDate:[date timeIntervalSinceReferenceDate] + millis / 1000.0] autorelease];
}

@implementation NSDate (DarlingStringCompletions)

+ (instancetype)dateWithString:(NSString *)description
{
    return [[[self alloc] initWithString:description] autorelease];
}

// Documented format: "YYYY-MM-DD HH:MM:SS ±HHMM".
- (instancetype)initWithString:(NSString *)description
{
    NSCalendarDate *parsed = DarlingParseCalendarDate(description, DarlingDefaultCalendarFormat);
    if (!parsed)
    {
        [self release];
        return nil;
    }
    return [self initWithTimeIntervalSinceReferenceDate:[parsed timeIntervalSinceReferenceDate]];
}

- (NSCalendarDate *)dateWithCalendarFormat:(NSString *)format timeZone:(NSTimeZone *)aTimeZone
{
    NSCalendarDate *date = [[[NSCalendarDate alloc] initWithTimeIntervalSinceReferenceDate:[self timeIntervalSinceReferenceDate]] autorelease];
    [date setCalendarFormat:format ?: DarlingDefaultCalendarFormat];
    [date setTimeZone:aTimeZone ?: [NSTimeZone defaultTimeZone]];
    return date;
}

- (NSString *)descriptionWithCalendarFormat:(NSString *)format timeZone:(NSTimeZone *)aTimeZone locale:(id)locale
{
    return [[self dateWithCalendarFormat:format timeZone:aTimeZone] descriptionWithCalendarFormat:format locale:locale];
}

// A natural-language date is recognised in a small set: today, tomorrow, yesterday, now, and the ISO, US and
// calendar-format spellings the string parser understands. Anything else gives nil.
+ (instancetype)dateWithNaturalLanguageString:(NSString *)string locale:(id)locale
{
    NSString *s = [[string stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] lowercaseString];
    NSCalendar *cal = [NSCalendar currentCalendar];
    if ([s isEqualToString:@"now"])
        return [self date];
    if ([s isEqualToString:@"today"])
        return [cal startOfDayForDate:[NSDate date]];
    if ([s isEqualToString:@"tomorrow"])
        return [cal dateByAddingUnit:NSCalendarUnitDay value:1 toDate:[cal startOfDayForDate:[NSDate date]] options:0];
    if ([s isEqualToString:@"yesterday"])
        return [cal dateByAddingUnit:NSCalendarUnitDay value:-1 toDate:[cal startOfDayForDate:[NSDate date]] options:0];
    for (NSString *format in @[DarlingDefaultCalendarFormat, @"%Y-%m-%d %H:%M:%S", @"%Y-%m-%d %H:%M", @"%Y-%m-%d", @"%m/%d/%Y %H:%M:%S", @"%m/%d/%Y", @"%B %d, %Y", @"%b %d, %Y", @"%d %B %Y", @"%d %b %Y"])
    {
        NSCalendarDate *parsed = DarlingParseCalendarDate(string, format);
        if (parsed)
            return [self dateWithTimeIntervalSinceReferenceDate:[parsed timeIntervalSinceReferenceDate]];
    }
    return nil;
}

+ (instancetype)dateWithNaturalLanguageString:(NSString *)string
{
    return [self dateWithNaturalLanguageString:string locale:nil];
}

@end

@implementation NSCalendarDate (DarlingStringCompletions)

+ (instancetype)dateWithString:(NSString *)description calendarFormat:(NSString *)format
{
    return [[[self alloc] initWithString:description calendarFormat:format] autorelease];
}

+ (instancetype)dateWithString:(NSString *)description calendarFormat:(NSString *)format locale:(id)locale
{
    return [[[self alloc] initWithString:description calendarFormat:format locale:locale] autorelease];
}

- (instancetype)initWithString:(NSString *)description
{
    return [self initWithString:description calendarFormat:DarlingDefaultCalendarFormat locale:nil];
}

- (instancetype)initWithString:(NSString *)description calendarFormat:(NSString *)format
{
    return [self initWithString:description calendarFormat:format locale:nil];
}

- (instancetype)initWithString:(NSString *)description calendarFormat:(NSString *)format locale:(id)locale
{
    NSCalendarDate *parsed = DarlingParseCalendarDate(description, format ?: DarlingDefaultCalendarFormat);
    if (!parsed)
    {
        [self release];
        return nil;
    }
    self = [self initWithTimeIntervalSinceReferenceDate:[parsed timeIntervalSinceReferenceDate]];
    [self setTimeZone:[parsed timeZone]];
    [self setCalendarFormat:format ?: DarlingDefaultCalendarFormat];
    return self;
}

// The calendar difference from the argument to the receiver, split into the units asked for.
- (void)years:(NSInteger *)yp months:(NSInteger *)mop days:(NSInteger *)dp hours:(NSInteger *)hp minutes:(NSInteger *)mip seconds:(NSInteger *)sp sinceDate:(NSCalendarDate *)date
{
    NSCalendar *cal = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
    [cal setTimeZone:[self timeZone]];
    NSDateComponents *c = [cal components:(NSCalendarUnitYear | NSCalendarUnitMonth | NSCalendarUnitDay | NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond) fromDate:date toDate:self options:0];
    if (yp) *yp = [c year];
    if (mop) *mop = [c month];
    if (dp) *dp = [c day];
    if (hp) *hp = [c hour];
    if (mip) *mip = [c minute];
    if (sp) *sp = [c second];
}

@end

@implementation NSDateFormatter (DarlingPublicCompletions)

- (instancetype)initWithDateFormat:(NSString *)format allowNaturalLanguage:(BOOL)flag
{
    self = [self init];
    if (self)
    {
        [self setDateFormat:format];
        _attributes[@"allowsNaturalLanguage"] = @(flag);
    }
    return self;
}

- (BOOL)allowsNaturalLanguage
{
    return [_attributes[@"allowsNaturalLanguage"] boolValue];
}

@end

#pragma mark - NSScanner, NSIndexPath, NSMutableData, NSOrthography

@implementation NSScanner (DarlingHexFloatCompletions)

// Scans a hexadecimal floating-point number, with or without the 0x prefix, after the characters to be skipped.
- (BOOL)_darlingScanHexDouble:(double *)result
{
    NSString *s = [self string];
    NSUInteger loc = [self scanLocation];
    NSCharacterSet *skip = [self charactersToBeSkipped];
    while (loc < [s length] && [skip characterIsMember:[s characterAtIndex:loc]])
        loc++;
    NSString *rest = [s substringFromIndex:loc];
    if ([rest length] > 128)
        rest = [rest substringToIndex:128];
    NSUInteger signLength = ([rest hasPrefix:@"-"] || [rest hasPrefix:@"+"]) ? 1 : 0;
    NSString *body = [rest substringFromIndex:signLength];
    BOOL prefixed = [body hasPrefix:@"0x"] || [body hasPrefix:@"0X"];
    NSString *candidate = prefixed ? rest : [NSString stringWithFormat:@"%@0x%@", [rest substringToIndex:signLength], body];
    const char *c = [candidate UTF8String];
    char *end = NULL;
    double v = strtod(c, &end);
    size_t used = (size_t)(end - c);
    size_t digitsStart = signLength + 2;
    if (end == c || used <= digitsStart || !isxdigit((unsigned char)c[digitsStart] == '.' ? c[digitsStart + 1] : c[digitsStart]))
        return NO;
    if (result)
        *result = v;
    [self setScanLocation:loc + used - (prefixed ? 0 : 2)];
    return YES;
}

- (BOOL)scanHexDouble:(double *)result
{
    return [self _darlingScanHexDouble:result];
}

- (BOOL)scanHexFloat:(float *)result
{
    double d;
    if (![self _darlingScanHexDouble:&d])
        return NO;
    if (result)
        *result = (float)d;
    return YES;
}

@end

@implementation NSIndexPath (DarlingPublicCompletions)

- (void)getIndexes:(NSUInteger *)indexes range:(NSRange)positionRange
{
    for (NSUInteger i = 0; i < positionRange.length; i++)
        indexes[i] = [self indexAtPosition:positionRange.location + i];
}

@end

@implementation NSMutableData (DarlingPublicCompletions)

- (BOOL)compressUsingAlgorithm:(NSDataCompressionAlgorithm)algorithm error:(NSError **)error
{
    NSData *result = [self compressedDataUsingAlgorithm:algorithm error:error];
    if (!result)
        return NO;
    [self setData:result];
    return YES;
}

- (BOOL)decompressUsingAlgorithm:(NSDataCompressionAlgorithm)algorithm error:(NSError **)error
{
    NSData *result = [self decompressedDataUsingAlgorithm:algorithm error:error];
    if (!result)
        return NO;
    [self setData:result];
    return YES;
}

@end

@implementation NSOrthography (DarlingPublicCompletions)

// The dominant script by language, for the languages with a single dominant script; Latin otherwise.
+ (instancetype)defaultOrthographyForLanguage:(NSString *)language
{
    NSString *code = [[[language componentsSeparatedByString:@"-"] firstObject] lowercaseString];
    NSDictionary *scripts = @{@"ru": @"Cyrl", @"uk": @"Cyrl", @"bg": @"Cyrl", @"sr": @"Cyrl", @"mk": @"Cyrl", @"be": @"Cyrl",
        @"ar": @"Arab", @"fa": @"Arab", @"ur": @"Arab", @"he": @"Hebr", @"el": @"Grek", @"zh": @"Hans", @"ja": @"Jpan",
        @"ko": @"Kore", @"hi": @"Deva", @"th": @"Thai", @"bn": @"Beng", @"ta": @"Taml", @"ka": @"Geor", @"hy": @"Armn"};
    NSString *script = scripts[code] ?: @"Latn";
    return [self orthographyWithDominantScript:script languageMap:@{script: @[language]}];
}

@end

#pragma mark - NSByteCountFormatter, NSTask, NSRunLoop, NSProxy, NSFileManager, NSCoder, NSStream

static char DarlingTaskRequirementKey, DarlingCoderErrorKey;

@implementation NSTask (DarlingPublicCompletions)

// A code requirement the launched executable has to satisfy. There is no code signing check on launch here, so the
// value is kept for callers that read it back.
- (NSData *)launchRequirementData
{
    return objc_getAssociatedObject(self, &DarlingTaskRequirementKey);
}

- (void)setLaunchRequirementData:(NSData *)data
{
    objc_setAssociatedObject(self, &DarlingTaskRequirementKey, data, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

@end

@implementation NSRunLoop (DarlingPublicCompletions)

// Documented as having no effect on the receiver's behavior in current systems.
- (void)configureAsServer
{
}

@end

@implementation NSProxy (DarlingPublicCompletions)

// Garbage collection no longer exists; the method is declared for source compatibility and does nothing.
- (void)finalize
{
}

@end

@implementation NSFileManager (DarlingPublicCompletions)

// iCloud, file providers and volume unmounting have no counterpart behind this Foundation: the completion handler gets
// an NSFeatureUnsupportedError.
static NSError *DarlingUnsupportedFileManagerFeature(NSString *what)
{
    return [NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"%@ is not supported.", what]}];
}

- (void)fetchLatestRemoteVersionOfItemAtURL:(NSURL *)url completionHandler:(void (^)(NSFileVersion *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"Fetching remote file versions"));
}

- (void)getFileProviderServicesForItemAtURL:(NSURL *)url completionHandler:(void (^)(NSDictionary *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"File provider services"));
}

- (void)pauseSyncForUbiquitousItemAtURL:(NSURL *)url completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Ubiquitous item sync"));
}

- (void)resumeSyncForUbiquitousItemAtURL:(NSURL *)url withBehavior:(NSFileManagerResumeSyncBehavior)behavior completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Ubiquitous item sync"));
}

- (void)uploadLocalVersionOfUbiquitousItemAtURL:(NSURL *)url withConflictResolutionPolicy:(NSFileManagerUploadLocalVersionConflictPolicy)policy completionHandler:(void (^)(NSFileVersion *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"Uploading ubiquitous item versions"));
}

- (void)unmountVolumeAtURL:(NSURL *)url options:(NSFileManagerUnmountOptions)mask completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Unmounting volumes"));
}

@end

@implementation NSCoder (DarlingPublicCompletions)

// Defaults for coders that do not track failures themselves (NSKeyedUnarchiver overrides all of them): the first
// error is recorded and returned by -error; decoding failures raise.
- (NSDecodingFailurePolicy)decodingFailurePolicy
{
    return NSDecodingFailurePolicyRaiseException;
}

- (NSError *)error
{
    return objc_getAssociatedObject(self, &DarlingCoderErrorKey);
}

- (void)failWithError:(NSError *)error
{
    if (objc_getAssociatedObject(self, &DarlingCoderErrorKey) == nil && error != nil)
        objc_setAssociatedObject(self, &DarlingCoderErrorKey, error, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (const void *)decodeBytesWithMinimumLength:(NSUInteger)length
{
    NSUInteger actual = 0;
    const void *bytes = [self decodeBytesWithReturnedLength:&actual];
    if (bytes != NULL && actual < length)
    {
        [self failWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSCoderReadCorruptError userInfo:@{NSLocalizedDescriptionKey: @"The decoded bytes are shorter than the minimum length."}]];
        return NULL;
    }
    return bytes;
}

- (const uint8_t *)decodeBytesForKey:(NSString *)key minimumLength:(NSUInteger)length
{
    NSUInteger actual = 0;
    const uint8_t *bytes = [self decodeBytesForKey:key returnedLength:&actual];
    if (bytes != NULL && actual < length)
    {
        [self failWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSCoderReadCorruptError userInfo:@{NSLocalizedDescriptionKey: @"The decoded bytes are shorter than the minimum length."}]];
        return NULL;
    }
    return bytes;
}

// The NeXT archiver object calls are the plain object calls of this coder.
- (id)decodeNXObject
{
    return [self decodeObject];
}

- (void)encodeNXObject:(id)object
{
    [self encodeObject:object];
}

- (void)encodePropertyList:(id)plist
{
    [self encodeObject:plist];
}

@end

@implementation NSStream (DarlingPublicCompletions)

// CFStreamCreateBoundPair is looked up at run time: some CoreFoundation/CFNetwork builds do not export it, and a
// missing symbol must raise here rather than abort the process at first call.
+ (void)getBoundStreamsWithBufferSize:(NSUInteger)bufferSize inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    typedef void (*CreateBoundPair)(CFAllocatorRef, CFReadStreamRef *, CFWriteStreamRef *, CFIndex);
    CreateBoundPair create = (CreateBoundPair)dlsym(RTLD_DEFAULT, "CFStreamCreateBoundPair");
    if (create == NULL)
        [NSException raise:NSInternalInconsistencyException format:@"+[NSStream getBoundStreamsWithBufferSize:inputStream:outputStream:]: CFStreamCreateBoundPair is not available"];
    CFReadStreamRef read = NULL;
    CFWriteStreamRef write = NULL;
    create(kCFAllocatorDefault, &read, &write, (CFIndex)bufferSize);
    if (inputStream) *inputStream = [(NSInputStream *)read autorelease]; else if (read) CFRelease(read);
    if (outputStream) *outputStream = [(NSOutputStream *)write autorelease]; else if (write) CFRelease(write);
}

+ (void)getStreamsToHostWithName:(NSString *)hostname port:(NSInteger)port inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    CFReadStreamRef read = NULL;
    CFWriteStreamRef write = NULL;
    CFStreamCreatePairWithSocketToHost(kCFAllocatorDefault, (CFStringRef)hostname, (UInt32)port, inputStream ? &read : NULL, outputStream ? &write : NULL);
    if (inputStream) *inputStream = [(NSInputStream *)read autorelease];
    if (outputStream) *outputStream = [(NSOutputStream *)write autorelease];
}

+ (void)getStreamsToHost:(NSHost *)host port:(NSInteger)port inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    [self getStreamsToHostWithName:([host name] ?: [host address]) port:port inputStream:inputStream outputStream:outputStream];
}

@end
