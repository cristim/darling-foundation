// NSSpellServer: delegate, language registration, user dictionary lookup.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
@interface D : NSObject @end
@implementation D @end
int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSSpellServer *s = [[NSSpellServer alloc] init];
        CK([s delegate] == nil, "no delegate");
        D *d = [[D alloc] init];
        [s setDelegate:(id<NSSpellServerDelegate>)d];
        CK([s delegate] == (id)d, "delegate set");
        CK([s registerLanguage:@"English" byVendor:@"Test"], "register language");
        CK(![s registerLanguage:@"" byVendor:@"Test"], "empty language rejected");
        NSString *dir = [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Spelling"];
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:NULL];
        NSString *file = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@"spellserver-test-%d", getpid()]];
        [@"Zanzibarq\n  Quuxle \n" writeToFile:file atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        CK([s isWordInUserDictionaries:@"Zanzibarq" caseSensitive:YES], "word found");
        CK(![s isWordInUserDictionaries:@"zanzibarq" caseSensitive:YES], "case sensitive lookup");
        CK([s isWordInUserDictionaries:@"zanzibarq" caseSensitive:NO], "case insensitive lookup");
        CK([s isWordInUserDictionaries:@"Quuxle" caseSensitive:YES], "whitespace trimmed");
        CK(![s isWordInUserDictionaries:@"Absentword" caseSensitive:NO] && ![s isWordInUserDictionaries:@"" caseSensitive:NO], "absent word");
        [[NSFileManager defaultManager] removeItemAtPath:file error:NULL];
        CK(![s isWordInUserDictionaries:@"Zanzibarq" caseSensitive:NO], "removed dictionary");
        CK([NSGrammarRange isEqual:@"NSGrammarRange"], "constants");
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
