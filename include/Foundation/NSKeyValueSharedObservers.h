#import <Foundation/NSKeyValueObserving.h>

NS_HEADER_AUDIT_BEGIN(nullability, sendability)

@interface NSKeyValueSharedObserversSnapshot: NSObject

- (id)init NS_UNAVAILABLE;
+ (id)new NS_UNAVAILABLE;

@end

@interface NSKeyValueSharedObservers: NSObject

- (id)initWithObservableClass:(Class)observableClass;
- (id)init NS_UNAVAILABLE;
+ (id)new NS_UNAVAILABLE;

- (void)addSharedObserver:(NSObject *)observer
                   forKey:(NSString *)key
                  options:(NSKeyValueObservingOptions)options
                  context:(nullable void *)context;

- (void)addObserver:(NSObject *)observer forKeyPath:(NSString *)keyPath options:(NSKeyValueObservingOptions)options context:(nullable void *)context NS_UNAVAILABLE;

- (NSKeyValueSharedObserversSnapshot *)snapshot;

@end

@interface NSObject(NSKeyValueSharedObserverRegistration)

// Registers every observer of the snapshot on the receiver; nil removes the ones registered by an earlier call.
- (void)setSharedObservers:(NSKeyValueSharedObserversSnapshot * _Nullable)sharedObservers;

@end

NS_HEADER_AUDIT_END(nullability, sendability)
