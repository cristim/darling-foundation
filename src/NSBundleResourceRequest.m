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

// NSBundleResourceRequest and NSFileProviderService.
// QUIRK: Darling has no on-demand resource service and no file provider daemon. Every resource of a bundle
// is already on disk, so a resource request for a non-empty tag set completes successfully at once (an
// empty tag set is the invalid-tag error); a file provider service cannot open a connection and reports
// NSFeatureUnsupportedError. Evidence tier: inference. Tests: nsbundleresourcerequest.m,
// nsfileproviderservice.m.

#import <Foundation/NSBundleResourceRequest.h>
#import <Foundation/NSFileProviderService.h>
#import <Foundation/NSBundle.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSError.h>
#import <Foundation/NSException.h>
#import <Foundation/NSString.h>
#import <Foundation/FoundationErrors.h>
#import <dispatch/dispatch.h>

@implementation NSBundleResourceRequest {
    NSSet *_tags;
    NSBundle *_bundle;
    double _loadingPriority;
    NSProgress *_progress;
    BOOL _begun;
    BOOL _accessing;
}

- (instancetype)initWithTags:(NSSet *)tags { return [self initWithTags:tags bundle:[NSBundle mainBundle]]; }

- (instancetype)initWithTags:(NSSet *)tags bundle:(NSBundle *)bundle
{
    if (!tags || !bundle) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSBundleResourceRequest initWithTags:bundle:]: tags and bundle are required"];
    }
    if ((self = [super init])) {
        _tags = [tags copy];
        _bundle = [bundle retain];
        _loadingPriority = 0.5;
        _progress = [[NSProgress progressWithTotalUnitCount:1] retain];
    }
    return self;
}

- (instancetype)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"-[NSBundleResourceRequest init] is unavailable"]; return nil; }

- (void)dealloc
{
    [_tags release]; [_bundle release]; [_progress release];
    [super dealloc];
}

- (double)loadingPriority { return _loadingPriority; }
- (void)setLoadingPriority:(double)p { _loadingPriority = p < 0 ? 0 : (p > 1 ? 1 : p); }
- (NSSet *)tags { return _tags; }
- (NSBundle *)bundle { return _bundle; }
- (NSProgress *)progress { return _progress; }

- (BOOL)tagsAreValid { return [_tags count] > 0; }

- (void)beginAccessingResourcesWithCompletionHandler:(void (^)(NSError *))handler
{
    if (_begun) [NSException raise:NSInternalInconsistencyException format:@"An NSBundleResourceRequest can only be used once."];
    _begun = YES;
    NSError *error = nil;
    if ([self tagsAreValid]) {
        _accessing = YES;
        _progress.completedUnitCount = _progress.totalUnitCount;
    } else {
        error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSBundleOnDemandResourceInvalidTagError userInfo:@{NSLocalizedDescriptionKey: @"The resource request has no tags."}];
    }
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{ handler(error); });
}

- (void)conditionallyBeginAccessingResourcesWithCompletionHandler:(void (^)(BOOL))handler
{
    BOOL available = [self tagsAreValid];
    if (available) _accessing = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{ handler(available); });
}

- (void)endAccessingResources { _accessing = NO; }

@end

@implementation NSFileProviderService {
    NSString *_name;
}

- (instancetype)initWithName:(NSString *)name
{
    if ((self = [super init])) _name = [name copy];
    return self;
}

- (void)dealloc { [_name release]; [super dealloc]; }
- (NSString *)name { return _name; }

- (void)getFileProviderConnectionWithCompletionHandler:(void (^)(NSXPCConnection *, NSError *))handler
{
    NSError *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:@{NSLocalizedDescriptionKey: @"No file provider is available to serve this connection."}];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{ handler(nil, error); });
}

@end
