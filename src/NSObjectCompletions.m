// NSObject key-value coding validation, scripting key-value coding and comparison methods declared in the public
// Foundation headers. Behaviour follows the header and documentation.

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

NSString * const NSOperationNotSupportedForKeyException = @"NSOperationNotSupportedForKeyException";

@implementation NSObject (DarlingKVCCompletions)

// Documented: a subclass overrides this to receive change notifications; the default implementation does not
// handle them, and an observer that does not override it has a bug, so it raises.
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context
{
    [NSException raise:NSInternalInconsistencyException format:@"<%@: %p>: An -observeValueForKeyPath:ofObject:change:context: message was received but not handled.\nKey path: %@\nObserved object: %@\nChange: %@\nContext: %p", NSStringFromClass([self class]), self, keyPath, object, change, context];
}

// Documented: looks for a -validate<Key>:error: method; without one the value is valid.
- (BOOL)validateValue:(id *)ioValue forKey:(NSString *)key error:(NSError **)outError
{
    if ([key length] == 0)
        return YES;
    NSString *capital = [[[key substringToIndex:1] uppercaseString] stringByAppendingString:[key substringFromIndex:1]];
    SEL validator = NSSelectorFromString([NSString stringWithFormat:@"validate%@:error:", capital]);
    if (![self respondsToSelector:validator])
        return YES;
    BOOL (*imp)(id, SEL, id *, NSError **) = (BOOL (*)(id, SEL, id *, NSError **))[self methodForSelector:validator];
    return imp(self, validator, ioValue, outError);
}

// Documented: the key path is followed to the object that owns the last key, which validates the value.
- (BOOL)validateValue:(id *)ioValue forKeyPath:(NSString *)keyPath error:(NSError **)outError
{
    NSRange dot = [keyPath rangeOfString:@"." options:NSBackwardsSearch];
    if (dot.location == NSNotFound)
        return [self validateValue:ioValue forKey:keyPath error:outError];
    id owner = [self valueForKeyPath:[keyPath substringToIndex:dot.location]];
    return [owner validateValue:ioValue forKey:[keyPath substringFromIndex:dot.location + 1] error:outError];
}

- (NSDictionary *)valuesForKeys:(NSArray *)keys
{
    NSMutableDictionary *result = [NSMutableDictionary dictionaryWithCapacity:[keys count]];
    for (NSString *key in keys)
        result[key] = [self valueForKey:key] ?: [NSNull null];
    return result;
}

// The deprecated NSDeprecatedKeyValueCoding names, kept for existing callers: takeValue:forKeyPath: is
// -setValue:forKeyPath:, and takeValuesFromDictionary: is -setValuesForKeysWithDictionary:.
- (void)takeValue:(id)value forKeyPath:(NSString *)keyPath
{
    [self setValue:value forKeyPath:keyPath];
}

- (void)takeValuesFromDictionary:(NSDictionary *)properties
{
    [self setValuesForKeysWithDictionary:properties];
}

#pragma mark Scripting key-value coding

// Index and name based access to to-many properties, expressed over the mutable array proxy of the key.
- (id)valueAtIndex:(NSUInteger)index inPropertyWithKey:(NSString *)key
{
    id collection = [self valueForKey:key];
    if ([collection isKindOfClass:[NSArray class]])
        return index < [collection count] ? [collection objectAtIndex:index] : nil;
    return index == 0 ? collection : nil;
}

- (id)valueWithName:(NSString *)name inPropertyWithKey:(NSString *)key
{
    for (id item in [self valueForKey:key])
        if ([[item valueForKey:@"name"] isEqual:name])
            return item;
    return nil;
}

- (id)valueWithUniqueID:(id)uniqueID inPropertyWithKey:(NSString *)key
{
    for (id item in [self valueForKey:key])
        if ([[item valueForKey:@"uniqueID"] isEqual:uniqueID])
            return item;
    return nil;
}

- (void)insertValue:(id)value atIndex:(NSUInteger)index inPropertyWithKey:(NSString *)key
{
    [[self mutableArrayValueForKey:key] insertObject:value atIndex:index];
}

- (void)insertValue:(id)value inPropertyWithKey:(NSString *)key
{
    [[self mutableArrayValueForKey:key] addObject:value];
}

- (void)removeValueAtIndex:(NSUInteger)index fromPropertyWithKey:(NSString *)key
{
    [[self mutableArrayValueForKey:key] removeObjectAtIndex:index];
}

- (void)replaceValueAtIndex:(NSUInteger)index inPropertyWithKey:(NSString *)key withValue:(id)value
{
    [[self mutableArrayValueForKey:key] replaceObjectAtIndex:index withObject:value];
}

@end
