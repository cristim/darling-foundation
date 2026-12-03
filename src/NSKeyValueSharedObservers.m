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

// NSKeyValueSharedObservers: a set of (observer, key, options, context) entries recorded once per
// observable class and applied to any number of instances with -setSharedObservers:.
// QUIRK: observers are not retained (as with -addObserver:forKeyPath:options:context:), and the
// observable class is only checked to be an NSObject subclass. Evidence tier: inference from the header.
// Test: nskeyvaluesharedobservers.m.

#import <Foundation/NSKeyValueSharedObservers.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSException.h>
#import <Foundation/NSString.h>
#import <objc/runtime.h>

@interface _NSSharedObserverEntry : NSObject {
@public
    NSObject *observer; // not retained
    NSString *key;
    NSKeyValueObservingOptions options;
    void *context;
}
@end

@implementation _NSSharedObserverEntry
- (void)dealloc { [key release]; [super dealloc]; }
@end

@interface NSKeyValueSharedObserversSnapshot () {
@public
    NSArray *_entries;
}
- (instancetype)initWithEntries:(NSArray *)entries;
@end

@implementation NSKeyValueSharedObserversSnapshot

- (instancetype)initWithEntries:(NSArray *)entries
{
    if ((self = [super init])) _entries = [entries copy];
    return self;
}

- (id)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"-[NSKeyValueSharedObserversSnapshot init] is unavailable"]; return nil; }
+ (id)new { [NSException raise:NSInvalidArgumentException format:@"+[NSKeyValueSharedObserversSnapshot new] is unavailable"]; return nil; }
- (void)dealloc { [_entries release]; [super dealloc]; }

@end

@implementation NSKeyValueSharedObservers {
    Class _observableClass;
    NSMutableArray *_entries;
}

- (id)initWithObservableClass:(Class)observableClass
{
    if (!observableClass || ![observableClass isSubclassOfClass:[NSObject class]]) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSKeyValueSharedObservers initWithObservableClass:]: %@ is not an NSObject subclass", observableClass];
    }
    if ((self = [super init])) {
        _observableClass = observableClass;
        _entries = [[NSMutableArray alloc] init];
    }
    return self;
}

- (id)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"-[NSKeyValueSharedObservers init] is unavailable"]; return nil; }
+ (id)new { [NSException raise:NSInvalidArgumentException format:@"+[NSKeyValueSharedObservers new] is unavailable"]; return nil; }
- (void)dealloc { [_entries release]; [super dealloc]; }

- (void)addSharedObserver:(NSObject *)observer forKey:(NSString *)key options:(NSKeyValueObservingOptions)options context:(void *)context
{
    if (!observer || !key) [NSException raise:NSInvalidArgumentException format:@"*** -[NSKeyValueSharedObservers addSharedObserver:forKey:options:context:]: nil observer or key"];
    _NSSharedObserverEntry *e = [[[_NSSharedObserverEntry alloc] init] autorelease];
    e->observer = observer;
    e->key = [key copy];
    e->options = options;
    e->context = context;
    [_entries addObject:e];
}

- (NSKeyValueSharedObserversSnapshot *)snapshot
{
    return [[[NSKeyValueSharedObserversSnapshot alloc] initWithEntries:_entries] autorelease];
}

@end

static const char appliedKey;

@implementation NSObject (NSKeyValueSharedObserverRegistration)

- (void)setSharedObservers:(NSKeyValueSharedObserversSnapshot *)snapshot
{
    NSArray *applied = objc_getAssociatedObject(self, &appliedKey);
    for (_NSSharedObserverEntry *e in applied) [self removeObserver:e->observer forKeyPath:e->key context:e->context];
    NSArray *entries = snapshot ? snapshot->_entries : nil;
    for (_NSSharedObserverEntry *e in entries) [self addObserver:e->observer forKeyPath:e->key options:e->options context:e->context];
    objc_setAssociatedObject(self, &appliedKey, entries, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

@end
