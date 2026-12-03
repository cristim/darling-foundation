#import <Foundation/NSAppleEventManager.h>
#import <Foundation/NSMethodSignature.h>
#import <Foundation/NSInvocation.h>

static NSAppleEventManager* instance = nil;

@implementation NSAppleEventManager

+ (NSAppleEventManager *)sharedAppleEventManager
{
    @synchronized(self)
    {
        if (instance == nil)
            instance = [[NSAppleEventManager alloc] init];
    }
    return instance;
}

// Methods this class does not implement are forwarded here and return nil/0/NO through an object-sized,
// zero-filled return slot. That only fits methods returning an object, an integer or a pointer; a method
// returning a struct or a floating-point value needs a real implementation.
- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector {
    return [NSMethodSignature signatureWithObjCTypes: "@@:"];
}

- (void)forwardInvocation:(NSInvocation *)anInvocation {
    NSLog(@"Stub called: %@ in %@", NSStringFromSelector([anInvocation selector]), [self class]);
}

// QUIRK: Apple Events are not delivered through this manager yet, so every raw event is reported as not handled
// (errAEEventNotHandled, -1708). Evidence: inference (an application asserts that this instance method exists
// at launch); pinned by tests/appleeventmanager-forward-host.m.
- (OSErr)dispatchRawAppleEvent:(const AppleEvent *)theAppleEvent
                  withRawReply:(AppleEvent *)theReply
                 handlerRefCon:(UInt32)handlerRefcon
{
    return -1708;
}

// Event handlers and the event being handled are in NSAppleEventManagerHandlers.m. Suspending the handling of
// an event is not supported: handlers always finish before their event is answered.
- (NSAppleEventManagerSuspensionID)suspendCurrentAppleEvent
{
    return NULL;
}

- (NSAppleEventDescriptor *)appleEventForSuspensionID:(NSAppleEventManagerSuspensionID)suspensionID
{
    return nil;
}

- (NSAppleEventDescriptor *)replyAppleEventForSuspensionID:(NSAppleEventManagerSuspensionID)suspensionID
{
    return nil;
}

- (void)setCurrentAppleEventAndReplyEventWithSuspensionID:(NSAppleEventManagerSuspensionID)suspensionID
{
}

- (void)resumeWithSuspensionID:(NSAppleEventManagerSuspensionID)suspensionID
{
}

@end
