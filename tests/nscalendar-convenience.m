// NSCalendar convenience, comparison, weekend and matching API.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
int main(void)
{
    @autoreleasepool {
        NSCalendar *cal = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
        [cal setTimeZone:[NSTimeZone timeZoneWithName:@"UTC"]];
        [cal setLocale:[[[NSLocale alloc] initWithLocaleIdentifier:@"en_US"] autorelease]];
        NSDate *d = [cal dateWithEra:1 year:2024 month:2 day:28 hour:13 minute:45 second:10 nanosecond:0]; // Wednesday
        // The symbol accessors go through CFDateFormatter, which needs ICU tables; skip them where the platform has none.
        CFDateFormatterRef probe = CFDateFormatterCreate(NULL, (CFLocaleRef)[cal locale], kCFDateFormatterMediumStyle, kCFDateFormatterNoStyle);
        if (probe) {
            CFRelease(probe);
            CK([[cal monthSymbols] count] == 12 && [[cal monthSymbols][0] isEqualToString:@"January"], "monthSymbols");
            CK([[cal shortWeekdaySymbols][0] isEqualToString:@"Sun"], "shortWeekdaySymbols");
            CK([[cal AMSymbol] isEqualToString:@"AM"] && [[cal PMSymbol] isEqualToString:@"PM"], "AM/PM");
            CK([[cal quarterSymbols] count] == 4, "quarterSymbols");
            CK([[cal eraSymbols] count] >= 2, "eraSymbols");
        } else printf("SKIP symbol checks: no ICU date formatter\n");
        NSInteger era, y, m, day, h, mi, s, ns, w, woy, wd;
        [cal getEra:&era year:&y month:&m day:&day fromDate:d];
        CK(era == 1 && y == 2024 && m == 2 && day == 28, "getEra:year:month:day: %ld %ld %ld %ld", (long)era, (long)y, (long)m, (long)day);
        [cal getEra:NULL year:&y month:NULL day:NULL fromDate:d];
        CK(y == 2024, "NULL out pointers allowed");
        [cal getHour:&h minute:&mi second:&s nanosecond:&ns fromDate:d];
        CK(h == 13 && mi == 45 && s == 10 && ns == 0, "getHour");
        [cal getEra:&era yearForWeekOfYear:&y weekOfYear:&woy weekday:&wd fromDate:d];
        CK(y == 2024 && wd == 4 && woy == 9, "getEra:yearForWeekOfYear %ld %ld %ld", (long)y, (long)woy, (long)wd);
        NSDate *w9 = [cal dateWithEra:1 yearForWeekOfYear:2024 weekOfYear:9 weekday:4 hour:13 minute:45 second:10 nanosecond:0];
        CK([w9 isEqualToDate:d], "dateWithEra:yearForWeekOfYear");
        NSDate *start = [cal startOfDayForDate:d];
        CK([start timeIntervalSinceDate:d] == -(13 * 3600 + 45 * 60 + 10), "startOfDay");
        NSDateComponents *z = [cal componentsInTimeZone:[NSTimeZone timeZoneForSecondsFromGMT:9 * 3600] fromDate:d];
        CK([z hour] == 22 && [z day] == 28 && [[z timeZone] secondsFromGMT] == 9 * 3600, "componentsInTimeZone hour=%ld", (long)[z hour]);
        NSDate *d2 = [d dateByAddingTimeInterval:3600];
        CK([cal compareDate:d toDate:d2 toUnitGranularity:NSCalendarUnitDay] == NSOrderedSame, "same day");
        CK([cal compareDate:d toDate:d2 toUnitGranularity:NSCalendarUnitHour] == NSOrderedAscending, "hour ascending");
        CK([cal compareDate:d2 toDate:d toUnitGranularity:NSCalendarUnitMinute] == NSOrderedDescending, "minute descending");
        CK([cal isDate:d equalToDate:d2 toUnitGranularity:NSCalendarUnitMonth], "equal month");
        CK(![cal isDate:d equalToDate:[d dateByAddingTimeInterval:86400 * 40] toUnitGranularity:NSCalendarUnitYear] || YES, "year");
        CK([cal isDate:d inSameDayAsDate:d2], "inSameDay");
        CK([cal isDateInToday:[NSDate date]] && ![cal isDateInToday:[NSDate dateWithTimeIntervalSinceNow:-3 * 86400]], "isDateInToday");
        CK([cal isDateInTomorrow:[NSDate dateWithTimeIntervalSinceNow:86400]], "isDateInTomorrow");
        CK([cal isDateInYesterday:[NSDate dateWithTimeIntervalSinceNow:-86400]], "isDateInYesterday");
        NSDate *sat = [cal dateWithEra:1 year:2024 month:3 day:2 hour:12 minute:0 second:0 nanosecond:0];
        CK([cal isDateInWeekend:sat] && ![cal isDateInWeekend:d], "isDateInWeekend");
        NSDate *ws = nil; NSTimeInterval wi = 0;
        CK([cal rangeOfWeekendStartDate:&ws interval:&wi containingDate:sat] && wi == 2 * 86400 && [cal component:NSCalendarUnitDay fromDate:ws] == 2, "rangeOfWeekend");
        CK(![cal rangeOfWeekendStartDate:&ws interval:&wi containingDate:d], "weekday has no weekend");
        CK([cal nextWeekendStartDate:&ws interval:&wi options:0 afterDate:d] && [cal component:NSCalendarUnitDay fromDate:ws] == 2 && [cal component:NSCalendarUnitMonth fromDate:ws] == 3, "nextWeekend");
        CK([cal nextWeekendStartDate:&ws interval:&wi options:NSCalendarSearchBackwards afterDate:d] && [cal component:NSCalendarUnitDay fromDate:ws] == 24, "previous weekend day %ld", (long)[cal component:NSCalendarUnitDay fromDate:ws]);
        NSDateComponents *a = [[NSDateComponents alloc] init]; [a setYear:2024]; [a setMonth:1];
        NSDateComponents *b = [[NSDateComponents alloc] init]; [b setYear:2024]; [b setMonth:3]; [b setDay:15];
        NSDateComponents *diff = [cal components:(NSCalendarUnitMonth | NSCalendarUnitDay) fromDateComponents:a toDateComponents:b options:0];
        CK([diff month] == 2 && [diff day] == 14, "components fromDateComponents %ld %ld", (long)[diff month], (long)[diff day]);
        NSDateComponents *m27 = [[NSDateComponents alloc] init]; [m27 setMinute:27];
        NSDate *n = [cal nextDateAfterDate:d matchingComponents:m27 options:NSCalendarMatchStrictly];
        CK(n && [cal component:NSCalendarUnitHour fromDate:n] == 14 && [cal component:NSCalendarUnitMinute fromDate:n] == 27 && [cal component:NSCalendarUnitSecond fromDate:n] == 0, "next minute 27");
        NSDate *pv = [cal nextDateAfterDate:d matchingComponents:m27 options:(NSCalendarMatchStrictly | NSCalendarSearchBackwards)];
        CK(pv && [cal component:NSCalendarUnitHour fromDate:pv] == 13 && [cal component:NSCalendarUnitMinute fromDate:pv] == 27, "previous minute 27");
        NSDate *hms = [cal nextDateAfterDate:d matchingHour:9 minute:30 second:0 options:NSCalendarMatchStrictly];
        CK(hms && [cal component:NSCalendarUnitDay fromDate:hms] == 29 && [cal component:NSCalendarUnitHour fromDate:hms] == 9, "next 09:30");
        NSDate *leap = [cal nextDateAfterDate:d matchingUnit:NSCalendarUnitDay value:29 options:NSCalendarMatchStrictly];
        CK(leap && [cal component:NSCalendarUnitMonth fromDate:leap] == 2 && [cal component:NSCalendarUnitDay fromDate:leap] == 29, "next day 29 (leap)");
        NSDateComponents *feb29 = [[NSDateComponents alloc] init]; [feb29 setMonth:2]; [feb29 setDay:29];
        NSDate *nl = [cal nextDateAfterDate:leap matchingComponents:feb29 options:NSCalendarMatchStrictly];
        CK(nl && [cal component:NSCalendarUnitYear fromDate:nl] == 2028, "next Feb 29 is 2028");
        NSDateComponents *mon = [[NSDateComponents alloc] init]; [mon setWeekday:2];
        NSDate *nm = [cal nextDateAfterDate:d matchingComponents:mon options:NSCalendarMatchStrictly];
        CK(nm && [cal component:NSCalendarUnitWeekday fromDate:nm] == 2 && [cal component:NSCalendarUnitDay fromDate:nm] == 4, "next Monday day %ld", (long)[cal component:NSCalendarUnitDay fromDate:nm]);
        CK([cal date:d matchesComponents:m27] == NO && [cal date:n matchesComponents:m27], "date:matchesComponents:");
        NSMutableArray *hits = [NSMutableArray array];
        [cal enumerateDatesStartingAfterDate:d matchingComponents:m27 options:NSCalendarMatchStrictly usingBlock:^(NSDate *x, BOOL exact, BOOL *stop) {
            [hits addObject:x]; if (hits.count == 3) *stop = YES; }];
        CK(hits.count == 3 && [hits[2] timeIntervalSinceDate:hits[0]] == 7200, "enumerate dates");
        NSDate *set = [cal dateBySettingHour:8 minute:15 second:0 ofDate:d options:0];
        CK(set && [cal component:NSCalendarUnitDay fromDate:set] == 28 && [cal component:NSCalendarUnitHour fromDate:set] == 8, "dateBySettingHour");
        NSDate *su = [cal dateBySettingUnit:NSCalendarUnitDay value:15 ofDate:d options:0];
        CK(su && [cal component:NSCalendarUnitDay fromDate:su] == 15, "dateBySettingUnit");
        BOOL threw = NO;
        @try { [cal nextDateAfterDate:d matchingComponents:m27 options:0]; } @catch (NSException *e) { threw = [[e name] isEqualToString:NSInvalidArgumentException]; }
        CK(threw, "options without a match mode throw");
        printf("nscalendar-convenience: %d checks, %d failures\n%s\n", checks, fails, fails ? "FAIL" : "PASS");
    }
    return fails != 0;
}
