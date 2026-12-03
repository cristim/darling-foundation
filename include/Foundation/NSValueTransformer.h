#import <Foundation/NSObject.h>

#import <Foundation/NSArray.h>

@class NSString;

FOUNDATION_EXPORT NSString * const NSNegateBooleanTransformerName;
FOUNDATION_EXPORT NSString * const NSIsNilTransformerName;
FOUNDATION_EXPORT NSString * const NSIsNotNilTransformerName;
FOUNDATION_EXPORT NSString * const NSUnarchiveFromDataTransformerName;
FOUNDATION_EXPORT NSString * const NSKeyedUnarchiveFromDataTransformerName;
FOUNDATION_EXPORT NSString * const NSSecureUnarchiveFromDataTransformerName;

@interface NSValueTransformer : NSObject

+ (void)setValueTransformer:(NSValueTransformer *)transformer forName:(NSString *)name;
+ (NSValueTransformer *)valueTransformerForName:(NSString *)name;
+ (NSArray *)valueTransformerNames;
+ (Class)transformedValueClass;
+ (BOOL)allowsReverseTransformation;
- (id)transformedValue:(id)value;
- (id)reverseTransformedValue:(id)value;

@end

// Transforms values to and from NSData by archiving and unarchiving with secure coding.
@interface NSSecureUnarchiveFromDataTransformer : NSValueTransformer

// +transformedValueClass when not Nil; otherwise NSArray, NSDictionary, NSSet, NSString, NSNumber, NSDate, NSData, NSURL, NSUUID and NSNull.
@property (class, readonly, copy) NSArray<Class> *allowedTopLevelClasses;

@end
