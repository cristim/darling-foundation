// NSOrderedCollectionChange / NSOrderedCollectionDifference and the NSArray / NSOrderedSet difference API.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)

static void test_change(void)
{
    NSOrderedCollectionChange *c = [NSOrderedCollectionChange changeWithObject:@"a" type:NSCollectionChangeInsert index:3];
    CK([c.object isEqual:@"a"] && c.changeType == NSCollectionChangeInsert && c.index == 3 && c.associatedIndex == NSNotFound, "plain change fields");
    NSOrderedCollectionChange *m = [NSOrderedCollectionChange changeWithObject:nil type:NSCollectionChangeRemove index:1 associatedIndex:7];
    CK(m.object == nil && m.associatedIndex == 7, "move half");
    BOOL raised = NO;
    @try { [[NSOrderedCollectionChange alloc] initWithObject:@"x" type:(NSCollectionChangeType)5 index:0]; } @catch (NSException *e) { raised = [e.name isEqual:NSInvalidArgumentException]; }
    CK(raised, "invalid change type raises");
}

static void test_diff_roundtrip(void)
{
    NSArray *old = @[@"a", @"b", @"c", @"d", @"e"], *neu = @[@"b", @"x", @"c", @"e", @"f", @"a"];
    NSOrderedCollectionDifference *d = [neu differenceFromArray:old];
    CK(d.hasChanges, "has changes");
    CK([[old arrayByApplyingDifference:d] isEqualToArray:neu], "apply difference gives the new array: %s", [[[old arrayByApplyingDifference:d] description] UTF8String]);
    CK([[neu arrayByApplyingDifference:[d inverseDifference]] isEqualToArray:old], "inverse difference restores the old array");
    // removals descending, insertions ascending
    NSUInteger prev = NSNotFound;
    for (NSOrderedCollectionChange *c in d.removals) { CK(prev == NSNotFound || c.index < prev, "removals descend"); prev = c.index; }
    prev = 0; BOOL first = YES;
    for (NSOrderedCollectionChange *c in d.insertions) { CK(first || c.index > prev, "insertions ascend"); prev = c.index; first = NO; }
    // minimal: a,d removed (2) ; x,f,a inserted (3)... LCS of old/new is b,c,e (3) => 2 removals + 3 insertions
    CK([d.removals count] == 2 && [d.insertions count] == 3, "minimal edit script (%lu/%lu)", (unsigned long)[d.removals count], (unsigned long)[d.insertions count]);
    // fast enumeration: removals first, then insertions
    NSMutableArray *seen = [NSMutableArray array];
    for (NSOrderedCollectionChange *c in d) [seen addObject:@(c.changeType)];
    CK([seen count] == 5 && [seen[0] integerValue] == NSCollectionChangeRemove && [seen[4] integerValue] == NSCollectionChangeInsert, "enumeration order");
    NSMutableArray *m = [old mutableCopy];
    [m applyDifference:d];
    CK([m isEqualToArray:neu], "mutable applyDifference");
}

static void test_options(void)
{
    NSArray *old = @[@"a", @"b", @"c"], *neu = @[@"c", @"a", @"b"];
    NSOrderedCollectionDifference *d = [neu differenceFromArray:old withOptions:NSOrderedCollectionDifferenceCalculationOmitInsertedObjects | NSOrderedCollectionDifferenceCalculationOmitRemovedObjects];
    CK([d.insertions count] > 0, "has insertions");
    for (NSOrderedCollectionChange *c in d.insertions) CK(c.object == nil, "inserted object omitted");
    for (NSOrderedCollectionChange *c in d.removals) CK(c.object == nil, "removed object omitted");
    CK([old arrayByApplyingDifference:d] == nil, "difference without inserted objects cannot be applied");
    BOOL raised = NO;
    @try { NSMutableArray *m = [old mutableCopy]; [m applyDifference:d]; } @catch (NSException *e) { raised = YES; }
    CK(raised, "mutable apply of an object-less difference raises");

    NSOrderedCollectionDifference *mv = [neu differenceFromArray:old withOptions:NSOrderedCollectionDifferenceCalculationInferMoves];
    NSUInteger moves = 0;
    for (NSOrderedCollectionChange *c in mv) if (c.associatedIndex != NSNotFound) moves++;
    CK(moves == 2, "c moved to the front is one removal + one insertion (%lu halves)", (unsigned long)moves);
    CK([[old arrayByApplyingDifference:mv] isEqualToArray:neu], "difference with moves still applies");
    NSOrderedCollectionDifference *none = [neu differenceFromArray:old];
    for (NSOrderedCollectionChange *c in none) CK(c.associatedIndex == NSNotFound, "no moves by default");

    // equivalence test: case-insensitive
    NSOrderedCollectionDifference *ci = [@[@"A", @"B"] differenceFromArray:@[@"a", @"b"] withOptions:0 usingEquivalenceTest:^BOOL(id x, id y) { return [x caseInsensitiveCompare:y] == NSOrderedSame; }];
    CK(!ci.hasChanges, "equivalence test makes the arrays equal");
    CK(([@[@1, @2] differenceFromArray:@[@1, @2]].hasChanges == NO), "equal arrays have no changes");
}

static void test_init_validation(void)
{
    NSOrderedCollectionDifference *d = [[NSOrderedCollectionDifference alloc] initWithInsertIndexes:[NSIndexSet indexSetWithIndex:1] insertedObjects:@[@"n"] removeIndexes:[NSIndexSet indexSetWithIndex:0] removedObjects:@[@"o"]];
    CK([d.insertions count] == 1 && [d.removals count] == 1, "index-set init");
    CK(([[@[@"o", @"z"] arrayByApplyingDifference:d] isEqualToArray:(@[@"z", @"n"])]), "applies: %s", [[[@[@"o", @"z"] arrayByApplyingDifference:d] description] UTF8String]);
    BOOL raised = NO;
    @try { (void)[[NSOrderedCollectionDifference alloc] initWithInsertIndexes:[NSIndexSet indexSetWithIndex:1] insertedObjects:@[@"a", @"b"] removeIndexes:[NSIndexSet indexSet] removedObjects:nil]; } @catch (NSException *e) { raised = YES; }
    CK(raised, "object count mismatch raises");
    raised = NO;
    @try { (void)[[NSOrderedCollectionDifference alloc] initWithChanges:@[[NSOrderedCollectionChange changeWithObject:@"a" type:NSCollectionChangeInsert index:0], [NSOrderedCollectionChange changeWithObject:@"b" type:NSCollectionChangeInsert index:0]]]; } @catch (NSException *e) { raised = YES; }
    CK(raised, "duplicate insertion index raises");
    raised = NO;
    @try { (void)[[NSOrderedCollectionDifference alloc] initWithChanges:@[[NSOrderedCollectionChange changeWithObject:@"a" type:NSCollectionChangeInsert index:0 associatedIndex:4]]]; } @catch (NSException *e) { raised = YES; }
    CK(raised, "unmatched associated index raises");
    // test_additional_changes_supersede
    NSOrderedCollectionDifference *s = [[NSOrderedCollectionDifference alloc] initWithInsertIndexes:[NSIndexSet indexSetWithIndex:2] insertedObjects:nil removeIndexes:[NSIndexSet indexSetWithIndex:0] removedObjects:nil additionalChanges:@[[NSOrderedCollectionChange changeWithObject:@"q" type:NSCollectionChangeInsert index:2 associatedIndex:0], [NSOrderedCollectionChange changeWithObject:@"q" type:NSCollectionChangeRemove index:0 associatedIndex:2]]];
    CK([s.insertions count] == 1 && [[s.insertions[0] object] isEqual:@"q"] && [s.insertions[0] associatedIndex] == 0, "additional change supersedes the implied one");
    CK((![[NSOrderedCollectionDifference alloc] initWithChanges:@[]].hasChanges), "empty difference has no changes");
    NSOrderedCollectionDifference *t = [d differenceByTransformingChangesWithBlock:^NSOrderedCollectionChange *(NSOrderedCollectionChange *c) {
        return [NSOrderedCollectionChange changeWithObject:[c.object uppercaseString] type:c.changeType index:c.index associatedIndex:c.associatedIndex];
    }];
    CK([[t.insertions[0] object] isEqual:@"N"] && [[t.removals[0] object] isEqual:@"O"], "transformed objects");
    CK([d isEqual:[d inverseDifference]] == NO && [[d inverseDifference].insertions count] == 1, "inverse swaps kinds");
    CK([[[d inverseDifference] inverseDifference] isEqual:d], "double inverse is equal");
}

static void test_out_of_range(void)
{
    NSOrderedCollectionDifference *d = [[NSOrderedCollectionDifference alloc] initWithChanges:@[[NSOrderedCollectionChange changeWithObject:@"z" type:NSCollectionChangeRemove index:9]]];
    CK(([@[@"a"] arrayByApplyingDifference:d] == nil), "out-of-range removal gives nil");
    BOOL raised = NO;
    @try { NSMutableArray *m = [@[@"a"] mutableCopy]; [m applyDifference:d]; } @catch (NSException *e) { raised = [e.name isEqual:NSRangeException]; }
    CK(raised, "mutable apply raises NSRangeException");
}

static void test_ordered_set(void)
{
    NSOrderedSet *old = [NSOrderedSet orderedSetWithArray:@[@"a", @"b", @"c"]], *neu = [NSOrderedSet orderedSetWithArray:@[@"c", @"b", @"d"]];
    NSOrderedCollectionDifference *d = [neu differenceFromOrderedSet:old];
    CK([[old orderedSetByApplyingDifference:d] isEqualToOrderedSet:neu], "ordered set difference applies");
    NSMutableOrderedSet *m = [old mutableCopy];
    [m applyDifference:d];
    CK([m isEqualToOrderedSet:neu], "mutable ordered set apply");
    NSOrderedCollectionDifference *dup = [[NSOrderedCollectionDifference alloc] initWithChanges:@[[NSOrderedCollectionChange changeWithObject:@"a" type:NSCollectionChangeInsert index:0]]];
    CK([old orderedSetByApplyingDifference:dup] == nil, "inserting an existing member gives nil");
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        test_change();
        test_diff_roundtrip();
        test_options();
        test_init_validation();
        test_out_of_range();
        test_ordered_set();
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
