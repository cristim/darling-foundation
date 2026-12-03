// NSLocalizedNumberFormatRule and NSSecureUnarchiveFromDataTransformer.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)


int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        BOOL raised = NO;
        // number format rule
        NSLocalizedNumberFormatRule *rule = [NSLocalizedNumberFormatRule automatic];
        CK(rule && rule == [NSLocalizedNumberFormatRule automatic] && [rule copy] == rule, "automatic rule is shared");
        NSData *data = [NSKeyedArchiver archivedDataWithRootObject:rule requiringSecureCoding:YES error:NULL];
        id back = [NSKeyedUnarchiver unarchivedObjectOfClass:[NSLocalizedNumberFormatRule class] fromData:data error:NULL];
        CK([back isEqual:rule], "rule round trip");

        // secure unarchive transformer
        NSValueTransformer *t = [NSValueTransformer valueTransformerForName:NSSecureUnarchiveFromDataTransformerName];
        CK([t isKindOfClass:[NSSecureUnarchiveFromDataTransformer class]], "registered by name");
        CK([NSValueTransformer valueTransformerForName:@"NSSecureUnarchiveFromDataTransformer"] != nil, "found by class name");
        NSArray *classes = [NSSecureUnarchiveFromDataTransformer allowedTopLevelClasses];
        CK([classes containsObject:[NSArray class]] && [classes containsObject:[NSUUID class]] && [classes count] == 10, "default allowed classes");
        id value = @{@"a": @[@1, @"two"]};
        NSData *packed = [t reverseTransformedValue:value];
        CK([packed isKindOfClass:[NSData class]], "reverse transform archives");
        CK([[t transformedValue:packed] isEqual:value], "transform unarchives");
        CK([t transformedValue:nil] == nil && [t reverseTransformedValue:nil] == nil, "nil passes through");
        NSData *notAllowed = [NSKeyedArchiver archivedDataWithRootObject:[NSIndexSet indexSetWithIndex:1] requiringSecureCoding:YES error:NULL];
        CK([t transformedValue:notAllowed] == nil, "class outside the allowed list is refused");
        raised = NO;
        @try { [t transformedValue:@"not data"]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "non-data input raises");
        CK([NSSecureUnarchiveFromDataTransformer allowsReverseTransformation], "allows reverse");
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
