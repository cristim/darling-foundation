// -[NSLocale localizedStringForLanguage:context:] is undocumented; Font Book of macOS 26 sends it to the current
// locale. GUESS from the name: it gives the display name of a language identifier. This pins Darling's behaviour:
// the documented name of the identifier, in the receiver's language, whatever the context is.
#import <Foundation/Foundation.h>
#include <stdlib.h>

@interface NSLocale (LanguageContext)
- (NSString *)localizedStringForLanguage:(NSString *)language context:(NSInteger)context;
@end

static void expect(BOOL condition, NSString *message)
{
    if (!condition)
    {
        NSLog(@"FAIL: %@", message);
        exit(1);
    }
}

int main(void)
{
    @autoreleasepool
    {
        NSLocale *english = [[[NSLocale alloc] initWithLocaleIdentifier:@"en_US"] autorelease];
        NSLocale *french = [[[NSLocale alloc] initWithLocaleIdentifier:@"fr_FR"] autorelease];

        expect([NSLocale instancesRespondToSelector:@selector(localizedStringForLanguage:context:)], @"method exists");
        // An implementation that used the context as an object or a pointer would crash on 1 and -1.
        for (NSInteger context = -1; context <= 1; context++)
        {
            expect([[english localizedStringForLanguage:@"zh" context:context] isEqualToString:@"Chinese"], @"language");
            NSString *name = [english localizedStringForLanguage:@"zh-Hant" context:context];
            expect([name hasPrefix:@"Chinese"] && ![name isEqualToString:@"Chinese"], @"language with a script");
        }
        expect(![[french localizedStringForLanguage:@"zh" context:0] isEqualToString:@"Chinese"],
               @"names follow the receiver's language");
        expect([[NSLocale currentLocale] localizedStringForLanguage:@"en" context:0] != nil, @"current locale");
        expect([[NSLocale autoupdatingCurrentLocale] localizedStringForLanguage:@"en" context:0] != nil,
               @"autoupdating locale");

        NSLog(@"PASS: nslocale-language-context");
    }
    return 0;
}
