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

// Small public methods of NSScanner, NSIndexPath, NSMutableData, NSOrthography, NSRunLoop, NSProxy, NSFileManager, NSCoder and
// NSStream that the headers declare and that were missing.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

#pragma mark - NSScanner, NSIndexPath, NSMutableData, NSOrthography

@implementation NSScanner (DarlingHexFloatCompletions)

// Scans a hexadecimal floating-point number, with or without the 0x prefix, after the characters to be skipped.
- (BOOL)_darlingScanHexDouble:(double *)result
{
    NSString *s = [self string];
    NSUInteger loc = [self scanLocation];
    NSCharacterSet *skip = [self charactersToBeSkipped];
    while (loc < [s length] && [skip characterIsMember:[s characterAtIndex:loc]])
        loc++;
    NSString *rest = [s substringFromIndex:loc];
    if ([rest length] > 128)
        rest = [rest substringToIndex:128];
    NSUInteger signLength = ([rest hasPrefix:@"-"] || [rest hasPrefix:@"+"]) ? 1 : 0;
    NSString *body = [rest substringFromIndex:signLength];
    BOOL prefixed = [body hasPrefix:@"0x"] || [body hasPrefix:@"0X"];
    NSString *candidate = prefixed ? rest : [NSString stringWithFormat:@"%@0x%@", [rest substringToIndex:signLength], body];
    const char *c = [candidate UTF8String];
    char *end = NULL;
    double v = strtod(c, &end);
    size_t used = (size_t)(end - c);
    size_t digitsStart = signLength + 2;
    if (end == c || used <= digitsStart || !isxdigit((unsigned char)c[digitsStart] == '.' ? c[digitsStart + 1] : c[digitsStart]))
        return NO;
    if (result)
        *result = v;
    [self setScanLocation:loc + used - (prefixed ? 0 : 2)];
    return YES;
}

- (BOOL)scanHexDouble:(double *)result
{
    return [self _darlingScanHexDouble:result];
}

- (BOOL)scanHexFloat:(float *)result
{
    double d;
    if (![self _darlingScanHexDouble:&d])
        return NO;
    if (result)
        *result = (float)d;
    return YES;
}

@end

@implementation NSIndexPath (DarlingPublicCompletions)

- (void)getIndexes:(NSUInteger *)indexes range:(NSRange)positionRange
{
    for (NSUInteger i = 0; i < positionRange.length; i++)
        indexes[i] = [self indexAtPosition:positionRange.location + i];
}

@end

@implementation NSMutableData (DarlingPublicCompletions)

- (BOOL)compressUsingAlgorithm:(NSDataCompressionAlgorithm)algorithm error:(NSError **)error
{
    NSData *result = [self compressedDataUsingAlgorithm:algorithm error:error];
    if (!result)
        return NO;
    [self setData:result];
    return YES;
}

- (BOOL)decompressUsingAlgorithm:(NSDataCompressionAlgorithm)algorithm error:(NSError **)error
{
    NSData *result = [self decompressedDataUsingAlgorithm:algorithm error:error];
    if (!result)
        return NO;
    [self setData:result];
    return YES;
}

@end

@implementation NSOrthography (DarlingPublicCompletions)

// The dominant script by language, for the languages with a single dominant script; Latin otherwise.
+ (instancetype)defaultOrthographyForLanguage:(NSString *)language
{
    NSString *code = [[[language componentsSeparatedByString:@"-"] firstObject] lowercaseString];
    NSDictionary *scripts = @{@"ru": @"Cyrl", @"uk": @"Cyrl", @"bg": @"Cyrl", @"sr": @"Cyrl", @"mk": @"Cyrl", @"be": @"Cyrl",
        @"ar": @"Arab", @"fa": @"Arab", @"ur": @"Arab", @"he": @"Hebr", @"el": @"Grek", @"zh": @"Hans", @"ja": @"Jpan",
        @"ko": @"Kore", @"hi": @"Deva", @"th": @"Thai", @"bn": @"Beng", @"ta": @"Taml", @"ka": @"Geor", @"hy": @"Armn"};
    NSString *script = scripts[code] ?: @"Latn";
    return [self orthographyWithDominantScript:script languageMap:@{script: @[language]}];
}

@end


#pragma mark - NSRunLoop, NSProxy, NSFileManager, NSCoder, NSStream

static char DarlingCoderErrorKey;

@implementation NSRunLoop (DarlingPublicCompletions)

// Documented as having no effect on the receiver's behavior in current systems.
- (void)configureAsServer
{
}

@end

@implementation NSProxy (DarlingPublicCompletions)

// Garbage collection no longer exists; the method is declared for source compatibility and does nothing.
- (void)finalize
{
}

@end

@implementation NSFileManager (DarlingPublicCompletions)

// QUIRK: iCloud, file providers and volume unmounting have no counterpart behind this Foundation: the completion handler
// gets an NSFeatureUnsupportedError (the choice of error is an inference). Test: tests/nsmisc-small-completions.m
static NSError *DarlingUnsupportedFileManagerFeature(NSString *what)
{
    return [NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"%@ is not supported.", what]}];
}

- (void)fetchLatestRemoteVersionOfItemAtURL:(NSURL *)url completionHandler:(void (^)(NSFileVersion *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"Fetching remote file versions"));
}

- (void)getFileProviderServicesForItemAtURL:(NSURL *)url completionHandler:(void (^)(NSDictionary *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"File provider services"));
}

- (void)pauseSyncForUbiquitousItemAtURL:(NSURL *)url completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Ubiquitous item sync"));
}

- (void)resumeSyncForUbiquitousItemAtURL:(NSURL *)url withBehavior:(NSFileManagerResumeSyncBehavior)behavior completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Ubiquitous item sync"));
}

- (void)uploadLocalVersionOfUbiquitousItemAtURL:(NSURL *)url withConflictResolutionPolicy:(NSFileManagerUploadLocalVersionConflictPolicy)policy completionHandler:(void (^)(NSFileVersion *, NSError *))completionHandler
{
    completionHandler(nil, DarlingUnsupportedFileManagerFeature(@"Uploading ubiquitous item versions"));
}

- (void)unmountVolumeAtURL:(NSURL *)url options:(NSFileManagerUnmountOptions)mask completionHandler:(void (^)(NSError *))completionHandler
{
    completionHandler(DarlingUnsupportedFileManagerFeature(@"Unmounting volumes"));
}

@end

@implementation NSCoder (DarlingPublicCompletions)

// Defaults for coders that do not track failures themselves (NSKeyedUnarchiver overrides all of them): the first
// error is recorded and returned by -error; decoding failures raise.
- (NSDecodingFailurePolicy)decodingFailurePolicy
{
    return NSDecodingFailurePolicyRaiseException;
}

- (NSError *)error
{
    return objc_getAssociatedObject(self, &DarlingCoderErrorKey);
}

- (void)failWithError:(NSError *)error
{
    if (objc_getAssociatedObject(self, &DarlingCoderErrorKey) == nil && error != nil)
        objc_setAssociatedObject(self, &DarlingCoderErrorKey, error, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (const void *)decodeBytesWithMinimumLength:(NSUInteger)length
{
    NSUInteger actual = 0;
    const void *bytes = [self decodeBytesWithReturnedLength:&actual];
    if (bytes != NULL && actual < length)
    {
        [self failWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSCoderReadCorruptError userInfo:@{NSLocalizedDescriptionKey: @"The decoded bytes are shorter than the minimum length."}]];
        return NULL;
    }
    return bytes;
}

- (const uint8_t *)decodeBytesForKey:(NSString *)key minimumLength:(NSUInteger)length
{
    NSUInteger actual = 0;
    const uint8_t *bytes = [self decodeBytesForKey:key returnedLength:&actual];
    if (bytes != NULL && actual < length)
    {
        [self failWithError:[NSError errorWithDomain:NSCocoaErrorDomain code:NSCoderReadCorruptError userInfo:@{NSLocalizedDescriptionKey: @"The decoded bytes are shorter than the minimum length."}]];
        return NULL;
    }
    return bytes;
}

// The NeXT archiver object calls are the plain object calls of this coder.
- (id)decodeNXObject
{
    return [self decodeObject];
}

- (void)encodeNXObject:(id)object
{
    [self encodeObject:object];
}

- (void)encodePropertyList:(id)plist
{
    [self encodeObject:plist];
}

@end

@implementation NSStream (DarlingPublicCompletions)

// CFStreamCreateBoundPair is looked up at run time: some CoreFoundation/CFNetwork builds do not export it, and a
// missing symbol must raise here rather than abort the process at first call.
+ (void)getBoundStreamsWithBufferSize:(NSUInteger)bufferSize inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    typedef void (*CreateBoundPair)(CFAllocatorRef, CFReadStreamRef *, CFWriteStreamRef *, CFIndex);
    CreateBoundPair create = (CreateBoundPair)dlsym(RTLD_DEFAULT, "CFStreamCreateBoundPair");
    if (create == NULL)
        [NSException raise:NSInternalInconsistencyException format:@"+[NSStream getBoundStreamsWithBufferSize:inputStream:outputStream:]: CFStreamCreateBoundPair is not available"];
    CFReadStreamRef read = NULL;
    CFWriteStreamRef write = NULL;
    create(kCFAllocatorDefault, &read, &write, (CFIndex)bufferSize);
    if (inputStream) *inputStream = [(NSInputStream *)read autorelease]; else if (read) CFRelease(read);
    if (outputStream) *outputStream = [(NSOutputStream *)write autorelease]; else if (write) CFRelease(write);
}

+ (void)getStreamsToHostWithName:(NSString *)hostname port:(NSInteger)port inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    CFReadStreamRef read = NULL;
    CFWriteStreamRef write = NULL;
    CFStreamCreatePairWithSocketToHost(kCFAllocatorDefault, (CFStringRef)hostname, (UInt32)port, inputStream ? &read : NULL, outputStream ? &write : NULL);
    if (inputStream) *inputStream = [(NSInputStream *)read autorelease];
    if (outputStream) *outputStream = [(NSOutputStream *)write autorelease];
}

+ (void)getStreamsToHost:(NSHost *)host port:(NSInteger)port inputStream:(NSInputStream **)inputStream outputStream:(NSOutputStream **)outputStream
{
    [self getStreamsToHostWithName:([host name] ?: [host address]) port:port inputStream:inputStream outputStream:outputStream];
}

@end
