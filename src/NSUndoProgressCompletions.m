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

// NSUndoManager action state (counts, discardable flag, user info) and NSProgress publishing, from the public headers
// and documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

#pragma mark - NSUndoManager

static char DarlingUndoDiscardableKey, DarlingUndoUserInfoKey, DarlingUndoNextDiscardableKey;

@interface NSUndoManager (DarlingActionState)
- (id)_darlingGroupForStack:(NSMutableArray *)stack;
@end

@implementation NSUndoManager (DarlingPublicCompletions)

- (NSUInteger)undoCount { return [_undoStack count]; }
- (NSUInteger)redoCount { return [_redoStack count]; }

// QUIRK: the documentation gives the methods but not where the state is kept; it is kept as associated objects on the
// undo group that holds the action. Evidence tier: inference. Test: tests/nsundo-progress-completions.m
// Action state lives on the undo group that holds the action: the group being recorded for the setters, the most
// recent group of the undo or redo stack for the queries.
- (id)_darlingGroupForStack:(NSMutableArray *)stack
{
    return [stack lastObject];
}

- (void)setActionIsDiscardable:(BOOL)discardable
{
    id group = _currentGroup ?: [_undoStack lastObject];
    if (group)
        objc_setAssociatedObject(group, &DarlingUndoDiscardableKey, @(discardable), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (BOOL)undoActionIsDiscardable
{
    return [objc_getAssociatedObject([_undoStack lastObject], &DarlingUndoDiscardableKey) boolValue];
}

- (BOOL)redoActionIsDiscardable
{
    return [objc_getAssociatedObject([_redoStack lastObject], &DarlingUndoDiscardableKey) boolValue];
}

- (void)setActionUserInfoValue:(id)value forKey:(NSString *)key
{
    id group = _currentGroup ?: [_undoStack lastObject];
    if (!group)
        return;
    NSMutableDictionary *info = objc_getAssociatedObject(group, &DarlingUndoUserInfoKey);
    if (!info)
    {
        info = [NSMutableDictionary dictionary];
        objc_setAssociatedObject(group, &DarlingUndoUserInfoKey, info, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (value)
        info[key] = value;
    else
        [info removeObjectForKey:key];
}

- (id)undoActionUserInfoValueForKey:(NSString *)key
{
    return [(NSDictionary *)objc_getAssociatedObject([_undoStack lastObject], &DarlingUndoUserInfoKey) objectForKey:key];
}

- (id)redoActionUserInfoValueForKey:(NSString *)key
{
    return [(NSDictionary *)objc_getAssociatedObject([_redoStack lastObject], &DarlingUndoUserInfoKey) objectForKey:key];
}

@end

#pragma mark - NSProgress

static NSMutableArray *DarlingPublishedProgress;
static NSMutableArray *DarlingProgressSubscribers;
static char DarlingProgressOldKey, DarlingProgressUnpublishKey;

@interface DarlingProgressSubscriber : NSObject
{
@public
    NSString *path;
    NSProgressUnpublishingHandler (^handler)(NSProgress *);
}
@end

@implementation DarlingProgressSubscriber
- (void)dealloc { [path release]; [handler release]; [super dealloc]; }
@end

static BOOL DarlingSubscriberMatches(DarlingProgressSubscriber *sub, NSProgress *progress)
{
    NSString *p = [[[progress fileURL] URLByStandardizingPath] path];
    return p && ([p isEqualToString:sub->path] || [p hasPrefix:[sub->path stringByAppendingString:@"/"]]);
}

static void DarlingDeliver(DarlingProgressSubscriber *sub, NSProgress *progress, BOOL old)
{
    objc_setAssociatedObject(progress, &DarlingProgressOldKey, @(old), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSProgressUnpublishingHandler unpublish = sub->handler(progress);
    if (unpublish)
    {
        NSMutableArray *list = objc_getAssociatedObject(progress, &DarlingProgressUnpublishKey);
        if (!list)
        {
            list = [NSMutableArray array];
            objc_setAssociatedObject(progress, &DarlingProgressUnpublishKey, list, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        [list addObject:[[unpublish copy] autorelease]];
    }
}

// QUIRK: publishing is delivered to the subscribers of this process: there is no system service to carry progress between
// processes, so only subscribers in the publishing process hear of it.
@implementation NSProgress (DarlingPublicCompletions)

- (BOOL)isOld
{
    return [objc_getAssociatedObject(self, &DarlingProgressOldKey) boolValue];
}

- (void)publish
{
    @synchronized([NSProgress class])
    {
        if (!DarlingPublishedProgress) DarlingPublishedProgress = [[NSMutableArray alloc] init];
        if ([DarlingPublishedProgress indexOfObjectIdenticalTo:self] != NSNotFound)
            return;
        [DarlingPublishedProgress addObject:self];
        for (DarlingProgressSubscriber *sub in [[DarlingProgressSubscribers copy] autorelease])
            if (DarlingSubscriberMatches(sub, self))
                DarlingDeliver(sub, self, NO);
    }
}

- (void)unpublish
{
    NSArray *handlers = nil;
    @synchronized([NSProgress class])
    {
        [DarlingPublishedProgress removeObjectIdenticalTo:self];
        handlers = [[objc_getAssociatedObject(self, &DarlingProgressUnpublishKey) copy] autorelease];
        objc_setAssociatedObject(self, &DarlingProgressUnpublishKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    for (NSProgressUnpublishingHandler h in handlers)
        h();
}

+ (id)addSubscriberForFileURL:(NSURL *)url withPublishingHandler:(NSProgressPublishingHandler)handler
{
    DarlingProgressSubscriber *sub = [[[DarlingProgressSubscriber alloc] init] autorelease];
    sub->path = [[[url URLByStandardizingPath] path] copy];
    sub->handler = [handler copy];
    @synchronized([NSProgress class])
    {
        if (!DarlingProgressSubscribers) DarlingProgressSubscribers = [[NSMutableArray alloc] init];
        [DarlingProgressSubscribers addObject:sub];
        for (NSProgress *progress in [[DarlingPublishedProgress copy] autorelease])
            if (DarlingSubscriberMatches(sub, progress))
                DarlingDeliver(sub, progress, YES);
    }
    return sub;
}

+ (void)removeSubscriber:(id)subscriber
{
    @synchronized([NSProgress class])
    {
        [DarlingProgressSubscribers removeObjectIdenticalTo:subscriber];
    }
}

@end
