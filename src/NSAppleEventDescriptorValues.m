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

// NSAppleEventDescriptor: descriptors for doubles, dates, file and application URLs, bundle identifiers and process
// identifiers, their accessors, -isRecordDescriptor and -sendEventWithOptions:timeout:error:, from the public header
// documentation. The descriptor types are the Apple Event Manager type codes.

#import <Foundation/Foundation.h>
#import <Foundation/NSAppleEventDescriptor.h>
#import <unistd.h>

#define DARLING_AE_TYPE(a, b, c, d) ((((DescType)(a)) << 24) | (((DescType)(b)) << 16) | (((DescType)(c)) << 8) | ((DescType)(d)))

enum {
    DarlingTypeIEEE64BitFloatingPoint = DARLING_AE_TYPE('d', 'o', 'u', 'b'),
    DarlingTypeLongDateTime = DARLING_AE_TYPE('l', 'd', 't', ' '),
    DarlingTypeFileURL = DARLING_AE_TYPE('f', 'u', 'r', 'l'),
    DarlingTypeApplicationURL = DARLING_AE_TYPE('a', 'p', 'r', 'l'),
    DarlingTypeApplicationBundleID = DARLING_AE_TYPE('b', 'u', 'n', 'd'),
    DarlingTypeKernelProcessID = DARLING_AE_TYPE('k', 'p', 'i', 'd'),
    DarlingTypeProcessSerialNumber = DARLING_AE_TYPE('p', 's', 'n', ' '),
    DarlingTypeAERecord = DARLING_AE_TYPE('r', 'e', 'c', 'o'),
    DarlingTypeSInt32Code = DARLING_AE_TYPE('l', 'o', 'n', 'g'),
};

// Seconds from 1904-01-01 (the Apple Event epoch) to 1970-01-01.
static const int64_t DarlingAEEpochTo1970 = 2082844800LL;

@implementation NSAppleEventDescriptor (NSAppleEventDescriptorValues)

+ (NSAppleEventDescriptor *)descriptorWithDouble:(double)doubleValue
{
    return [self descriptorWithDescriptorType:DarlingTypeIEEE64BitFloatingPoint bytes:&doubleValue length:sizeof(doubleValue)];
}

// A date is a LongDateTime: whole seconds since 1904-01-01 in local time, as a signed 64-bit integer. QUIRK: the
// local time offset is the one the local time zone has at that date; fractional seconds are dropped. Evidence tier:
// documentation (type definition), inference (offset rule). Test: tests/nsappleeventdescriptor-values.m
+ (NSAppleEventDescriptor *)descriptorWithDate:(NSDate *)date
{
    NSTimeInterval since1970 = [date timeIntervalSince1970];
    int64_t local = (int64_t)floor(since1970) + (int64_t)[[NSTimeZone localTimeZone] secondsFromGMTForDate:date] + DarlingAEEpochTo1970;
    return [self descriptorWithDescriptorType:DarlingTypeLongDateTime bytes:&local length:sizeof(local)];
}

+ (NSAppleEventDescriptor *)descriptorWithFileURL:(NSURL *)fileURL
{
    NSData *data = [[fileURL absoluteString] dataUsingEncoding:NSUTF8StringEncoding];
    return data ? [self descriptorWithDescriptorType:DarlingTypeFileURL data:data] : nil;
}

+ (NSAppleEventDescriptor *)descriptorWithApplicationURL:(NSURL *)applicationURL
{
    NSData *data = [[applicationURL absoluteString] dataUsingEncoding:NSUTF8StringEncoding];
    return data ? [self descriptorWithDescriptorType:DarlingTypeApplicationURL data:data] : nil;
}

+ (NSAppleEventDescriptor *)descriptorWithBundleIdentifier:(NSString *)bundleIdentifier
{
    NSData *data = [bundleIdentifier dataUsingEncoding:NSUTF8StringEncoding];
    return data ? [self descriptorWithDescriptorType:DarlingTypeApplicationBundleID data:data] : nil;
}

+ (NSAppleEventDescriptor *)descriptorWithProcessIdentifier:(pid_t)processIdentifier
{
    return [self descriptorWithDescriptorType:DarlingTypeKernelProcessID bytes:&processIdentifier length:sizeof(processIdentifier)];
}

// A process serial number with the "current process" low word.
+ (NSAppleEventDescriptor *)currentProcessDescriptor
{
    UInt32 psn[2] = { 0, 2 };
    return [self descriptorWithDescriptorType:DarlingTypeProcessSerialNumber bytes:psn length:sizeof(psn)];
}

// The value as a double: a 64-bit float is read directly, other numeric descriptors are coerced (32-bit integers
// here); anything else gives 0.
- (double)doubleValue
{
    NSData *data = [self data];
    if ([self descriptorType] == DarlingTypeIEEE64BitFloatingPoint && [data length] == sizeof(double))
    {
        double v;
        memcpy(&v, [data bytes], sizeof(v));
        return v;
    }
    if ([self descriptorType] == DarlingTypeSInt32Code && [data length] == sizeof(SInt32))
    {
        SInt32 v;
        memcpy(&v, [data bytes], sizeof(v));
        return (double)v;
    }
    return 0;
}

- (NSDate *)dateValue
{
    NSData *data = [self data];
    if ([self descriptorType] != DarlingTypeLongDateTime || [data length] != sizeof(int64_t))
        return nil;
    int64_t local;
    memcpy(&local, [data bytes], sizeof(local));
    NSDate *guess = [NSDate dateWithTimeIntervalSince1970:(NSTimeInterval)(local - DarlingAEEpochTo1970)];
    return [guess dateByAddingTimeInterval:-(NSTimeInterval)[[NSTimeZone localTimeZone] secondsFromGMTForDate:guess]];
}

- (NSURL *)fileURLValue
{
    if ([self descriptorType] != DarlingTypeFileURL)
        return nil;
    NSString *string = [[[NSString alloc] initWithData:[self data] encoding:NSUTF8StringEncoding] autorelease];
    return string ? [NSURL URLWithString:string] : nil;
}

- (BOOL)isRecordDescriptor
{
    return [self descriptorType] == DarlingTypeAERecord;
}

// QUIRK: sending an Apple event needs the event transport of the system (a process to send to and a reply); there is
// none behind this Foundation, so the call fails with NSFeatureUnsupportedError instead of pretending to have sent.
// Evidence tier: inference. Test: tests/nsappleeventdescriptor-values.m
- (NSAppleEventDescriptor *)sendEventWithOptions:(NSAppleEventSendOptions)sendOptions timeout:(NSTimeInterval)timeoutInSeconds error:(NSError **)error
{
    if (error)
        *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:@{NSLocalizedDescriptionKey: @"Sending Apple events is not supported."}];
    return nil;
}

@end
