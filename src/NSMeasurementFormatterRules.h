// The choices of NSMeasurementFormatter that need no Objective-C: which ICU unit a predefined
// NSUnit is, which of the locale's preferred units to show, and the natural scale.
// The ICU units and widths are those of unicode/uameasureformat.h.

#include <math.h>
#include <string.h>
#include <unicode/uameasureformat.h>

// A predefined unit, by its class and class property, and the ICU unit that names it. A unit that
// is not listed has no ICU name and is shown with its symbol. A lookup by ICU unit takes the first
// entry.
typedef struct {
    const char *className;
    const char *name;
    UAMeasureUnit unit;
} NSMFUnit;

static const NSMFUnit NSMFUnits[] = {
    {"NSUnitAcceleration", "metersPerSecondSquared", UAMEASUNIT_ACCELERATION_METER_PER_SECOND_SQUARED},
    {"NSUnitAcceleration", "gravity", UAMEASUNIT_ACCELERATION_G_FORCE},
    {"NSUnitAngle", "degrees", UAMEASUNIT_ANGLE_DEGREE},
    {"NSUnitAngle", "arcMinutes", UAMEASUNIT_ANGLE_ARC_MINUTE},
    {"NSUnitAngle", "arcSeconds", UAMEASUNIT_ANGLE_ARC_SECOND},
    {"NSUnitAngle", "radians", UAMEASUNIT_ANGLE_RADIAN},
    {"NSUnitAngle", "revolutions", UAMEASUNIT_ANGLE_REVOLUTION},
    {"NSUnitArea", "squareKilometers", UAMEASUNIT_AREA_SQUARE_KILOMETER},
    {"NSUnitArea", "squareMeters", UAMEASUNIT_AREA_SQUARE_METER},
    {"NSUnitArea", "squareCentimeters", UAMEASUNIT_AREA_SQUARE_CENTIMETER},
    {"NSUnitArea", "squareInches", UAMEASUNIT_AREA_SQUARE_INCH},
    {"NSUnitArea", "squareFeet", UAMEASUNIT_AREA_SQUARE_FOOT},
    {"NSUnitArea", "squareYards", UAMEASUNIT_AREA_SQUARE_YARD},
    {"NSUnitArea", "squareMiles", UAMEASUNIT_AREA_SQUARE_MILE},
    {"NSUnitArea", "acres", UAMEASUNIT_AREA_ACRE},
    {"NSUnitArea", "hectares", UAMEASUNIT_AREA_HECTARE},
    {"NSUnitConcentrationMass", "milligramsPerDeciliter", UAMEASUNIT_CONCENTRATION_MILLIGRAM_PER_DECILITER},
    {"NSUnitDispersion", "partsPerMillion", UAMEASUNIT_CONCENTRATION_PART_PER_MILLION},
    {"NSUnitDuration", "nanoseconds", UAMEASUNIT_DURATION_NANOSECOND},
    {"NSUnitDuration", "microseconds", UAMEASUNIT_DURATION_MICROSECOND},
    {"NSUnitDuration", "milliseconds", UAMEASUNIT_DURATION_MILLISECOND},
    {"NSUnitDuration", "seconds", UAMEASUNIT_DURATION_SECOND},
    {"NSUnitDuration", "minutes", UAMEASUNIT_DURATION_MINUTE},
    {"NSUnitDuration", "hours", UAMEASUNIT_DURATION_HOUR},
    {"NSUnitElectricCurrent", "amperes", UAMEASUNIT_ELECTRIC_AMPERE},
    {"NSUnitElectricCurrent", "milliamperes", UAMEASUNIT_ELECTRIC_MILLIAMPERE},
    {"NSUnitElectricPotentialDifference", "volts", UAMEASUNIT_ELECTRIC_VOLT},
    {"NSUnitElectricResistance", "ohms", UAMEASUNIT_ELECTRIC_OHM},
    {"NSUnitEnergy", "kilojoules", UAMEASUNIT_ENERGY_KILOJOULE},
    {"NSUnitEnergy", "joules", UAMEASUNIT_ENERGY_JOULE},
    {"NSUnitEnergy", "kilocalories", UAMEASUNIT_ENERGY_KILOCALORIE},
    // the unit that US English calls "Cal", preferred for food energy
    {"NSUnitEnergy", "kilocalories", UAMEASUNIT_ENERGY_FOODCALORIE},
    {"NSUnitEnergy", "calories", UAMEASUNIT_ENERGY_CALORIE},
    {"NSUnitEnergy", "kilowattHours", UAMEASUNIT_ENERGY_KILOWATT_HOUR},
    {"NSUnitFrequency", "gigahertz", UAMEASUNIT_FREQUENCY_GIGAHERTZ},
    {"NSUnitFrequency", "megahertz", UAMEASUNIT_FREQUENCY_MEGAHERTZ},
    {"NSUnitFrequency", "kilohertz", UAMEASUNIT_FREQUENCY_KILOHERTZ},
    {"NSUnitFrequency", "hertz", UAMEASUNIT_FREQUENCY_HERTZ},
    {"NSUnitFuelEfficiency", "litersPer100Kilometers", UAMEASUNIT_CONSUMPTION_LITER_PER_100_KILOMETERs},
    {"NSUnitFuelEfficiency", "milesPerImperialGallon", UAMEASUNIT_CONSUMPTION_MILE_PER_GALLON_IMPERIAL},
    {"NSUnitFuelEfficiency", "milesPerGallon", UAMEASUNIT_CONSUMPTION_MILE_PER_GALLON},
    {"NSUnitIlluminance", "lux", UAMEASUNIT_LIGHT_LUX},
    {"NSUnitInformationStorage", "bits", UAMEASUNIT_DIGITAL_BIT},
    {"NSUnitInformationStorage", "bytes", UAMEASUNIT_DIGITAL_BYTE},
    {"NSUnitInformationStorage", "petabytes", UAMEASUNIT_DIGITAL_PETABYTE},
    {"NSUnitInformationStorage", "terabytes", UAMEASUNIT_DIGITAL_TERABYTE},
    {"NSUnitInformationStorage", "gigabytes", UAMEASUNIT_DIGITAL_GIGABYTE},
    {"NSUnitInformationStorage", "megabytes", UAMEASUNIT_DIGITAL_MEGABYTE},
    {"NSUnitInformationStorage", "kilobytes", UAMEASUNIT_DIGITAL_KILOBYTE},
    {"NSUnitInformationStorage", "terabits", UAMEASUNIT_DIGITAL_TERABIT},
    {"NSUnitInformationStorage", "gigabits", UAMEASUNIT_DIGITAL_GIGABIT},
    {"NSUnitInformationStorage", "megabits", UAMEASUNIT_DIGITAL_MEGABIT},
    {"NSUnitInformationStorage", "kilobits", UAMEASUNIT_DIGITAL_KILOBIT},
    {"NSUnitLength", "kilometers", UAMEASUNIT_LENGTH_KILOMETER},
    {"NSUnitLength", "meters", UAMEASUNIT_LENGTH_METER},
    {"NSUnitLength", "decimeters", UAMEASUNIT_LENGTH_DECIMETER},
    {"NSUnitLength", "centimeters", UAMEASUNIT_LENGTH_CENTIMETER},
    {"NSUnitLength", "millimeters", UAMEASUNIT_LENGTH_MILLIMETER},
    {"NSUnitLength", "micrometers", UAMEASUNIT_LENGTH_MICROMETER},
    {"NSUnitLength", "nanometers", UAMEASUNIT_LENGTH_NANOMETER},
    {"NSUnitLength", "picometers", UAMEASUNIT_LENGTH_PICOMETER},
    {"NSUnitLength", "inches", UAMEASUNIT_LENGTH_INCH},
    {"NSUnitLength", "feet", UAMEASUNIT_LENGTH_FOOT},
    {"NSUnitLength", "yards", UAMEASUNIT_LENGTH_YARD},
    {"NSUnitLength", "miles", UAMEASUNIT_LENGTH_MILE},
    {"NSUnitLength", "scandinavianMiles", UAMEASUNIT_LENGTH_MILE_SCANDINAVIAN},
    {"NSUnitLength", "lightyears", UAMEASUNIT_LENGTH_LIGHT_YEAR},
    {"NSUnitLength", "nauticalMiles", UAMEASUNIT_LENGTH_NAUTICAL_MILE},
    {"NSUnitLength", "fathoms", UAMEASUNIT_LENGTH_FATHOM},
    {"NSUnitLength", "furlongs", UAMEASUNIT_LENGTH_FURLONG},
    {"NSUnitLength", "astronomicalUnits", UAMEASUNIT_LENGTH_ASTRONOMICAL_UNIT},
    {"NSUnitLength", "parsecs", UAMEASUNIT_LENGTH_PARSEC},
    {"NSUnitMass", "kilograms", UAMEASUNIT_MASS_KILOGRAM},
    {"NSUnitMass", "grams", UAMEASUNIT_MASS_GRAM},
    {"NSUnitMass", "milligrams", UAMEASUNIT_MASS_MILLIGRAM},
    {"NSUnitMass", "micrograms", UAMEASUNIT_MASS_MICROGRAM},
    {"NSUnitMass", "ounces", UAMEASUNIT_MASS_OUNCE},
    {"NSUnitMass", "poundsMass", UAMEASUNIT_MASS_POUND},
    {"NSUnitMass", "stones", UAMEASUNIT_MASS_STONE},
    {"NSUnitMass", "metricTons", UAMEASUNIT_MASS_METRIC_TON},
    {"NSUnitMass", "shortTons", UAMEASUNIT_MASS_TON},
    {"NSUnitMass", "carats", UAMEASUNIT_MASS_CARAT},
    {"NSUnitMass", "ouncesTroy", UAMEASUNIT_MASS_OUNCE_TROY},
    {"NSUnitPower", "gigawatts", UAMEASUNIT_POWER_GIGAWATT},
    {"NSUnitPower", "megawatts", UAMEASUNIT_POWER_MEGAWATT},
    {"NSUnitPower", "kilowatts", UAMEASUNIT_POWER_KILOWATT},
    {"NSUnitPower", "watts", UAMEASUNIT_POWER_WATT},
    {"NSUnitPower", "milliwatts", UAMEASUNIT_POWER_MILLIWATT},
    {"NSUnitPower", "horsepower", UAMEASUNIT_POWER_HORSEPOWER},
    {"NSUnitPressure", "megapascals", UAMEASUNIT_PRESSURE_MEGAPASCAL},
    {"NSUnitPressure", "kilopascals", UAMEASUNIT_PRESSURE_KILOPASCAL},
    {"NSUnitPressure", "hectopascals", UAMEASUNIT_PRESSURE_HECTOPASCAL},
    {"NSUnitPressure", "inchesOfMercury", UAMEASUNIT_PRESSURE_INCH_HG},
    {"NSUnitPressure", "bars", UAMEASUNIT_PRESSURE_BAR},
    {"NSUnitPressure", "millibars", UAMEASUNIT_PRESSURE_MILLIBAR},
    {"NSUnitPressure", "millimetersOfMercury", UAMEASUNIT_PRESSURE_MILLIMETER_OF_MERCURY},
    {"NSUnitPressure", "poundsForcePerSquareInch", UAMEASUNIT_PRESSURE_POUND_PER_SQUARE_INCH},
    {"NSUnitSpeed", "metersPerSecond", UAMEASUNIT_SPEED_METER_PER_SECOND},
    {"NSUnitSpeed", "kilometersPerHour", UAMEASUNIT_SPEED_KILOMETER_PER_HOUR},
    {"NSUnitSpeed", "milesPerHour", UAMEASUNIT_SPEED_MILE_PER_HOUR},
    {"NSUnitSpeed", "knots", UAMEASUNIT_SPEED_KNOT},
    {"NSUnitTemperature", "kelvin", UAMEASUNIT_TEMPERATURE_KELVIN},
    {"NSUnitTemperature", "celsius", UAMEASUNIT_TEMPERATURE_CELSIUS},
    {"NSUnitTemperature", "fahrenheit", UAMEASUNIT_TEMPERATURE_FAHRENHEIT},
    {"NSUnitVolume", "megaliters", UAMEASUNIT_VOLUME_MEGALITER},
    {"NSUnitVolume", "liters", UAMEASUNIT_VOLUME_LITER},
    {"NSUnitVolume", "deciliters", UAMEASUNIT_VOLUME_DECILITER},
    {"NSUnitVolume", "centiliters", UAMEASUNIT_VOLUME_CENTILITER},
    {"NSUnitVolume", "milliliters", UAMEASUNIT_VOLUME_MILLILITER},
    {"NSUnitVolume", "cubicKilometers", UAMEASUNIT_VOLUME_CUBIC_KILOMETER},
    {"NSUnitVolume", "cubicMeters", UAMEASUNIT_VOLUME_CUBIC_METER},
    {"NSUnitVolume", "cubicCentimeters", UAMEASUNIT_VOLUME_CUBIC_CENTIMETER},
    {"NSUnitVolume", "cubicInches", UAMEASUNIT_VOLUME_CUBIC_INCH},
    {"NSUnitVolume", "cubicFeet", UAMEASUNIT_VOLUME_CUBIC_FOOT},
    {"NSUnitVolume", "cubicYards", UAMEASUNIT_VOLUME_CUBIC_YARD},
    {"NSUnitVolume", "cubicMiles", UAMEASUNIT_VOLUME_CUBIC_MILE},
    {"NSUnitVolume", "acreFeet", UAMEASUNIT_VOLUME_ACRE_FOOT},
    {"NSUnitVolume", "bushels", UAMEASUNIT_VOLUME_BUSHEL},
    {"NSUnitVolume", "teaspoons", UAMEASUNIT_VOLUME_TEASPOON},
    {"NSUnitVolume", "tablespoons", UAMEASUNIT_VOLUME_TABLESPOON},
    {"NSUnitVolume", "fluidOunces", UAMEASUNIT_VOLUME_FLUID_OUNCE},
    {"NSUnitVolume", "cups", UAMEASUNIT_VOLUME_CUP},
    {"NSUnitVolume", "pints", UAMEASUNIT_VOLUME_PINT},
    {"NSUnitVolume", "quarts", UAMEASUNIT_VOLUME_QUART},
    {"NSUnitVolume", "gallons", UAMEASUNIT_VOLUME_GALLON},
    {"NSUnitVolume", "imperialGallons", UAMEASUNIT_VOLUME_GALLON_IMPERIAL},
    {"NSUnitVolume", "metricCups", UAMEASUNIT_VOLUME_CUP_METRIC},
    // These share the ICU unit (and the archive id) of their US namesakes.
    {"NSUnitVolume", "imperialTeaspoons", UAMEASUNIT_VOLUME_TEASPOON},
    {"NSUnitVolume", "imperialTablespoons", UAMEASUNIT_VOLUME_TABLESPOON},
    {"NSUnitVolume", "imperialFluidOunces", UAMEASUNIT_VOLUME_FLUID_OUNCE},
    {"NSUnitVolume", "imperialPints", UAMEASUNIT_VOLUME_PINT},
    {"NSUnitVolume", "imperialQuarts", UAMEASUNIT_VOLUME_QUART},
};

#define NSMF_UNIT_COUNT (sizeof(NSMFUnits) / sizeof(NSMFUnits[0]))

// The dimensions that are converted to another unit by default, and the CLDR usage whose preferred unit macOS
// 26.7.3 shows. A duration is always shown in seconds. Other dimensions keep a unit that ICU can name.
typedef struct {
    const char *className;
    const char *category;
    const char *usage;
} NSMFCategory;

static const NSMFCategory NSMFCategories[] = {
    {"NSUnitLength", "length", "road"},
    {"NSUnitMass", "mass", "person"},
    {"NSUnitVolume", "volume", NULL},
    {"NSUnitTemperature", "temperature", NULL},
    {"NSUnitSpeed", "speed", "road-travel"},
    {"NSUnitEnergy", "energy", "person-usage"},
    {"NSUnitPressure", "pressure", "baromtrc"},
    {"NSUnitFuelEfficiency", "consumption", "vehicle-fuel-informal"},
    {"NSUnitDuration", NULL, NULL},
};

#define NSMF_CATEGORY_COUNT (sizeof(NSMFCategories) / sizeof(NSMFCategories[0]))

// The single unit to convert a dimension to, if there is one. The UK's person mass is stone and pound together:
// there macOS leaves a mass in its unit.
static inline int NSMFPreferredUnit(const NSMFCategory *category, const char *locale, UAMeasureUnit *preferred)
{
    if (category->category == NULL)
    {
        *preferred = UAMEASUNIT_DURATION_SECOND;
        return 1;
    }
    UAMeasureUnit units[4];
    UErrorCode status = U_ZERO_ERROR;
    int32_t count = uameasfmt_getUnitsForUsage(locale, category->category, category->usage, units, 4, &status);
    if (U_FAILURE(status) || count != 1)
    {
        return 0;
    }
    *preferred = units[0];
    return 1;
}

// The natural scale. A value in one of `units` is shown in the last step whose `from`, in base units, it reaches,
// which for zero and a negative value is the first one. A step without a unit keeps the given one. Units that are
// not listed are not scaled. The lists and limits are those macOS 26.7.3 and 15 show for en_US with the provided
// unit; that a small value in imperial gallons becomes US fluid ounces is a guess.
typedef struct {
    double from;
    const char *unit;
} NSMFStep;

typedef struct {
    const char *className;
    const char *units[16];
    NSMFStep steps[11];
} NSMFScale;

// a US cup in liters, as in NSUnitDimensions.m
#define NSMF_CUP (3.785411784 / 16)

static const NSMFScale NSMFScales[] = {
    {"NSUnitLength",
     {"kilometers", "meters", "decimeters", "centimeters", "millimeters", "micrometers", "nanometers", "picometers"},
     {{0, "millimeters"}, {0.001, "meters"}, {1000, "kilometers"}}},
    // 6.5 ft, 300 yd and half a mile
    {"NSUnitLength",
     {"inches", "feet", "yards", "miles", "nauticalMiles", "fathoms", "furlongs"},
     {{0, "inches"}, {1.9812, "feet"}, {274.32, "yards"}, {804.672, "miles"}}},
    {"NSUnitMass",
     {"kilograms", "grams", "milligrams", "micrograms", "metricTons", "carats"},
     {{0, "grams"}, {0.001, "kilograms"}}},
    // 0.9 lb and 1000 lb
    {"NSUnitMass", {"ounces", "poundsMass", "shortTons"}, {{0, "ounces"}, {0.4082328, "poundsMass"}, {453.592, "shortTons"}}},
    // a quarter of a stone
    {"NSUnitMass", {"stones", "ouncesTroy"}, {{0, "ouncesTroy"}, {1.5875725, "stones"}}},
    {"NSUnitArea",
     {"squareKilometers", "squareMeters", "squareCentimeters", "hectares"},
     {{0, "squareCentimeters"}, {0.001, "squareMeters"}, {1000, "squareKilometers"}}},
    // 0.5, 900 and 27880000 square feet
    {"NSUnitArea",
     {"squareInches", "squareFeet", "squareYards", "squareMiles", "acres"},
     {{0, "squareInches"}, {0.0464515, "squareFeet"}, {83.6127, "squareYards"}, {2590135.64, "squareMiles"}}},
    {"NSUnitVolume",
     {"megaliters", "liters", "deciliters", "centiliters", "milliliters", "cubicKilometers", "cubicMeters",
      "cubicCentimeters", "cubicMiles"},
     {{0, "centiliters"}, {0.001, "liters"}, {1000, "kiloliters"}}},
    // half a cup, 8 and 15 cups; the cup is 0.24 l on macOS
    {"NSUnitVolume",
     {"cubicInches", "cubicFeet", "cubicYards", "acreFeet", "bushels", "teaspoons", "tablespoons", "fluidOunces",
      "cups", "pints", "quarts", "gallons"},
     {{0, "fluidOunces"}, {0.5 * NSMF_CUP, "cups"}, {8 * NSMF_CUP, "quarts"}, {15 * NSMF_CUP, "gallons"}}},
    {"NSUnitVolume",
     {"imperialTeaspoons", "imperialTablespoons", "imperialFluidOunces", "imperialPints", "imperialQuarts"},
     {{0, "fluidOunces"}, {0.5 * NSMF_CUP, "cups"}, {8 * NSMF_CUP, "quarts"}, {15 * NSMF_CUP, "gallons"}}},
    {"NSUnitVolume", {"imperialGallons"}, {{0, "fluidOunces"}, {4.546096, "imperialGallons"}}},
    {"NSUnitDuration",
     {"hours", "minutes", "seconds", "milliseconds", "microseconds", "nanoseconds"},
     {{0, "seconds"}, {60, "minutes"}, {3600, "hours"}}},
    {"NSUnitElectricCurrent", {"amperes", "milliamperes"},
     {{0, "milliamperes"}, {0.001, "amperes"}, {1000, "kiloamperes"}}},
    {"NSUnitElectricPotentialDifference", {"volts"}, {{0, "millivolts"}, {0.001, "volts"}, {1000, "kilovolts"}}},
    {"NSUnitElectricResistance", {"ohms"}, {{0, "milliohms"}, {0.001, "ohms"}, {1000, "kiloohms"}}},
    {"NSUnitEnergy", {"kilojoules", "joules"}, {{0, "joules"}, {1000, "kilojoules"}}},
    {"NSUnitEnergy", {"kilocalories", "calories"}, {{0, "calories"}, {4184, "kilocalories"}}},
    {"NSUnitFrequency", {"gigahertz", "megahertz", "kilohertz", "hertz"},
     {{0, "millihertz"}, {0.001, "hertz"}, {1000, "kilohertz"}}},
    {"NSUnitPower", {"gigawatts", "megawatts", "kilowatts", "watts", "milliwatts"},
     {{0, "milliwatts"}, {0.001, "watts"}, {1000, "kilowatts"}}},
    {"NSUnitPressure", {"megapascals", "kilopascals", "hectopascals", "bars", "millibars"},
     {{0, "newtonsPerMetersSquared"}, {1000, "kilopascals"}}},
    // the next unit starts where the value would be rounded up to 1000
    {"NSUnitInformationStorage",
     {"bytes", "bits", "petabytes", "terabytes", "gigabytes", "megabytes", "kilobytes", "terabits", "gigabits",
      "megabits", "kilobits"},
     {{0, NULL}, {1, "bytes"}, {999.5, "kilobytes"}, {999.5e3, "megabytes"}, {999.95e6, "gigabytes"},
      {999.995e9, "terabytes"}, {999.995e12, "petabytes"}, {999.995e15, "exabytes"}, {999.995e18, "zettabytes"},
      {999.995e21, "yottabytes"}}},
};

#define NSMF_COUNT(array) (sizeof(array) / sizeof((array)[0]))

// The class property of the unit to show a value in, given that of its own unit and the value in base units.
static inline const char *NSMFNaturalUnit(const char *className, const char *name, double baseValue)
{
    for (size_t s = 0; s < NSMF_COUNT(NSMFScales); s++)
    {
        const NSMFScale *scale = &NSMFScales[s];
        if (strcmp(scale->className, className) != 0)
        {
            continue;
        }
        for (size_t u = 0; u < NSMF_COUNT(scale->units) && scale->units[u] != NULL; u++)
        {
            if (strcmp(scale->units[u], name) != 0)
            {
                continue;
            }
            if (isnan(baseValue))
            {
                return name;
            }
            const char *natural = scale->steps[0].unit != NULL ? scale->steps[0].unit : name;
            // the tolerance absorbs the rounding of a conversion to base units
            for (size_t i = 1; i < NSMF_COUNT(scale->steps) && scale->steps[i].unit != NULL
                 && baseValue >= scale->steps[i].from * (1 - 1e-12); i++)
            {
                natural = scale->steps[i].unit;
            }
            return natural;
        }
    }
    return name;
}

// NSFormattingUnitStyleShort, Medium and Long are 1, 2 and 3.
static inline UAMeasureFormatWidth NSMFWidth(long unitStyle)
{
    if (unitStyle == 1)
    {
        return UAMEASFMT_WIDTH_NARROW;
    }
    return unitStyle == 3 ? UAMEASFMT_WIDTH_WIDE : UAMEASFMT_WIDTH_SHORT;
}
