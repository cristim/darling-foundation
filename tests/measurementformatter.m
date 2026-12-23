#import <Foundation/Foundation.h>
#include <stdlib.h>

static void expect(BOOL condition, NSString *message)
{
    if (!condition)
    {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

// The strings expected here are those macOS 26.7.3 prints, or CLDR's names for the plural forms.
static NSString *format(NSString *localeIdentifier, NSFormattingUnitStyle style, NSMeasurementFormatterUnitOptions options,
                        double value, NSUnit *unit)
{
    NSMeasurementFormatter *formatter = [[[NSMeasurementFormatter alloc] init] autorelease];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:localeIdentifier];
    formatter.unitStyle = style;
    formatter.unitOptions = options;
    NSMeasurement *measurement = [[[NSMeasurement alloc] initWithDoubleValue:value unit:unit] autorelease];
    return [formatter stringFromMeasurement:measurement];
}

static void expectString(NSString *string, NSString *expected)
{
    expect([string isEqualToString:expected], [NSString stringWithFormat:@"'%@' instead of '%@'", string, expected]);
}

static void testFormatting(void)
{
    const NSMeasurementFormatterUnitOptions provided = NSMeasurementFormatterUnitOptionsProvidedUnit;
    const NSMeasurementFormatterUnitOptions natural = provided | NSMeasurementFormatterUnitOptionsNaturalScale;
    const NSFormattingUnitStyle medium = NSFormattingUnitStyleMedium, wide = NSFormattingUnitStyleLong;
    NSUnit *km = [NSUnitLength kilometers];

    expectString(format(@"en_US", medium, provided, 1, km), @"1 km");
    expectString(format(@"en_US", NSFormattingUnitStyleShort, provided, 1, km), @"1km");
    expectString(format(@"en_US", wide, provided, 1, km), @"1 kilometer");
    expectString(format(@"en_US", wide, provided, 2, km), @"2 kilometers");
    expectString(format(@"de_DE", medium, provided, 1.5, km), @"1,5 km");
    expectString(format(@"pl_PL", wide, provided, 2, km), @"2 kilometry");
    expectString(format(@"pl_PL", wide, provided, 5, km), @"5 kilometr\u00f3w");
    expectString(format(@"fr_FR", wide, provided, 1.5, km), @"1,5\u00a0kilom\u00e8tre");

    // the locale's preferred unit, unless the provided one is asked for
    expectString(format(@"en_US", medium, 0, 100, [NSUnitSpeed kilometersPerHour]), @"62.137 mph");
    expectString(format(@"de_DE", medium, 0, 100, [NSUnitSpeed kilometersPerHour]), @"100 km/h");
    expectString(format(@"en_US", medium, provided, 100, [NSUnitSpeed kilometersPerHour]), @"100 km/h");
    expectString(format(@"en_US", medium, 0, 1, km), @"0.621 mi");
    expectString(format(@"de_DE", medium, 0, 100, [NSUnitTemperature fahrenheit]), @"37,778 \u00b0C");

    // the preference does not depend on the value
    expectString(format(@"de_DE", medium, 0, 12000, [NSUnitLength meters]), @"12 km");
    expectString(format(@"de_DE", medium, 0, 0.5, [NSUnitLength meters]), @"0 km");
    expectString(format(@"en_US", medium, 0, 100, [NSUnitLength meters]), @"0.062 mi");
    expectString(format(@"en_US", medium, 0, 1, [NSUnitLength yards]), @"0.001 mi");
    expectString(format(@"en_US", medium, 0, 1, [NSUnitMass poundsMass]), @"1 lb");
    expectString(format(@"en_US", medium, 0, 24, [NSUnitMass ounces]), @"1.5 lb");
    expectString(format(@"en_US", medium, 0, 1, [NSUnitArea acres]), @"1 ac");
    expectString(format(@"en_US", medium, 0, 20, [NSUnitTemperature celsius]), @"68\u00b0F");
    expectString(format(@"en_US", medium, 0, 100, [NSUnitEnergy kilocalories]), @"100 Cal");
    expectString(format(@"de_DE", medium, 0, 100, [NSUnitEnergy kilojoules]), @"23,901 kcal");
    expectString(format(@"en_AU", medium, 0, 1, [NSUnitEnergy kilowattHours]), @"3,600 kJ");
    // Japan prefers kilometers per liter, which NSUnit does not have
    expectString(format(@"ja_JP", medium, 0, 30, [NSUnitFuelEfficiency milesPerGallon]), @"7.841 L/100km");
    expectString(format(@"en_GB", medium, 0, 30, [NSUnitFuelEfficiency milesPerGallon]), @"36.028 mpg");
    // imperial units that ICU has only as US ones are converted, the gallon is not
    expectString(format(@"en_US", wide, provided, 2, [NSUnitVolume imperialTeaspoons]), @"2.402 teaspoons");
    expectString(format(@"en_US", wide, provided, 2, [NSUnitVolume imperialTablespoons]), @"2.402 tablespoons");
    expectString(format(@"en_US", wide, provided, 2, [NSUnitVolume imperialPints]), @"2.402 pints");
    expectString(format(@"en_US", wide, provided, 2, [NSUnitVolume imperialQuarts]), @"2.402 quarts");
    expectString(format(@"en_US", wide, 0, 2, [NSUnitVolume imperialGallons]), @"2.402 gallons");
    // a unit without an ICU name: its dimension's base unit, or nothing if that has no name either
    NSUnitLength *custom = [[[NSUnitLength alloc] initWithSymbol:@"x" converter:[[[NSUnitConverterLinear alloc] initWithCoefficient:2] autorelease]] autorelease];
    expectString(format(@"en_US", medium, 0, 3000, custom), @"3.728 mi");
    expectString(format(@"en_US", medium, provided, 3, custom), @"3 x");
    expectString(format(@"en_US", medium, 0, 3, [NSUnitElectricCharge coulombs]), @"");

    // the pattern has a number of its own before the value
    NSMeasurementFormatter *consumption = [[[NSMeasurementFormatter alloc] init] autorelease];
    consumption.locale = [NSLocale localeWithLocaleIdentifier:@"az_AZ"];
    consumption.unitOptions = provided;
    consumption.unitStyle = wide;
    NSNumberFormatter *marked = [[[NSNumberFormatter alloc] init] autorelease];
    marked.numberStyle = NSNumberFormatterDecimalStyle;
    marked.positivePrefix = @"~";
    consumption.numberFormatter = marked;
    NSMeasurement *hundred = [[[NSMeasurement alloc] initWithDoubleValue:100 unit:[NSUnitFuelEfficiency litersPer100Kilometers]] autorelease];
    // CLDR versions differ in the words, not in which number is the value
    expect([[consumption stringFromMeasurement:hundred] rangeOfString:@"~100 lit"].location != NSNotFound, @"value is not the marked number");

    expectString(format(@"en_US", medium, natural, 12000, [NSUnitLength meters]), @"12 km");
    expectString(format(@"de_DE", medium, natural, 0.5, [NSUnitLength meters]), @"0,5 m");
    expectString(format(@"en_US", medium, natural, 0, [NSUnitLength meters]), @"0 mm");
    expectString(format(@"en_US", medium, natural, 5280, [NSUnitLength feet]), @"1 mi");
    expectString(format(@"de_DE", medium, natural, 1500, [NSUnitMass grams]), @"1,5 kg");
    expectString(format(@"en_US", medium, natural, INFINITY, [NSUnitLength meters]), @"\u221e km");
    expectString(format(@"en_US", medium, natural, 500, [NSUnitLength yards]), @"500 yd");
    expectString(format(@"en_US", medium, natural, 500, [NSUnitInformationStorage bytes]), @"500 byte");
    expectString(format(@"en_US", medium, natural, 1500, [NSUnitInformationStorage bytes]), @"1.5 kB");
    expectString(format(@"en_US", medium, natural, 8, [NSUnitVolume cups]), @"2 qt");
    // ICU has no name for the kilovolt
    expectString(format(@"en_US", medium, natural, 2000, [NSUnitElectricPotentialDifference volts]), @"2 kV");
    expectString(format(@"en_US", medium, natural, 500, [NSUnitPressure hectopascals]), @"50 kPa");
    // a person's mass is stone and pound together in the UK: neither converted nor scaled
    expectString(format(@"en_GB", medium, NSMeasurementFormatterUnitOptionsNaturalScale, 0.0001, [NSUnitMass kilograms]), @"0 kg");
    // without the provided unit, the scale is that of the locale's system
    expectString(format(@"en_US", medium, NSMeasurementFormatterUnitOptionsNaturalScale, 12000, [NSUnitLength meters]), @"7.456 mi");
    expectString(format(@"de_DE", medium, NSMeasurementFormatterUnitOptionsNaturalScale, 0.5, [NSUnitLength meters]), @"0,5 m");
    expectString(format(@"en_US", medium, provided | NSMeasurementFormatterUnitOptionsTemperatureWithoutUnit, 72,
                        [NSUnitTemperature fahrenheit]), @"72\u00b0");
    expectString(format(@"en_US", medium, provided | NSMeasurementFormatterUnitOptionsTemperatureWithoutUnit, 300,
                        [NSUnitTemperature kelvin]), @"300\u00b0");

    NSUnit *smoot = [[[NSUnit alloc] initWithSymbol:@"smoot"] autorelease];
    expectString(format(@"en_US", wide, 0, 3, smoot), @"3 smoot");

    NSMeasurementFormatter *formatter = [[[NSMeasurementFormatter alloc] init] autorelease];
    formatter.locale = [NSLocale localeWithLocaleIdentifier:@"en_US"];
    formatter.unitOptions = provided;
    formatter.unitStyle = wide;
    formatter.numberFormatter.maximumFractionDigits = 0;
    NSMeasurement *measurement = [[[NSMeasurement alloc] initWithDoubleValue:1.2 unit:km] autorelease];
    // the plural form follows the digits that are shown
    expectString([formatter stringFromMeasurement:measurement], @"1 kilometer");
    expectString([formatter stringForObjectValue:measurement], @"1 kilometer");
    expect([formatter stringForObjectValue:@"1 km"] == nil && [formatter stringForObjectValue:nil] == nil, @"wrong class");
    expect([formatter stringFromMeasurement:nil] == nil && [formatter stringFromUnit:nil] == nil, @"nil");
    expectString([formatter stringFromUnit:km], @"kilometers");
    expectString([formatter stringFromUnit:smoot], @"smoot");

    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:formatter];
    NSMeasurementFormatter *decoded = [NSKeyedUnarchiver unarchiveObjectWithData:data];
    expect(decoded.unitStyle == wide && decoded.unitOptions == provided, @"archive keeps options");
    expect([decoded.locale.localeIdentifier isEqualToString:@"en_US"], @"archive keeps locale");
    expect(decoded.numberFormatter.numberStyle == NSNumberFormatterDecimalStyle, @"decoded default number formatter");
    // the default formatter is archived too, as the caller may have changed it
    BOOL archived = NO;
    NSDictionary *plist = [NSPropertyListSerialization propertyListWithData:data options:0 format:NULL error:NULL];
    for (id object in [plist objectForKey:@"$objects"])
    {
        archived |= [object isKindOfClass:[NSDictionary class]] && [object objectForKey:@"NS.numberFormatter"] != nil;
    }
    expect(archived, @"number formatter is archived");

    NSMeasurementFormatter *copy = [[formatter copy] autorelease];
    copy.locale = [NSLocale localeWithLocaleIdentifier:@"de_DE"];
    expectString([copy stringFromMeasurement:[[[NSMeasurement alloc] initWithDoubleValue:2000 unit:km] autorelease]],
                 @"2.000 Kilometer");
}

int main(void)
{
    @autoreleasepool
    {
        NSMeasurementFormatter *formatter = [[NSMeasurementFormatter alloc] init];
        expect(formatter.unitOptions == 0, @"default unitOptions");
        expect(formatter.unitStyle == NSFormattingUnitStyleMedium, @"default unitStyle");
        expect([formatter.locale.localeIdentifier isEqualToString:[(NSLocale *)[NSLocale currentLocale] localeIdentifier]], @"default locale is the current locale");
        expect(formatter.numberFormatter.numberStyle == NSNumberFormatterDecimalStyle, @"default number formatter is decimal");

        formatter.unitOptions = NSMeasurementFormatterUnitOptionsProvidedUnit | NSMeasurementFormatterUnitOptionsNaturalScale;
        formatter.unitStyle = NSFormattingUnitStyleLong;
        NSLocale *german = [NSLocale localeWithLocaleIdentifier:@"de_DE"];
        formatter.locale = german;
        formatter.numberFormatter.locale = german;
        expect(formatter.unitOptions == (NSMeasurementFormatterUnitOptionsProvidedUnit | NSMeasurementFormatterUnitOptionsNaturalScale), @"unitOptions");
        expect(formatter.unitStyle == NSFormattingUnitStyleLong, @"unitStyle");
        expect([formatter.locale.localeIdentifier isEqualToString:@"de_DE"], @"locale");
        expect([[formatter.numberFormatter stringFromNumber:@1234.5] isEqualToString:@"1.234,5"], @"number formatter keeps its locale");

        NSNumberFormatter *percent = [[NSNumberFormatter alloc] init];
        percent.numberStyle = NSNumberFormatterPercentStyle;
        formatter.numberFormatter = percent;
        expect(formatter.numberFormatter != percent && formatter.numberFormatter.numberStyle == NSNumberFormatterPercentStyle, @"numberFormatter is copied");

        NSMeasurementFormatter *copy = [formatter copy];
        expect(copy.unitStyle == NSFormattingUnitStyleLong && copy.unitOptions == formatter.unitOptions, @"copy keeps options");
        expect([copy.locale.localeIdentifier isEqualToString:@"de_DE"], @"copy keeps locale");
        expect(copy.numberFormatter.numberStyle == NSNumberFormatterPercentStyle, @"copy keeps number formatter");
        expect(copy.numberFormatter == formatter.numberFormatter, @"copy shares the number formatter");

        formatter.locale = [NSLocale localeWithLocaleIdentifier:@"fr_FR"];
        expect(formatter.numberFormatter.numberStyle == NSNumberFormatterDecimalStyle
               && [formatter.numberFormatter.locale.localeIdentifier isEqualToString:@"fr_FR"], @"setting the locale resets the number formatter");
        expect(copy.numberFormatter.numberStyle == NSNumberFormatterPercentStyle, @"the copy keeps its number formatter");

        formatter.locale = nil;
        formatter.numberFormatter = nil;
        expect([formatter.locale.localeIdentifier isEqualToString:[(NSLocale *)[NSLocale currentLocale] localeIdentifier]], @"nil locale resets");
        expect(formatter.numberFormatter.numberStyle == NSNumberFormatterDecimalStyle, @"nil numberFormatter resets");

        testFormatting();

        NSLog(@"PASS: NSMeasurementFormatter");
    }
    return 0;
}
