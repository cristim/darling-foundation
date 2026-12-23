#import <Foundation/NSMeasurementFormatter.h>
#import <Foundation/NSCoder.h>
#import <Foundation/NSData.h>
#import <Foundation/NSLocale.h>
#import <Foundation/NSMeasurement.h>
#import <Foundation/NSNumberFormatter.h>
#import <Foundation/NSString.h>
#import <Foundation/NSUnit.h>
#import <Foundation/NSUnitConverter.h>
#import <Foundation/NSValue.h>
#include <objc/runtime.h>
#include <unicode/uameasureformat.h>
#include <unicode/unum.h>
#import "NSMeasurementFormatterRules.h"

// A number formatter in decimal style, which is what a measurement formatter starts with.
static NSNumberFormatter *newDefaultNumberFormatter(NSLocale *locale)
{
    NSNumberFormatter *formatter = [[NSNumberFormatter alloc] init];
    [formatter setLocale:locale];
    [formatter setNumberStyle:NSNumberFormatterDecimalStyle];
    return formatter;
}

static NSUnit *unitNamed(const char *className, const char *name)
{
    return [objc_getClass(className) performSelector:sel_registerName(name)];
}

static NSUnit *unitAtIndex(NSUInteger i)
{
    return unitNamed(NSMFUnits[i].className, NSMFUnits[i].name);
}

// The index in NSMFUnits of a predefined unit, or NSNotFound.
static NSUInteger indexOfUnit(NSUnit *unit)
{
    for (NSUInteger i = 0; i < NSMF_UNIT_COUNT; i++)
    {
        if ([unit isKindOfClass:objc_getClass(NSMFUnits[i].className)] && [unit isEqual:unitAtIndex(i)])
        {
            return i;
        }
    }
    return NSNotFound;
}

// The first row for an ICU unit, or NSNotFound.
static NSUInteger indexOfMeasureUnit(UAMeasureUnit measureUnit)
{
    for (NSUInteger i = 0; i < NSMF_UNIT_COUNT; i++)
    {
        if (NSMFUnits[i].unit == measureUnit)
        {
            return i;
        }
    }
    return NSNotFound;
}

// Runs an ICU function that writes a string, again with a larger buffer if the first is too small.
#define ICU_STRING(result, call) \
    do \
    { \
        int32_t capacity = 128, length = 0; \
        UErrorCode status; \
        NSMutableData *data; \
        do \
        { \
            data = [NSMutableData dataWithLength:capacity * sizeof(UChar)]; \
            UChar *buffer = [data mutableBytes]; \
            status = U_ZERO_ERROR; \
            length = (call); \
            capacity = length + 1; \
        } while (status == U_BUFFER_OVERFLOW_ERROR); \
        result = U_SUCCESS(status) ? [NSString stringWithCharacters:[data bytes] length:length] : nil; \
    } while (0)

@implementation NSMeasurementFormatter

+ (BOOL)supportsSecureCoding
{
    return YES;
}

- (instancetype)init
{
    self = [super init];
    if (self != nil)
    {
        _unitStyle = NSFormattingUnitStyleMedium;
        _locale = [[NSLocale currentLocale] copy];
        _numberFormatter = newDefaultNumberFormatter(_locale);
    }
    return self;
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    self = [self init];
    if (self != nil)
    {
        _unitOptions = [coder decodeIntegerForKey:@"NS.unitOptions"];
        _unitStyle = [coder decodeIntegerForKey:@"NS.unitStyle"];
        [self setLocale:[coder decodeObjectOfClass:[NSLocale class] forKey:@"NS.locale"]];
        [self setNumberFormatter:[coder decodeObjectOfClass:[NSNumberFormatter class] forKey:@"NS.numberFormatter"]];
    }
    return self;
}

// The keys are Darling's own: the archive is not meant to be read by macOS. A secure archive raises, as on
// macOS, because NSNumberFormatter does not support secure coding.
- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeInteger:_unitOptions forKey:@"NS.unitOptions"];
    [coder encodeInteger:_unitStyle forKey:@"NS.unitStyle"];
    [coder encodeObject:_locale forKey:@"NS.locale"];
    [coder encodeObject:_numberFormatter forKey:@"NS.numberFormatter"];
}

- (void)dealloc
{
    [_locale release];
    [_numberFormatter release];
    [super dealloc];
}

- (NSLocale *)locale
{
    return _locale;
}

// Setting the locale also replaces the number formatter by a default one, as on macOS.
- (void)setLocale:(NSLocale *)locale
{
    NSLocale *old = _locale;
    _locale = [locale ?: [NSLocale currentLocale] copy];
    [old release];
    [self setNumberFormatter:nil];
}

- (NSNumberFormatter *)numberFormatter
{
    return _numberFormatter;
}

- (void)setNumberFormatter:(NSNumberFormatter *)numberFormatter
{
    NSNumberFormatter *old = _numberFormatter;
    _numberFormatter = numberFormatter != nil ? [numberFormatter copy] : newDefaultNumberFormatter(_locale);
    [old release];
}

- (id)copyWithZone:(NSZone *)zone
{
    NSMeasurementFormatter *copy = [[[self class] allocWithZone:zone] init];
    copy->_unitOptions = _unitOptions;
    copy->_unitStyle = _unitStyle;
    [copy setLocale:_locale];
    // Not through the setter: on macOS a copy shares the number formatter.
    [copy->_numberFormatter release];
    copy->_numberFormatter = [_numberFormatter retain];
    return copy;
}

// Converts to the unit that is shown without NSMeasurementFormatterUnitOptionsProvidedUnit and sets `row` to
// its entry in NSMFUnits. Returns nil if neither the unit nor its dimension's base unit has an ICU name. `scales` is
// set to NO when the locale prefers two units together, as stone and pound: then macOS does not scale either.
- (NSMeasurement *)_measurementInPreferredUnit:(NSMeasurement *)measurement row:(NSUInteger *)row scales:(BOOL *)scales
{
    NSUnit *unit = [measurement unit];
    if (![unit isKindOfClass:[NSDimension class]])
    {
        return measurement;
    }
    NSUInteger base = indexOfUnit([[unit class] baseUnit]);
    NSUInteger shown = *row != NSNotFound ? *row : base;
    if (shown == NSNotFound)
    {
        return nil;
    }
    for (NSUInteger i = 0; i < NSMF_CATEGORY_COUNT; i++)
    {
        if (![unit isKindOfClass:objc_getClass(NSMFCategories[i].className)])
        {
            continue;
        }
        UAMeasureUnit preferred;
        *scales = NSMFPreferredUnit(&NSMFCategories[i], [[_locale localeIdentifier] UTF8String], &preferred) != 0;
        if (*scales)
        {
            // NSUnit has no liters per kilometer, which some regions prefer
            NSUInteger found = indexOfMeasureUnit(preferred);
            shown = found != NSNotFound ? found : base;
        }
    }
    if (shown == *row)
    {
        return measurement;
    }
    *row = shown;
    return [measurement measurementByConvertingToUnit:unitAtIndex(shown)];
}

- (NSMeasurement *)_measurementInNaturalUnit:(NSMeasurement *)measurement row:(NSUInteger *)row
{
    if (*row == NSNotFound)
    {
        return measurement;
    }
    const char *className = NSMFUnits[*row].className;
    double baseValue = [[measurement measurementByConvertingToUnit:[objc_getClass(className) baseUnit]] doubleValue];
    const char *natural = NSMFNaturalUnit(className, NSMFUnits[*row].name, baseValue);
    NSUnit *unit = unitNamed(className, natural);
    // some have no ICU name and are shown with their symbol, as the kilovolt
    *row = indexOfUnit(unit);
    return [unit isEqual:[measurement unit]] ? measurement : [measurement measurementByConvertingToUnit:unit];
}

// An ICU number format that shows the digits the number formatter shows, from which the measure
// format picks the plural form.
- (UNumberFormat *)_newPluralNumberFormat
{
    UErrorCode status = U_ZERO_ERROR;
    UNumberFormat *format = unum_open(UNUM_DECIMAL, NULL, 0, [[_locale localeIdentifier] UTF8String], NULL, &status);
    if (U_FAILURE(status))
    {
        return NULL;
    }
    unum_setAttribute(format, UNUM_MIN_FRACTION_DIGITS, (int32_t)[_numberFormatter minimumFractionDigits]);
    unum_setAttribute(format, UNUM_MAX_FRACTION_DIGITS, (int32_t)[_numberFormatter maximumFractionDigits]);
    unum_setAttribute(format, UNUM_ROUNDING_MODE, (int32_t)[_numberFormatter roundingMode]);
    if ([_numberFormatter usesSignificantDigits])
    {
        unum_setAttribute(format, UNUM_SIGNIFICANT_DIGITS_USED, 1);
        unum_setAttribute(format, UNUM_MIN_SIGNIFICANT_DIGITS, (int32_t)[_numberFormatter minimumSignificantDigits]);
        unum_setAttribute(format, UNUM_MAX_SIGNIFICANT_DIGITS, (int32_t)[_numberFormatter maximumSignificantDigits]);
    }
    return format;
}

- (NSString *)stringFromMeasurement:(NSMeasurement *)measurement
{
    if (measurement == nil)
    {
        return nil;
    }
    // The row of NSMFUnits to format with, or NSNotFound for a unit that ICU cannot name.
    NSUInteger index = indexOfUnit([measurement unit]);
    BOOL scales = (_unitOptions & NSMeasurementFormatterUnitOptionsNaturalScale) != 0, single = YES;
    if (!(_unitOptions & NSMeasurementFormatterUnitOptionsProvidedUnit))
    {
        measurement = [self _measurementInPreferredUnit:measurement row:&index scales:&single];
        if (measurement == nil)
        {
            return @"";
        }
    }
    if (scales && single)
    {
        measurement = [self _measurementInNaturalUnit:measurement row:&index];
    }
    // ICU's teaspoon and such are the US ones, so an imperial one is converted.
    if (index != NSNotFound && indexOfMeasureUnit(NSMFUnits[index].unit) != index)
    {
        index = indexOfMeasureUnit(NSMFUnits[index].unit);
        measurement = [measurement measurementByConvertingToUnit:unitAtIndex(index)];
    }
    double value = [measurement doubleValue];
    NSString *number = [_numberFormatter stringFromNumber:[NSNumber numberWithDouble:value]];
    if (number == nil)
    {
        return nil;
    }
    if (index == NSNotFound)
    {
        return [NSString stringWithFormat:@"%@ %@", number, [[measurement unit] symbol]];
    }

    UAMeasureUnit measureUnit = NSMFUnits[index].unit;
    if ((_unitOptions & NSMeasurementFormatterUnitOptionsTemperatureWithoutUnit)
        && strcmp(NSMFUnits[index].className, "NSUnitTemperature") == 0)
    {
        measureUnit = UAMEASUNIT_TEMPERATURE_GENERIC;
    }

    UNumberFormat *numberFormat = [self _newPluralNumberFormat];
    if (numberFormat == NULL)
    {
        return nil;
    }
    // The integer field of the number, alone and in the measure, locates the number in the latter:
    // a pattern may have other digits before it, as "100 km" in some consumption patterns.
    UFieldPosition numberPosition = {UNUM_INTEGER_FIELD, 0, 0}, position = {UNUM_INTEGER_FIELD, 0, 0};
    NSString *icuNumber;
    ICU_STRING(icuNumber, unum_formatDouble(numberFormat, value, buffer, capacity, &numberPosition, &status));
    UErrorCode openStatus = U_ZERO_ERROR;
    // adopts numberFormat
    UAMeasureFormat *format = uameasfmt_open([[_locale localeIdentifier] UTF8String], NSMFWidth(_unitStyle),
                                             numberFormat, &openStatus);
    if (U_FAILURE(openStatus))
    {
        return nil;
    }
    NSString *string;
    ICU_STRING(string, uameasfmt_formatGetPosition(format, value, measureUnit, buffer, capacity, &position, &status));
    uameasfmt_close(format);

    // The number is shown as the number formatter writes it. Some plural forms have no number.
    int32_t start = position.beginIndex - numberPosition.beginIndex;
    if (position.endIndex > position.beginIndex && start >= 0 && start + [icuNumber length] <= [string length])
    {
        NSRange range = NSMakeRange(start, [icuNumber length]);
        if ([[string substringWithRange:range] isEqualToString:icuNumber])
        {
            return [string stringByReplacingCharactersInRange:range withString:number];
        }
    }
    return string;
}

- (NSString *)stringFromUnit:(NSUnit *)unit
{
    if (unit == nil)
    {
        return nil;
    }
    NSUInteger index = indexOfUnit(unit);
    if (index == NSNotFound)
    {
        return [unit symbol];
    }
    UErrorCode openStatus = U_ZERO_ERROR;
    UAMeasureFormat *format = uameasfmt_open([[_locale localeIdentifier] UTF8String], NSMFWidth(_unitStyle),
                                             NULL, &openStatus);
    if (U_FAILURE(openStatus))
    {
        return nil;
    }
    NSString *name;
    ICU_STRING(name, uameasfmt_getUnitName(format, NSMFUnits[index].unit, buffer, capacity, &status));
    uameasfmt_close(format);
    return name;
}

- (NSString *)stringForObjectValue:(id)obj
{
    return [obj isKindOfClass:[NSMeasurement class]] ? [self stringFromMeasurement:obj] : nil;
}

@end
