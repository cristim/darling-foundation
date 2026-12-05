// NSKeyValueSharedObservers, NSLocalizedNumberFormatRule, NSSecureUnarchiveFromDataTransformer.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

@interface Model : NSObject { @public NSString *name; NSInteger count; } @end
@implementation Model @end
@interface Watcher : NSObject { @public NSMutableArray *seen; } @end
@implementation Watcher
- (void)observeValueForKeyPath:(NSString *)k ofObject:(id)o change:(NSDictionary *)c context:(void *)ctx { [seen addObject:[NSString stringWithFormat:@"%@:%@:%p", k, c[NSKeyValueChangeNewKey], ctx]]; }
@end
@interface Doc : NSObject @property (copy) NSString *title; @property NSInteger pages; @end
@implementation Doc @end

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        // shared observers
        Watcher *w = [[Watcher alloc] init]; w->seen = [NSMutableArray array];
        NSKeyValueSharedObservers *so = [[NSKeyValueSharedObservers alloc] initWithObservableClass:[Doc class]];
        [so addSharedObserver:w forKey:@"title" options:NSKeyValueObservingOptionNew context:(void *)0x10];
        [so addSharedObserver:w forKey:@"pages" options:NSKeyValueObservingOptionNew context:NULL];
        NSKeyValueSharedObserversSnapshot *snap = [so snapshot];
        CK(snap != nil, "snapshot");
        Doc *d1 = [[Doc alloc] init], *d2 = [[Doc alloc] init];
        [d1 setSharedObservers:snap]; [d2 setSharedObservers:snap];
        d1.title = @"x"; d2.pages = 3;
        CK([w->seen count] == 2 && [w->seen[0] hasPrefix:@"title:x:"] && [w->seen[1] hasPrefix:@"pages:3:"], "observers fire on each instance: %s", [[w->seen description] UTF8String]);
        [so addSharedObserver:w forKey:@"title" options:0 context:NULL]; // not in the earlier snapshot
        [w->seen removeAllObjects];
        d1.pages = 9;
        CK([w->seen count] == 1, "earlier snapshot is unchanged by later additions");
        [d1 setSharedObservers:nil];
        [w->seen removeAllObjects];
        d1.title = @"y";
        CK([w->seen count] == 0, "nil snapshot removes the observers");
        [d2 setSharedObservers:nil];
        BOOL raised = NO;
        @try { (void)[[NSKeyValueSharedObservers alloc] initWithObservableClass:Nil]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "nil class raises");
        raised = NO;
        @try { [so addSharedObserver:nil forKey:@"k" options:0 context:NULL]; } @catch (NSException *e) { raised = YES; }
        CK(raised, "nil observer raises");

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
