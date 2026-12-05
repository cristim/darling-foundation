/*
 This file is part of Darling.

 Copyright (C) 2026 Darling Team

 Darling is free software: you can redistribute it and/or modify
 it under the terms of the GNU General Public License as published by
 the Free Software Foundation, either version 3 of the License, or
 (at your option) any later version.

 Darling is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General Public License
 along with Darling.  If not, see <http://www.gnu.org/licenses/>.
*/

// The deprecated string based NSDate, NSCalendarDate and NSDateFormatter methods (dateWithString:, calendar formats,
// natural language strings), from the public headers and documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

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

// QUIRK: natural-language parsing is not implemented in general (evidence tier: inference, the documentation does not
// list the phrases); a natural-language date is recognised in a small set: today, tomorrow, yesterday, now, and the ISO, US and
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
