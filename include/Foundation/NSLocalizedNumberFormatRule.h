#import <Foundation/NSObject.h>

NS_HEADER_AUDIT_BEGIN(nullability, sendability)

NS_REFINED_FOR_SWIFT
@interface NSLocalizedNumberFormatRule : NSObject <NSCopying, NSSecureCoding>

+ (id)new NS_UNAVAILABLE;
- (id)init NS_UNAVAILABLE;

+ (NSLocalizedNumberFormatRule *)automatic;

@end

NS_HEADER_AUDIT_END(nullability, sendability)
