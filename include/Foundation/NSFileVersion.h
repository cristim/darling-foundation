#import <Foundation/NSObject.h>

@class NSArray<ObjectType>, NSDate, NSDictionary, NSError, NSString, NSURL, NSPersonNameComponents;

NS_HEADER_AUDIT_BEGIN(nullability, sendability)

typedef NS_OPTIONS(NSUInteger, NSFileVersionAddingOptions) {
    // Move the new version's contents into the version store instead of copying them.
    NSFileVersionAddingByMoving = 1 << 0
};

typedef NS_OPTIONS(NSUInteger, NSFileVersionReplacingOptions) {
    // Move the version's contents out of the version store instead of copying them.
    NSFileVersionReplacingByMoving = 1 << 0
};

@interface NSFileVersion : NSObject

+ (nullable NSFileVersion *)currentVersionOfItemAtURL:(NSURL *)url;
+ (nullable NSArray<NSFileVersion *> *)otherVersionsOfItemAtURL:(NSURL *)url;
+ (nullable NSArray<NSFileVersion *> *)unresolvedConflictVersionsOfItemAtURL:(NSURL *)url;
+ (void)getNonlocalVersionsOfItemAtURL:(NSURL *)url completionHandler:(void (NS_SWIFT_SENDABLE ^)(NSArray<NSFileVersion *> * _Nullable nonlocalFileVersions, NSError * _Nullable error))completionHandler;
+ (nullable NSFileVersion *)versionOfItemAtURL:(NSURL *)url forPersistentIdentifier:(id)persistentIdentifier;
+ (nullable NSFileVersion *)addVersionOfItemAtURL:(NSURL *)url withContentsOfURL:(NSURL *)contentsURL options:(NSFileVersionAddingOptions)options error:(NSError **)outError;
+ (NSURL *)temporaryDirectoryURLForNewVersionOfItemAtURL:(NSURL *)url;

@property (readonly, copy) NSURL *URL;
@property (nullable, readonly, copy) NSString *localizedName;
@property (nullable, readonly, copy) NSString *localizedNameOfSavingComputer;
@property (nullable, readonly, copy) NSPersonNameComponents *originatorNameComponents;
@property (nullable, readonly, copy) NSDate *modificationDate;
@property (readonly, retain) id<NSCoding> persistentIdentifier;
@property (readonly, getter=isConflict) BOOL conflict;
// Once resolved a version cannot become unresolved: setting NO afterwards raises.
@property (getter=isResolved) BOOL resolved;
// Once discardable a version cannot become undiscardable: setting NO afterwards raises; always raises for the current version.
@property (getter=isDiscardable) BOOL discardable;
@property (readonly) BOOL hasLocalContents;
@property (readonly) BOOL hasThumbnail;

// Raises when sent to the current version.
- (nullable NSURL *)replaceItemAtURL:(NSURL *)url options:(NSFileVersionReplacingOptions)options error:(NSError **)error;
// Raises when sent to the current version.
- (BOOL)removeAndReturnError:(NSError **)outError;
+ (BOOL)removeOtherVersionsOfItemAtURL:(NSURL *)url error:(NSError **)outError;

@end

NS_HEADER_AUDIT_END(nullability, sendability)
