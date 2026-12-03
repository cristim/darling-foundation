// NSCloseCommand, NSQuitCommand, NSSetCommand.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

@interface FakeClose : NSCloseCommand { @public NSDictionary *args; } @end
@implementation FakeClose - (NSDictionary *)evaluatedArguments { return args; } @end
@interface FakeQuit : NSQuitCommand { @public NSDictionary *args; } @end
@implementation FakeQuit - (NSDictionary *)evaluatedArguments { return args; } @end

@interface Spec : NSScriptObjectSpecifier { @public Spec *child; } @end
@implementation Spec
- (id)childSpecifier { return child; }
- (void)setChildSpecifier:(id)c { child = c; }
@end

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        CK([NSCloseCommand isSubclassOfClass:[NSScriptCommand class]] && [NSQuitCommand isSubclassOfClass:[NSScriptCommand class]] && [NSSetCommand isSubclassOfClass:[NSScriptCommand class]], "classes exist");
        CK(NSSaveOptionsYes == 0 && NSSaveOptionsNo == 1 && NSSaveOptionsAsk == 2, "enum values");
        FakeClose *c = [[FakeClose alloc] init];
        CK(c.saveOptions == NSSaveOptionsAsk, "absent argument asks");
        c->args = @{@"SaveOptions": @((unsigned int)'yes ')};
        CK(c.saveOptions == NSSaveOptionsYes, "yes code");
        c->args = @{@"SaveOptions": @((unsigned int)'no  ')};
        CK(c.saveOptions == NSSaveOptionsNo, "no code");
        c->args = @{@"SaveOptions": @((unsigned int)'ask ')};
        CK(c.saveOptions == NSSaveOptionsAsk, "ask code");
        c->args = @{@"SaveOptions": @(NSSaveOptionsNo)};
        CK(c.saveOptions == NSSaveOptionsNo, "enum value");
        c->args = @{@"SaveOptions": @12345678};
        CK(c.saveOptions == NSSaveOptionsAsk, "unknown value asks");
        FakeQuit *q = [[FakeQuit alloc] init];
        q->args = @{@"SaveOptions": @((unsigned int)'yes ')};
        CK(q.saveOptions == NSSaveOptionsYes, "quit command");
        NSQuitCommand *plain = [[NSQuitCommand alloc] init];
        CK(plain.saveOptions == NSSaveOptionsAsk, "command without arguments machinery asks");

        Spec *root = [[Spec alloc] init], *mid = [[Spec alloc] init], *leaf = [[Spec alloc] init];
        root->child = mid; mid->child = leaf;
        NSSetCommand *set = [[NSSetCommand alloc] init];
        CK(set.keySpecifier == nil, "no key specifier initially");
        [set setReceiversSpecifier:root];
        CK(set.keySpecifier == leaf && mid->child == nil && root->child == mid, "innermost child split off");
        Spec *lone = [[Spec alloc] init];
        [set setReceiversSpecifier:lone];
        CK(set.keySpecifier == nil, "a specifier without a child has no key specifier");
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
