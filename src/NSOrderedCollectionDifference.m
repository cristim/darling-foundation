/*
 This file is part of Darling.

 Copyright (C) 2026 Darling Team

 Darling is free software: you can redistribute it and/or modify
 it under the terms of the GNU General Public License as published by
 the Free Software Foundation, either version 3 of the License, or
 (at your option) any later version.

 Darling is distributed in the hope that it will be useful,
 but WITHOUT ANY WARRANTY; without even the implied warranty of
 MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 GNU General Public License for more details.

 You should have received a copy of the GNU General Public License
 along with Darling.  If not, see <http://www.gnu.org/licenses/>.
*/

// NSOrderedCollectionChange, NSOrderedCollectionDifference and the NSArray / NSOrderedSet
// difference methods, from the public headers and documentation.

#import <Foundation/NSOrderedCollectionDifference.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSOrderedSet.h>
#import <Foundation/NSException.h>
#import <Foundation/NSString.h>
#import <Foundation/NSNull.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSValue.h>
#import <stdlib.h>

@implementation NSOrderedCollectionChange {
    id _object;
    NSCollectionChangeType _changeType;
    NSUInteger _index;
    NSUInteger _associatedIndex;
}

@synthesize object = _object, changeType = _changeType, index = _index, associatedIndex = _associatedIndex;

+ (NSOrderedCollectionChange *)changeWithObject:(id)anObject type:(NSCollectionChangeType)type index:(NSUInteger)index
{
    return [[[self alloc] initWithObject:anObject type:type index:index] autorelease];
}

+ (NSOrderedCollectionChange *)changeWithObject:(id)anObject type:(NSCollectionChangeType)type index:(NSUInteger)index associatedIndex:(NSUInteger)associatedIndex
{
    return [[[self alloc] initWithObject:anObject type:type index:index associatedIndex:associatedIndex] autorelease];
}

- (instancetype)initWithObject:(id)anObject type:(NSCollectionChangeType)type index:(NSUInteger)index
{
    return [self initWithObject:anObject type:type index:index associatedIndex:NSNotFound];
}

- (instancetype)initWithObject:(id)anObject type:(NSCollectionChangeType)type index:(NSUInteger)index associatedIndex:(NSUInteger)associatedIndex
{
    if (type != NSCollectionChangeInsert && type != NSCollectionChangeRemove) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedCollectionChange initWithObject:type:index:associatedIndex:]: invalid change type %ld", (long)type];
    }
    if ((self = [super init])) {
        _object = [anObject retain];
        _changeType = type;
        _index = index;
        _associatedIndex = associatedIndex;
    }
    return self;
}

- (void)dealloc
{
    [_object release];
    [super dealloc];
}

- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSOrderedCollectionChange class]]) return NO;
    NSOrderedCollectionChange *o = other;
    return _changeType == o->_changeType && _index == o->_index && _associatedIndex == o->_associatedIndex
        && (_object == o->_object || [_object isEqual:o->_object]);
}

- (NSUInteger)hash
{
    return (_index << 1) ^ (NSUInteger)_changeType ^ [_object hash];
}

- (NSString *)description
{
    return [NSString stringWithFormat:@"<%@: %p> {%@ index %lu, associatedIndex %lu, object %@}", [self class], self,
            _changeType == NSCollectionChangeInsert ? @"insert" : @"remove", (unsigned long)_index,
            (unsigned long)_associatedIndex, _object];
}

@end

static NSInteger changeSortKey(NSOrderedCollectionChange *c)
{
    return (NSInteger)c.index;
}

static NSArray *sortedChanges(NSArray *changes, BOOL descending)
{
    return [changes sortedArrayUsingComparator:^NSComparisonResult(NSOrderedCollectionChange *a, NSOrderedCollectionChange *b) {
        NSInteger x = changeSortKey(a), y = changeSortKey(b);
        if (x == y) return NSOrderedSame;
        return (x < y) == !descending ? NSOrderedAscending : NSOrderedDescending;
    }];
}

@implementation NSOrderedCollectionDifference {
    NSArray *_removals;   // descending by index
    NSArray *_insertions; // ascending by index
}

- (instancetype)init
{
    return [self initWithChanges:@[]];
}

- (instancetype)initWithChanges:(NSArray *)changes
{
    return [self initWithInsertIndexes:[NSIndexSet indexSet] insertedObjects:nil removeIndexes:[NSIndexSet indexSet] removedObjects:nil additionalChanges:changes];
}

- (instancetype)initWithInsertIndexes:(NSIndexSet *)inserts insertedObjects:(NSArray *)insertedObjects removeIndexes:(NSIndexSet *)removes removedObjects:(NSArray *)removedObjects
{
    return [self initWithInsertIndexes:inserts insertedObjects:insertedObjects removeIndexes:removes removedObjects:removedObjects additionalChanges:@[]];
}

- (instancetype)initWithInsertIndexes:(NSIndexSet *)inserts insertedObjects:(NSArray *)insertedObjects removeIndexes:(NSIndexSet *)removes removedObjects:(NSArray *)removedObjects additionalChanges:(NSArray *)changes
{
    if (!inserts || !removes || !changes) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedCollectionDifference initWithInsertIndexes:...]: nil index set or changes array"];
    }
    if ((insertedObjects && [insertedObjects count] != [inserts count]) || (removedObjects && [removedObjects count] != [removes count])) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedCollectionDifference initWithInsertIndexes:...]: object count does not match index count"];
    }

    // QUIRK: a change passed in additionalChanges replaces the change the index sets imply for the same
    // type and index (it carries the object and the move's associated index). Evidence tier: inference
    // from the header; test: nsorderedcollectiondifference.m (test_additional_changes_supersede).
    NSMutableDictionary *byKey = [NSMutableDictionary dictionary];
    NSMutableArray *all = [NSMutableArray array];
    void (^add)(NSOrderedCollectionChange *) = ^(NSOrderedCollectionChange *c) {
        NSString *key = [NSString stringWithFormat:@"%ld:%lu", (long)c.changeType, (unsigned long)c.index];
        NSNumber *prior = byKey[key];
        if (prior) {
            all[[prior unsignedIntegerValue]] = c;
        } else {
            byKey[key] = @([all count]);
            [all addObject:c];
        }
    };
    NSUInteger n = 0;
    for (NSUInteger i = [removes firstIndex]; i != NSNotFound; i = [removes indexGreaterThanIndex:i], n++)
        add([NSOrderedCollectionChange changeWithObject:removedObjects ? removedObjects[n] : nil type:NSCollectionChangeRemove index:i]);
    n = 0;
    for (NSUInteger i = [inserts firstIndex]; i != NSNotFound; i = [inserts indexGreaterThanIndex:i], n++)
        add([NSOrderedCollectionChange changeWithObject:insertedObjects ? insertedObjects[n] : nil type:NSCollectionChangeInsert index:i]);
    // Additional changes must be distinct from each other.
    NSMutableSet *seen = [NSMutableSet set];
    for (NSOrderedCollectionChange *c in changes) {
        NSString *key = [NSString stringWithFormat:@"%ld:%lu", (long)c.changeType, (unsigned long)c.index];
        if ([seen containsObject:key]) {
            [self release];
            [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedCollectionDifference initWithChanges:]: two %@ changes at index %lu",
                c.changeType == NSCollectionChangeInsert ? @"insertion" : @"removal", (unsigned long)c.index];
        }
        [seen addObject:key];
        add(c);
    }

    NSMutableArray *rem = [NSMutableArray array], *ins = [NSMutableArray array];
    for (NSOrderedCollectionChange *c in all)
        [c changeType] == NSCollectionChangeRemove ? [rem addObject:c] : [ins addObject:c];

    // A change that names an associated index must be matched by the opposite change that names it back.
    for (NSOrderedCollectionChange *c in all) {
        if (c.associatedIndex == NSNotFound) continue;
        NSArray *others = c.changeType == NSCollectionChangeRemove ? ins : rem;
        BOOL found = NO;
        for (NSOrderedCollectionChange *o in others)
            if (o.index == c.associatedIndex && o.associatedIndex == c.index) { found = YES; break; }
        if (!found) {
            [self release];
            [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedCollectionDifference initWithChanges:]: change at index %lu has an associated index %lu with no matching change",
                (unsigned long)c.index, (unsigned long)c.associatedIndex];
        }
    }

    if ((self = [super init])) {
        _removals = [sortedChanges(rem, YES) retain];
        _insertions = [sortedChanges(ins, NO) retain];
    }
    return self;
}

- (void)dealloc
{
    [_removals release];
    [_insertions release];
    [super dealloc];
}

- (NSArray *)insertions { return _insertions; }
- (NSArray *)removals { return _removals; }
- (BOOL)hasChanges { return [_removals count] || [_insertions count]; }

// Removals come first, then insertions (the order in which they apply to an array).
- (NSArray *)allChanges
{
    return [_removals arrayByAddingObjectsFromArray:_insertions];
}

- (NSUInteger)countByEnumeratingWithState:(NSFastEnumerationState *)state objects:(id *)stackbuf count:(NSUInteger)len
{
    // The combined array is kept alive by the autorelease pool for the duration of the loop.
    if (state->state == 0) {
        state->extra[0] = (unsigned long)[self allChanges];
    }
    return [(NSArray *)state->extra[0] countByEnumeratingWithState:state objects:stackbuf count:len];
}

- (NSOrderedCollectionDifference *)differenceByTransformingChangesWithBlock:(NSOrderedCollectionChange *(^)(NSOrderedCollectionChange *))block
{
    NSMutableArray *out = [NSMutableArray array];
    for (NSOrderedCollectionChange *c in [self allChanges]) {
        NSOrderedCollectionChange *t = block(c);
        if (t) [out addObject:t]; // a nil result drops the change
    }
    return [[[NSOrderedCollectionDifference alloc] initWithChanges:out] autorelease];
}

- (instancetype)inverseDifference
{
    NSMutableArray *out = [NSMutableArray array];
    for (NSOrderedCollectionChange *c in [self allChanges]) {
        NSCollectionChangeType t = c.changeType == NSCollectionChangeInsert ? NSCollectionChangeRemove : NSCollectionChangeInsert;
        [out addObject:[NSOrderedCollectionChange changeWithObject:c.object type:t index:c.index associatedIndex:c.associatedIndex]];
    }
    return [[[[self class] alloc] initWithChanges:out] autorelease];
}

- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSOrderedCollectionDifference class]]) return NO;
    NSOrderedCollectionDifference *o = other;
    return [_removals isEqual:o->_removals] && [_insertions isEqual:o->_insertions];
}

- (NSUInteger)hash
{
    return [_removals count] * 31 + [_insertions count];
}

- (NSString *)description
{
    return [NSString stringWithFormat:@"<%@: %p> {removals %@, insertions %@}", [self class], self, _removals, _insertions];
}

@end

// Myers' O(ND) shortest edit script. `eq(i, j)` compares element i of the old sequence with element j of the new one.
static void computeEdits(NSUInteger n, NSUInteger m, BOOL (^eq)(NSUInteger, NSUInteger), NSMutableIndexSet *removes, NSMutableIndexSet *inserts)
{
    if (n == 0) { if (m) [inserts addIndexesInRange:NSMakeRange(0, m)]; return; }
    if (m == 0) { [removes addIndexesInRange:NSMakeRange(0, n)]; return; }
    NSInteger max = (NSInteger)(n + m), width = 2 * max + 1;
    NSInteger *v = calloc(width, sizeof(NSInteger));
    NSInteger **trace = calloc(max + 1, sizeof(NSInteger *));
    NSInteger found = -1;
    for (NSInteger d = 0; d <= max && found < 0; d++) {
        trace[d] = malloc(width * sizeof(NSInteger));
        for (NSInteger k = -d; k <= d; k += 2) {
            NSInteger x;
            if (k == -d || (k != d && v[max + k - 1] < v[max + k + 1])) x = v[max + k + 1];
            else x = v[max + k - 1] + 1;
            NSInteger y = x - k;
            while (x < (NSInteger)n && y < (NSInteger)m && eq((NSUInteger)x, (NSUInteger)y)) { x++; y++; }
            v[max + k] = x;
            if (x >= (NSInteger)n && y >= (NSInteger)m) { found = d; break; }
        }
        memcpy(trace[d], v, width * sizeof(NSInteger));
    }
    NSInteger x = (NSInteger)n, y = (NSInteger)m;
    for (NSInteger d = found; d > 0; d--) {
        NSInteger *pv = trace[d - 1];
        NSInteger k = x - y, prevK;
        if (k == -d || (k != d && pv[max + k - 1] < pv[max + k + 1])) prevK = k + 1; else prevK = k - 1;
        NSInteger prevX = pv[max + prevK], prevY = prevX - prevK;
        while (x > prevX && y > prevY) { x--; y--; }
        if (x == prevX) [inserts addIndex:(NSUInteger)prevY]; else [removes addIndex:(NSUInteger)prevX];
        x = prevX; y = prevY;
    }
    for (NSInteger d = 0; d <= max; d++) free(trace[d]);
    free(trace);
    free(v);
}

static NSOrderedCollectionDifference *makeDifference(NSArray *oldObjects, NSArray *newObjects, NSOrderedCollectionDifferenceCalculationOptions options, BOOL (^test)(id, id))
{
    NSMutableIndexSet *removes = [NSMutableIndexSet indexSet], *inserts = [NSMutableIndexSet indexSet];
    computeEdits([oldObjects count], [newObjects count], ^BOOL(NSUInteger i, NSUInteger j) {
        id a = oldObjects[i], b = newObjects[j];
        return test ? test(a, b) : (a == b || [a isEqual:b]);
    }, removes, inserts);

    NSMutableArray *changes = [NSMutableArray array];
    BOOL omitOld = options & NSOrderedCollectionDifferenceCalculationOmitRemovedObjects;
    BOOL omitNew = options & NSOrderedCollectionDifferenceCalculationOmitInsertedObjects;
    NSMutableDictionary *assoc = nil; // removal index -> insertion index
    if (options & NSOrderedCollectionDifferenceCalculationInferMoves) {
        // A move is a removal and an insertion that are equivalent to each other and to nothing else
        // among the removed and inserted elements.
        assoc = [NSMutableDictionary dictionary];
        NSArray *rl = nil, *il = nil;
        NSMutableArray *r = [NSMutableArray array], *i2 = [NSMutableArray array];
        for (NSUInteger i = [removes firstIndex]; i != NSNotFound; i = [removes indexGreaterThanIndex:i]) [r addObject:@(i)];
        for (NSUInteger i = [inserts firstIndex]; i != NSNotFound; i = [inserts indexGreaterThanIndex:i]) [i2 addObject:@(i)];
        rl = r; il = i2;
        for (NSNumber *ri in rl) {
            id a = oldObjects[[ri unsignedIntegerValue]];
            NSNumber *match = nil; NSUInteger matches = 0;
            for (NSNumber *ii in il) {
                id b = newObjects[[ii unsignedIntegerValue]];
                if (test ? test(a, b) : (a == b || [a isEqual:b])) { match = ii; matches++; }
            }
            if (matches != 1) continue;
            NSUInteger back = 0;
            for (NSNumber *rj in rl) {
                id a2 = oldObjects[[rj unsignedIntegerValue]];
                id b = newObjects[[match unsignedIntegerValue]];
                if (test ? test(a2, b) : (a2 == b || [a2 isEqual:b])) back++;
            }
            if (back == 1) assoc[ri] = match;
        }
    }
    NSMutableDictionary *back = [NSMutableDictionary dictionary];
    [assoc enumerateKeysAndObjectsUsingBlock:^(NSNumber *k, NSNumber *val, BOOL *stop) { back[val] = k; }];
    for (NSUInteger i = [removes firstIndex]; i != NSNotFound; i = [removes indexGreaterThanIndex:i]) {
        NSNumber *a = assoc[@(i)];
        [changes addObject:[NSOrderedCollectionChange changeWithObject:omitOld ? nil : oldObjects[i] type:NSCollectionChangeRemove index:i associatedIndex:a ? [a unsignedIntegerValue] : NSNotFound]];
    }
    for (NSUInteger i = [inserts firstIndex]; i != NSNotFound; i = [inserts indexGreaterThanIndex:i]) {
        NSNumber *a = back[@(i)];
        [changes addObject:[NSOrderedCollectionChange changeWithObject:omitNew ? nil : newObjects[i] type:NSCollectionChangeInsert index:i associatedIndex:a ? [a unsignedIntegerValue] : NSNotFound]];
    }
    return [[[NSOrderedCollectionDifference alloc] initWithChanges:changes] autorelease];
}

// Applies removals (descending) then insertions (ascending). Returns nil with *reason set when the
// difference does not fit the collection.
static NSMutableArray *applyToArray(NSArray *source, NSOrderedCollectionDifference *difference, NSString **reason, BOOL *rangeProblem)
{
    NSMutableArray *result = [[source mutableCopy] autorelease];
    for (NSOrderedCollectionChange *c in difference.removals) {
        if (c.index >= [result count]) {
            *reason = [NSString stringWithFormat:@"removal index %lu beyond the end of the collection (count %lu)", (unsigned long)c.index, (unsigned long)[result count]];
            *rangeProblem = YES;
            return nil;
        }
        [result removeObjectAtIndex:c.index];
    }
    for (NSOrderedCollectionChange *c in difference.insertions) {
        if (c.index > [result count]) {
            *reason = [NSString stringWithFormat:@"insertion index %lu beyond the end of the collection (count %lu)", (unsigned long)c.index, (unsigned long)[result count]];
            *rangeProblem = YES;
            return nil;
        }
        if (!c.object) {
            *reason = [NSString stringWithFormat:@"insertion at index %lu carries no object", (unsigned long)c.index];
            *rangeProblem = NO;
            return nil;
        }
        [result insertObject:c.object atIndex:c.index];
    }
    return result;
}

@implementation NSArray (NSArrayDiffing)

- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other withOptions:(NSOrderedCollectionDifferenceCalculationOptions)options usingEquivalenceTest:(BOOL (^)(id, id))block
{
    if (!other) [NSException raise:NSInvalidArgumentException format:@"*** -[NSArray differenceFromArray:]: nil array"];
    return makeDifference(other, self, options, block);
}

- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other withOptions:(NSOrderedCollectionDifferenceCalculationOptions)options
{
    return [self differenceFromArray:other withOptions:options usingEquivalenceTest:nil];
}

- (NSOrderedCollectionDifference *)differenceFromArray:(NSArray *)other
{
    return [self differenceFromArray:other withOptions:0 usingEquivalenceTest:nil];
}

- (NSArray *)arrayByApplyingDifference:(NSOrderedCollectionDifference *)difference
{
    NSString *reason; BOOL range;
    NSMutableArray *r = applyToArray(self, difference, &reason, &range);
    return r ? [[r copy] autorelease] : nil;
}

@end

@implementation NSMutableArray (NSMutableArrayDiffing)

- (void)applyDifference:(NSOrderedCollectionDifference *)difference
{
    NSString *reason; BOOL range;
    NSMutableArray *r = applyToArray(self, difference, &reason, &range);
    if (!r) [NSException raise:range ? NSRangeException : NSInvalidArgumentException format:@"*** -[NSMutableArray applyDifference:]: %@", reason];
    [self setArray:r];
}

@end

@implementation NSOrderedSet (NSOrderedSetDiffing)

- (NSOrderedCollectionDifference *)differenceFromOrderedSet:(NSOrderedSet *)other withOptions:(NSOrderedCollectionDifferenceCalculationOptions)options usingEquivalenceTest:(BOOL (^)(id, id))block
{
    if (!other) [NSException raise:NSInvalidArgumentException format:@"*** -[NSOrderedSet differenceFromOrderedSet:]: nil ordered set"];
    return makeDifference([other array], [self array], options, block);
}

- (NSOrderedCollectionDifference *)differenceFromOrderedSet:(NSOrderedSet *)other withOptions:(NSOrderedCollectionDifferenceCalculationOptions)options
{
    return [self differenceFromOrderedSet:other withOptions:options usingEquivalenceTest:nil];
}

- (NSOrderedCollectionDifference *)differenceFromOrderedSet:(NSOrderedSet *)other
{
    return [self differenceFromOrderedSet:other withOptions:0 usingEquivalenceTest:nil];
}

// QUIRK: a set cannot hold an inserted member twice; a difference that would insert a member the set
// already holds after the removals does not fit, so it yields nil (raises for the mutable variant).
// Evidence tier: inference from NSMutableOrderedSet insertObject:atIndex: documentation.
static NSOrderedSet *applyToSet(NSOrderedSet *source, NSOrderedCollectionDifference *difference, NSString **reason, BOOL *range)
{
    NSMutableArray *list = [NSMutableArray arrayWithArray:[source array]];
    NSMutableArray *res = applyToArray(list, difference, reason, range);
    if (!res) return nil;
    NSOrderedSet *set = [NSOrderedSet orderedSetWithArray:res];
    if ([set count] != [res count]) {
        *reason = @"the difference inserts a member the ordered set already contains";
        *range = NO;
        return nil;
    }
    return set;
}

- (NSOrderedSet *)orderedSetByApplyingDifference:(NSOrderedCollectionDifference *)difference
{
    NSString *reason; BOOL range;
    return applyToSet(self, difference, &reason, &range);
}

@end

@implementation NSMutableOrderedSet (NSMutableOrderedSetDiffing)

- (void)applyDifference:(NSOrderedCollectionDifference *)difference
{
    NSString *reason; BOOL range;
    NSOrderedSet *r = applyToSet(self, difference, &reason, &range);
    if (!r) [NSException raise:range ? NSRangeException : NSInvalidArgumentException format:@"*** -[NSMutableOrderedSet applyDifference:]: %@", reason];
    [self removeAllObjects];
    [self addObjectsFromArray:[r array]];
}

@end
