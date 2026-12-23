// The choices of NSMeasurementFormatter that run on any host; see measurementformatter-rules-host.sh.
#include <stdio.h>
#include <stdlib.h>
#include "NSMeasurementFormatterRules.h"

static int failures;

#define EXPECT(condition) \
    do { if (!(condition)) { printf("FAIL line %d: %s\n", __LINE__, #condition); failures++; } } while (0)

static const NSMFCategory *categoryOf(const char *className)
{
    for (size_t i = 0; i < NSMF_CATEGORY_COUNT; i++)
    {
        if (strcmp(NSMFCategories[i].className, className) == 0)
        {
            return &NSMFCategories[i];
        }
    }
    printf("FAIL: no category for %s\n", className);
    exit(1);
}

// Stands in for ICU's lookup, with the CLDR preferences of the locales and usages that are used here.
int32_t uameasfmt_getUnitsForUsage(const char *locale, const char *category, const char *usage,
                                   UAMeasureUnit *units, int32_t capacity, UErrorCode *status)
{
    (void)capacity;
    if (strcmp(category, "length") == 0 && usage != NULL && strcmp(usage, "road") == 0)
    {
        units[0] = strcmp(locale, "de_DE") == 0 ? UAMEASUNIT_LENGTH_KILOMETER : UAMEASUNIT_LENGTH_MILE;
        return 1;
    }
    if (strcmp(category, "mass") == 0 && usage != NULL && strcmp(usage, "person") == 0)
    {
        if (strcmp(locale, "en_GB") == 0)
        {
            units[0] = UAMEASUNIT_MASS_STONE;
            units[1] = UAMEASUNIT_MASS_POUND;
            return 2;
        }
        units[0] = strcmp(locale, "de_DE") == 0 ? UAMEASUNIT_MASS_KILOGRAM : UAMEASUNIT_MASS_POUND;
        return 1;
    }
    *status = U_ILLEGAL_ARGUMENT_ERROR;
    return 0;
}

// The unit a dimension is converted to, or -1 for none.
static long preferred(const char *className, const char *locale)
{
    UAMeasureUnit unit;
    return NSMFPreferredUnit(categoryOf(className), locale, &unit) ? (long)unit : -1;
}

int main(void)
{
    // An ICU unit names one NSUnit, except that imperial spoons, ounces, pints and quarts come after
    // the US ones and food calories after kilocalories.
    for (size_t i = 0; i < NSMF_UNIT_COUNT; i++)
    {
        for (size_t j = 0; j < i; j++)
        {
            EXPECT(NSMFUnits[i].unit != NSMFUnits[j].unit || strncmp(NSMFUnits[i].name, "imperial", 8) == 0);
            EXPECT(strcmp(NSMFUnits[i].className, NSMFUnits[j].className) != 0
                   || strcmp(NSMFUnits[i].name, NSMFUnits[j].name) != 0
                   || (NSMFUnits[i].unit == UAMEASUNIT_ENERGY_FOODCALORIE
                       && NSMFUnits[j].unit == UAMEASUNIT_ENERGY_KILOCALORIE));
        }
        printf("id %s %s %d\n", NSMFUnits[i].className, NSMFUnits[i].name, (int)NSMFUnits[i].unit);
    }

    EXPECT(preferred("NSUnitLength", "de_DE") == UAMEASUNIT_LENGTH_KILOMETER);
    EXPECT(preferred("NSUnitLength", "en_US") == UAMEASUNIT_LENGTH_MILE);
    EXPECT(preferred("NSUnitMass", "en_US") == UAMEASUNIT_MASS_POUND);
    // two units together are no single preference
    EXPECT(preferred("NSUnitMass", "en_GB") == -1);
    // a duration does not ask ICU, a failed lookup is no preference
    EXPECT(preferred("NSUnitDuration", "en_US") == UAMEASUNIT_DURATION_SECOND);
    EXPECT(preferred("NSUnitVolume", "en_US") == -1);

    // the values, in base units, on both sides of each change of unit that macOS shows
#define SCALED(dimension, unit, value, expected) \
    EXPECT(strcmp(NSMFNaturalUnit("NSUnit" #dimension, #unit, value), #expected) == 0)
#define CHANGE(dimension, unit, from, below, above) \
    do { SCALED(dimension, unit, (from) * 0.99999, below); SCALED(dimension, unit, from, above); } while (0)
    CHANGE(Length, meters, 0.001, millimeters, meters);
    CHANGE(Length, centimeters, 1000, meters, kilometers);
    CHANGE(Length, inches, 78 * 0.0254, inches, feet);
    CHANGE(Length, feet, 900 * 0.3048, feet, yards);
    CHANGE(Length, yards, 880 * 0.9144, yards, miles);
    CHANGE(Length, miles, 0.5 * 1609.344, yards, miles);
    CHANGE(Mass, milligrams, 0.001, grams, kilograms);
    CHANGE(Mass, ounces, 14.4 * 0.0283495, ounces, poundsMass);
    CHANGE(Mass, poundsMass, 1000 * 0.453592, poundsMass, shortTons);
    CHANGE(Mass, ouncesTroy, 1.5875725, ouncesTroy, stones);
    CHANGE(Area, squareMeters, 0.001, squareCentimeters, squareMeters);
    CHANGE(Area, hectares, 1000, squareMeters, squareKilometers);
    CHANGE(Area, squareInches, 72 * 0.00064516, squareInches, squareFeet);
    CHANGE(Area, squareFeet, 900 * 0.092903, squareFeet, squareYards);
    CHANGE(Area, squareFeet, 27880000 * 0.092903, squareYards, squareMiles);
    CHANGE(Volume, milliliters, 0.001, centiliters, liters);
    CHANGE(Volume, cubicMiles, 1000, liters, kiloliters);
    CHANGE(Volume, cups, 0.5 * NSMF_CUP, fluidOunces, cups);
    CHANGE(Volume, imperialPints, 8 * NSMF_CUP, cups, quarts);
    CHANGE(Volume, gallons, 15 * NSMF_CUP, quarts, gallons);
    CHANGE(Volume, imperialGallons, 4.546096, fluidOunces, imperialGallons);
    CHANGE(Duration, nanoseconds, 60, seconds, minutes);
    CHANGE(Duration, hours, 3600, minutes, hours);
    CHANGE(ElectricCurrent, milliamperes, 1000, amperes, kiloamperes);
    CHANGE(ElectricPotentialDifference, volts, 0.001, millivolts, volts);
    CHANGE(ElectricResistance, ohms, 1000, ohms, kiloohms);
    CHANGE(Energy, kilojoules, 1000, joules, kilojoules);
    CHANGE(Energy, calories, 4184, calories, kilocalories);
    CHANGE(Frequency, gigahertz, 1000, hertz, kilohertz);
    CHANGE(Power, watts, 0.001, milliwatts, watts);
    CHANGE(Pressure, bars, 1000, newtonsPerMetersSquared, kilopascals);
    CHANGE(InformationStorage, kilobytes, 1, kilobytes, bytes);
    CHANGE(InformationStorage, bits, 1, bits, bytes);
    CHANGE(InformationStorage, bytes, 999.5, bytes, kilobytes);
    CHANGE(InformationStorage, bytes, 999500, kilobytes, megabytes);
    CHANGE(InformationStorage, terabits, 999950000, megabytes, gigabytes);
    CHANGE(InformationStorage, bytes, 999.995e9, gigabytes, terabytes);
    CHANGE(InformationStorage, bytes, 999.995e12, terabytes, petabytes);
    CHANGE(InformationStorage, gigabytes, 999.995e21, zettabytes, yottabytes);
    // zero, negative values, infinity and NaN
    SCALED(Length, kilometers, 0, millimeters);
    SCALED(Length, meters, -12000, millimeters);
    SCALED(Length, meters, INFINITY, kilometers);
    SCALED(Length, meters, NAN, meters);
    SCALED(InformationStorage, gigabytes, 0, gigabytes);
    // units that are not scaled
    SCALED(Length, scandinavianMiles, 1e9, scandinavianMiles);
    SCALED(Power, horsepower, 1e9, horsepower);
    SCALED(Volume, kiloliters, 1e-3, kiloliters);
    SCALED(Speed, knots, 5000, knots);
    // the name of another dimension's unit
    SCALED(Speed, meters, 5000, meters);

    for (size_t s = 0; s < NSMF_COUNT(NSMFScales); s++)
    {
        for (size_t u = 0; u < NSMF_COUNT(NSMFScales[s].units) && NSMFScales[s].units[u] != NULL; u++)
        {
            printf("scale %s %s\n", NSMFScales[s].className, NSMFScales[s].units[u]);
        }
        for (size_t i = 0; i < NSMF_COUNT(NSMFScales[s].steps); i++)
        {
            if (NSMFScales[s].steps[i].unit != NULL)
            {
                printf("scale %s %s\n", NSMFScales[s].className, NSMFScales[s].steps[i].unit);
            }
        }
    }

    EXPECT(NSMFWidth(1) == UAMEASFMT_WIDTH_NARROW);
    EXPECT(NSMFWidth(2) == UAMEASFMT_WIDTH_SHORT);
    EXPECT(NSMFWidth(3) == UAMEASFMT_WIDTH_WIDE);

    fprintf(stderr, "%s\n", failures == 0 ? "PASS" : "FAIL");
    return failures != 0;
}
