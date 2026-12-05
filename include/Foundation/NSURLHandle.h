#import <Foundation/NSObject.h>

@class NSData, NSString, NSMutableArray, NSMutableData, NSURLHandle, NSURL;

// Keys for -propertyForKey: / -propertyForKeyIfAvailable: of HTTP handles.
FOUNDATION_EXPORT NSString * const NSHTTPPropertyStatusCodeKey;
FOUNDATION_EXPORT NSString * const NSHTTPPropertyStatusReasonKey;
FOUNDATION_EXPORT NSString * const NSHTTPPropertyServerHTTPVersionKey;
FOUNDATION_EXPORT NSString * const NSHTTPPropertyRedirectionHeadersKey;
FOUNDATION_EXPORT NSString * const NSHTTPPropertyErrorPageDataKey;

enum {
    NSURLHandleNotLoaded = 0,
    NSURLHandleLoadSucceeded,
    NSURLHandleLoadInProgress,
    NSURLHandleLoadFailed
};
typedef NSUInteger NSURLHandleStatus;

@protocol NSURLHandleClient

- (void)URLHandle:(NSURLHandle *)sender resourceDataDidBecomeAvailable:(NSData *)newBytes;
- (void)URLHandleResourceDidBeginLoading:(NSURLHandle *)sender;
- (void)URLHandleResourceDidFinishLoading:(NSURLHandle *)sender;
- (void)URLHandleResourceDidCancelLoading:(NSURLHandle *)sender;
- (void)URLHandle:(NSURLHandle *)sender resourceDidFailLoadingWithReason:(NSString *)reason;

@end

// Abstract: subclasses register themselves with +registerURLHandleClass: and override
// +canInitWithURL: and -beginLoadInBackground (and the write methods when they support writing).
@interface NSURLHandle : NSObject
{
@protected
    id _data;
    NSMutableArray *_clients;
    NSString *_failure;
    NSURLHandleStatus _status;
    NSURL *_url;
}

+ (void)registerURLHandleClass:(Class)anURLHandleSubclass;
+ (Class)URLHandleClassForURL:(NSURL *)anURL;
+ (BOOL)canInitWithURL:(NSURL *)anURL;
+ (NSURLHandle *)cachedHandleForURL:(NSURL *)anURL;

- (id)initWithURL:(NSURL *)anURL cached:(BOOL)willCache;
- (NSURLHandleStatus)status;
- (NSString *)failureReason;
- (void)addClient:(id <NSURLHandleClient>)client;
- (void)removeClient:(id <NSURLHandleClient>)client;
- (void)loadInBackground;
- (void)cancelLoadInBackground;
- (NSData *)resourceData;
- (NSData *)availableResourceData;
- (void)flushCachedData;
- (void)backgroundLoadDidFailWithReason:(NSString *)reason;
- (void)didLoadBytes:(NSData *)newBytes loadComplete:(BOOL)yorn;

- (id)propertyForKey:(NSString *)propertyKey;
- (id)propertyForKeyIfAvailable:(NSString *)propertyKey;
- (BOOL)writeProperty:(id)propertyValue forKey:(NSString *)propertyKey;
- (BOOL)writeData:(NSData *)data;
- (NSData *)loadInForeground;
- (void)beginLoadInBackground;
- (void)endLoadInBackground;

@end
