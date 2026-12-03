#import <Foundation/NSObject.h>
#import <Foundation/NSProgress.h>

@class NSBundle, NSError, NSSet<ObjectType>, NSString;

NS_ASSUME_NONNULL_BEGIN

@interface NSBundleResourceRequest : NSObject <NSProgressReporting>

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithTags:(NSSet<NSString *> *)tags;
- (instancetype)initWithTags:(NSSet<NSString *> *)tags bundle:(NSBundle *)bundle NS_DESIGNATED_INITIALIZER;

// A priority hint between 0 and 1 (default 0.5); out-of-range values are clamped.
@property double loadingPriority;
@property (readonly, copy) NSSet<NSString *> *tags;
@property (readonly, strong) NSBundle *bundle;
@property (readonly, strong) NSProgress *progress;

- (void)beginAccessingResourcesWithCompletionHandler:(void (NS_SWIFT_SENDABLE ^)(NSError * _Nullable error))completionHandler;
- (void)conditionallyBeginAccessingResourcesWithCompletionHandler:(void (NS_SWIFT_SENDABLE ^)(BOOL resourcesAvailable))completionHandler;
- (void)endAccessingResources;

@end

NS_ASSUME_NONNULL_END
