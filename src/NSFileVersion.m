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

// NSFileVersion backed by a per-user version store:
//   <Application Support>/FileVersions/<digest of the item path>/<identifier>/{contents, info.plist}
// where contents is the version file and info.plist keeps the modification date, the saving computer,
// and the conflict, resolved and discardable flags. The current version is the item itself.
// QUIRK: macOS keeps versions in its own revisions database; Darling has none, so versions live in this
// store and nothing creates them except +addVersionOfItemAtURL:.... Conflict versions are never created
// by the system here; they exist only if a version is added and then flagged by the tests of this class.
// Evidence tier: inference from the header. Test: nsfileversion.m.

#import <Foundation/NSFileVersion.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDate.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSError.h>
#import <Foundation/NSException.h>
#import <Foundation/NSFileManager.h>
#import <Foundation/NSPathUtilities.h>
#import <Foundation/NSPersonNameComponents.h>
#import <Foundation/NSProcessInfo.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSUUID.h>
#import <Foundation/FoundationErrors.h>
#import <Foundation/NSPropertyList.h>
#import <dispatch/dispatch.h>
#import <errno.h>
#import <Foundation/NSData.h>

static NSURL *storeRootURL(void)
{
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    return [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:@"FileVersions"] isDirectory:YES];
}

// Directory name for an item: two FNV-1a 64-bit digests (different bases) of its resolved path.
static NSURL *itemStoreURL(NSURL *item)
{
    NSData *path = [[[item URLByResolvingSymlinksInPath] path] dataUsingEncoding:NSUTF8StringEncoding];
    const unsigned char *b = [path bytes];
    uint64_t h1 = 1469598103934665603ULL, h2 = 0x9E3779B97F4A7C15ULL;
    for (NSUInteger i = 0; i < [path length]; i++) {
        h1 = (h1 ^ b[i]) * 1099511628211ULL;
        h2 = (h2 ^ b[i]) * 0x100000001B3ULL + i;
    }
    return [storeRootURL() URLByAppendingPathComponent:[NSString stringWithFormat:@"%016llx%016llx", h1, h2] isDirectory:YES];
}

@implementation NSFileVersion {
    NSURL *_itemURL;      // the versioned item
    NSURL *_directory;    // version directory in the store; nil for the current version
    NSURL *_url;
    NSString *_identifier;
    NSMutableDictionary *_info;
}

- (instancetype)initWithItem:(NSURL *)item directory:(NSURL *)directory identifier:(NSString *)identifier info:(NSDictionary *)info
{
    if ((self = [super init])) {
        _itemURL = [item copy];
        _directory = [directory copy];
        _identifier = [identifier copy];
        _info = [info mutableCopy] ?: [[NSMutableDictionary alloc] init];
        _url = directory ? [[directory URLByAppendingPathComponent:@"contents"] retain] : [item copy];
    }
    return self;
}

- (void)dealloc
{
    [_itemURL release]; [_directory release]; [_url release]; [_identifier release]; [_info release];
    [super dealloc];
}

- (BOOL)isCurrent { return _directory == nil; }

- (void)saveInfo
{
    if (_directory) [_info writeToURL:[_directory URLByAppendingPathComponent:@"info.plist"] atomically:YES];
}

+ (NSFileVersion *)versionAtDirectory:(NSURL *)directory forItem:(NSURL *)item
{
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfURL:[directory URLByAppendingPathComponent:@"info.plist"]];
    if (!info || ![[NSFileManager defaultManager] fileExistsAtPath:[[directory URLByAppendingPathComponent:@"contents"] path]]) return nil;
    return [[[self alloc] initWithItem:item directory:directory identifier:[directory lastPathComponent] info:info] autorelease];
}

+ (NSArray *)storedVersionsOfItem:(NSURL *)item
{
    NSMutableArray *out = [NSMutableArray array];
    NSArray *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:[itemStoreURL(item) path] error:NULL];
    for (NSString *name in [names sortedArrayUsingSelector:@selector(compare:)]) {
        NSFileVersion *v = [self versionAtDirectory:[itemStoreURL(item) URLByAppendingPathComponent:name isDirectory:YES] forItem:item];
        if (v) [out addObject:v];
    }
    return out;
}

+ (NSFileVersion *)currentVersionOfItemAtURL:(NSURL *)url
{
    if (![url isFileURL] || ![[NSFileManager defaultManager] fileExistsAtPath:[url path]]) return nil;
    NSDate *mod = [[[NSFileManager defaultManager] attributesOfItemAtPath:[url path] error:NULL] fileModificationDate];
    return [[[self alloc] initWithItem:url directory:nil identifier:@"current" info:mod ? @{@"modificationDate": mod} : @{}] autorelease];
}

+ (NSArray *)otherVersionsOfItemAtURL:(NSURL *)url
{
    NSArray *all = [self storedVersionsOfItem:url];
    return [all count] ? all : nil;
}

+ (NSArray *)unresolvedConflictVersionsOfItemAtURL:(NSURL *)url
{
    NSMutableArray *out = [NSMutableArray array];
    for (NSFileVersion *v in [self storedVersionsOfItem:url]) if ([v isConflict] && ![v isResolved]) [out addObject:v];
    return [out count] ? out : nil;
}

+ (void)getNonlocalVersionsOfItemAtURL:(NSURL *)url completionHandler:(void (^)(NSArray *, NSError *))handler
{
    // Every stored version has local contents, so there are never any non-local versions.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{ handler(nil, nil); });
}

+ (NSFileVersion *)versionOfItemAtURL:(NSURL *)url forPersistentIdentifier:(id)identifier
{
    if (![identifier isKindOfClass:[NSString class]]) return nil;
    if ([identifier isEqual:@"current"]) return [self currentVersionOfItemAtURL:url];
    if ([identifier rangeOfString:@"/"].location != NSNotFound || [identifier hasPrefix:@"."]) return nil;
    return [self versionAtDirectory:[itemStoreURL(url) URLByAppendingPathComponent:identifier isDirectory:YES] forItem:url];
}

+ (NSFileVersion *)addVersionOfItemAtURL:(NSURL *)url withContentsOfURL:(NSURL *)contentsURL options:(NSFileVersionAddingOptions)options error:(NSError **)outError
{
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *ident = [[NSUUID UUID] UUIDString];
    NSURL *dir = [itemStoreURL(url) URLByAppendingPathComponent:ident isDirectory:YES];
    if (![fm createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:outError]) return nil;
    NSURL *dest = [dir URLByAppendingPathComponent:@"contents"];
    BOOL ok;
    if (options & NSFileVersionAddingByMoving) {
        NSError *moveError = nil;
        ok = [fm moveItemAtURL:contentsURL toURL:dest error:&moveError];
        // A move across volumes fails; copy and remove the source then.
        if (!ok && [[moveError.userInfo[NSUnderlyingErrorKey] domain] isEqualToString:NSPOSIXErrorDomain] && [moveError.userInfo[NSUnderlyingErrorKey] code] == EXDEV)
            ok = [fm copyItemAtURL:contentsURL toURL:dest error:&moveError] && [fm removeItemAtURL:contentsURL error:&moveError];
        if (!ok && outError) *outError = moveError;
    } else {
        ok = [fm copyItemAtURL:contentsURL toURL:dest error:outError];
    }
    if (!ok) { [fm removeItemAtURL:dir error:NULL]; return nil; }
    NSDate *mod = [[fm attributesOfItemAtPath:[dest path] error:NULL] fileModificationDate] ?: [NSDate date];
    NSDictionary *info = @{@"modificationDate": mod, @"savingComputer": [[NSProcessInfo processInfo] hostName] ?: @"",
                           @"conflict": @NO, @"resolved": @NO, @"discardable": @NO};
    [info writeToURL:[dir URLByAppendingPathComponent:@"info.plist"] atomically:YES];
    return [self versionAtDirectory:dir forItem:url];
}

+ (NSURL *)temporaryDirectoryURLForNewVersionOfItemAtURL:(NSURL *)url
{
    NSURL *dir = [[storeRootURL() URLByAppendingPathComponent:@".tmp" isDirectory:YES] URLByAppendingPathComponent:[[NSUUID UUID] UUIDString] isDirectory:YES];
    [[NSFileManager defaultManager] createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:NULL];
    return dir;
}

+ (BOOL)removeOtherVersionsOfItemAtURL:(NSURL *)url error:(NSError **)outError
{
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:[itemStoreURL(url) path]]) return YES;
    return [fm removeItemAtURL:itemStoreURL(url) error:outError];
}

- (NSURL *)URL { return _url; }
- (id)persistentIdentifier { return _identifier; }
- (NSDate *)modificationDate { return _info[@"modificationDate"]; }
- (BOOL)isConflict { return [_info[@"conflict"] boolValue]; }
- (BOOL)hasLocalContents { return YES; }
- (BOOL)hasThumbnail { return NO; }

- (NSString *)localizedName
{
    return [[_itemURL lastPathComponent] copy] ? [[[_itemURL lastPathComponent] copy] autorelease] : nil;
}

- (NSString *)localizedNameOfSavingComputer
{
    return [self isCurrent] ? [[NSProcessInfo processInfo] hostName] : _info[@"savingComputer"];
}

- (NSPersonNameComponents *)originatorNameComponents { return nil; }

- (BOOL)isResolved { return [_info[@"resolved"] boolValue]; }

- (void)setResolved:(BOOL)resolved
{
    if (!resolved && [self isResolved]) [NSException raise:NSInvalidArgumentException format:@"A resolved NSFileVersion cannot be made unresolved."];
    _info[@"resolved"] = @(resolved);
    [self saveInfo];
}

- (BOOL)isDiscardable { return [_info[@"discardable"] boolValue]; }

- (void)setDiscardable:(BOOL)discardable
{
    if ([self isCurrent]) [NSException raise:NSInvalidArgumentException format:@"The current NSFileVersion cannot be made discardable."];
    if (!discardable && [self isDiscardable]) [NSException raise:NSInvalidArgumentException format:@"A discardable NSFileVersion cannot be made undiscardable."];
    _info[@"discardable"] = @(discardable);
    [self saveInfo];
}

- (NSURL *)replaceItemAtURL:(NSURL *)url options:(NSFileVersionReplacingOptions)options error:(NSError **)error
{
    if ([self isCurrent]) [NSException raise:NSInvalidArgumentException format:@"-[NSFileVersion replaceItemAtURL:options:error:] cannot be sent to the current version."];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSURL *staging = [[url URLByDeletingLastPathComponent] URLByAppendingPathComponent:[@".version-" stringByAppendingString:[[NSUUID UUID] UUIDString]]];
    if (![fm copyItemAtURL:_url toURL:staging error:error]) return nil;
    NSURL *result = nil;
    if (![fm fileExistsAtPath:[url path]]) {
        if (![fm moveItemAtURL:staging toURL:url error:error]) { [fm removeItemAtURL:staging error:NULL]; return nil; }
        result = url;
    } else if (![fm replaceItemAtURL:url withItemAtURL:staging backupItemName:nil options:0 resultingItemURL:&result error:error]) {
        [fm removeItemAtURL:staging error:NULL];
        return nil;
    }
    if (options & NSFileVersionReplacingByMoving) [fm removeItemAtURL:_directory error:NULL];
    return result ?: url;
}

- (BOOL)removeAndReturnError:(NSError **)outError
{
    if ([self isCurrent]) [NSException raise:NSInvalidArgumentException format:@"-[NSFileVersion removeAndReturnError:] cannot be sent to the current version."];
    return [[NSFileManager defaultManager] removeItemAtURL:_directory error:outError];
}

@end
