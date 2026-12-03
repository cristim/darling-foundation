#import <Foundation/NSObject.h>

@class NSString, NSError, NSXPCConnection;

NS_ASSUME_NONNULL_BEGIN

typedef NSString * NSFileProviderServiceName NS_TYPED_EXTENSIBLE_ENUM;

// Instances are obtained from -[NSFileManager getFileProviderServicesForItemAtURL:completionHandler:].
@interface NSFileProviderService : NSObject

- (void)getFileProviderConnectionWithCompletionHandler:(void (NS_SWIFT_SENDABLE ^)(NSXPCConnection * _Nullable connection, NSError * _Nullable error))completionHandler;
@property (readonly, copy) NSFileProviderServiceName name;

@end

NS_ASSUME_NONNULL_END
