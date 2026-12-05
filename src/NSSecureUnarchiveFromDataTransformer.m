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

// NSSecureUnarchiveFromDataTransformer (registered under NSSecureUnarchiveFromDataTransformerName by
// NSValueTransformer) and NSLocalizedNumberFormatRule.

#import <Foundation/NSValueTransformer.h>
#import <Foundation/NSLocalizedNumberFormatRule.h>
#import <Foundation/NSKeyedArchiver.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSString.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSDate.h>
#import <Foundation/NSData.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSUUID.h>
#import <Foundation/NSException.h>
#import <Foundation/NSNull.h>
#import <Foundation/NSError.h>
#import <Foundation/NSCoder.h>
#import <dispatch/dispatch.h>

NSString * const NSSecureUnarchiveFromDataTransformerName = @"NSSecureUnarchiveFromData";

@implementation NSSecureUnarchiveFromDataTransformer

+ (NSArray *)allowedTopLevelClasses
{
    Class c = [self transformedValueClass];
    if (c != Nil) return @[c];
    return @[[NSArray class], [NSDictionary class], [NSSet class], [NSString class], [NSNumber class], [NSDate class],
             [NSData class], [NSURL class], [NSUUID class], [NSNull class]];
}

+ (BOOL)allowsReverseTransformation { return YES; }

- (id)transformedValue:(id)value
{
    if (value == nil) return nil;
    if (![value isKindOfClass:[NSData class]]) {
        [NSException raise:NSInvalidArgumentException format:@"%@ only transforms NSData values, got %@", [self class], [value class]];
    }
    NSError *error = nil;
    id result = [NSKeyedUnarchiver unarchivedObjectOfClasses:[NSSet setWithArray:[[self class] allowedTopLevelClasses]] fromData:value error:&error];
    if (!result && error) NSLog(@"%@: could not unarchive the data: %@", [self class], error);
    return result;
}

- (id)reverseTransformedValue:(id)value
{
    if (value == nil) return nil;
    NSError *error = nil;
    NSData *data = [NSKeyedArchiver archivedDataWithRootObject:value requiringSecureCoding:YES error:&error];
    if (!data && error) NSLog(@"%@: could not archive the value: %@", [self class], error);
    return data;
}

@end

@implementation NSLocalizedNumberFormatRule

+ (BOOL)supportsSecureCoding { return YES; }

+ (NSLocalizedNumberFormatRule *)automatic
{
    static NSLocalizedNumberFormatRule *rule;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ rule = [[NSLocalizedNumberFormatRule alloc] initInternal]; });
    return rule;
}

- (instancetype)initInternal { return [super init]; }
+ (id)new { [NSException raise:NSInvalidArgumentException format:@"+[NSLocalizedNumberFormatRule new] is unavailable"]; return nil; }
- (id)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"-[NSLocalizedNumberFormatRule init] is unavailable"]; return nil; }
- (id)copyWithZone:(NSZone *)zone { return [self retain]; }
- (void)encodeWithCoder:(NSCoder *)coder {}
- (instancetype)initWithCoder:(NSCoder *)coder { return [self initInternal]; }
- (BOOL)isEqual:(id)other { return [other isKindOfClass:[NSLocalizedNumberFormatRule class]]; }
- (NSUInteger)hash { return 1; }

@end
