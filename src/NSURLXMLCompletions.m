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

// NSXMLParser stream initialiser and external entity policy, and the encodingInvalidCharacters initialisers of NSURL and
// NSURLComponents, from the public headers and documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

static char DarlingXMLPolicyKey, DarlingXMLAllowedKey;

@implementation NSXMLParser (DarlingPublicCompletions)

// The stream is read to its end when the parser is created, then parsed as data.
- (instancetype)initWithStream:(NSInputStream *)stream
{
    NSMutableData *data = [NSMutableData data];
    [stream open];
    uint8_t buffer[4096];
    NSInteger n;
    while ((n = [stream read:buffer maxLength:sizeof(buffer)]) > 0)
        [data appendBytes:buffer length:(NSUInteger)n];
    [stream close];
    return [self initWithData:data];
}

// This parser never resolves external entities, which is the documented default policy (Never); the setting and
// the allowed URL set are kept for callers that read them back.
- (NSXMLParserExternalEntityResolvingPolicy)externalEntityResolvingPolicy
{
    return (NSXMLParserExternalEntityResolvingPolicy)[objc_getAssociatedObject(self, &DarlingXMLPolicyKey) unsignedIntegerValue];
}

- (void)setExternalEntityResolvingPolicy:(NSXMLParserExternalEntityResolvingPolicy)policy
{
    objc_setAssociatedObject(self, &DarlingXMLPolicyKey, @(policy), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

- (NSSet *)allowedExternalEntityURLs
{
    return objc_getAssociatedObject(self, &DarlingXMLAllowedKey);
}

- (void)setAllowedExternalEntityURLs:(NSSet *)urls
{
    objc_setAssociatedObject(self, &DarlingXMLAllowedKey, urls, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

@end

#pragma mark - NSURL, NSURLComponents

// Percent-encodes what is not valid in a URL string: every byte outside the unreserved, reserved and '%' characters,
// leaving existing %XX escapes alone. QUIRK: the documentation says invalid characters are percent-encoded without
// saying per component; one character set is applied to the whole string, and internationalized host names are
// percent-encoded rather than converted to Punycode. Evidence tier: inference. Test: tests/nsurl-xml-completions.m
static NSString *DarlingEncodeInvalidURLCharacters(NSString *string)
{
    const char *allowed = "-._~:/?#[]@!$&'()*+,;=";
    NSData *utf8 = [string dataUsingEncoding:NSUTF8StringEncoding];
    const uint8_t *b = [utf8 bytes];
    NSUInteger n = [utf8 length];
    NSMutableString *out = [NSMutableString stringWithCapacity:n];
    for (NSUInteger i = 0; i < n; i++)
    {
        uint8_t c = b[i];
        BOOL keep = (c >= '0' && c <= '9') || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c < 128 && c != 0 && strchr(allowed, c));
        if (c == '%' && i + 2 < n && isxdigit(b[i + 1]) && isxdigit(b[i + 2]))
            keep = YES;
        if (keep)
            [out appendFormat:@"%c", c];
        else
            [out appendFormat:@"%%%02X", c];
    }
    return out;
}

@implementation NSURL (DarlingPublicCompletions)

+ (instancetype)URLWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [[[self alloc] initWithString:URLString encodingInvalidCharacters:encodingInvalidCharacters] autorelease];
}

- (instancetype)initWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [self initWithString:(encodingInvalidCharacters && URLString) ? DarlingEncodeInvalidURLCharacters(URLString) : URLString];
}

@end

@implementation NSURLComponents (DarlingPublicCompletions)

+ (instancetype)componentsWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [[[self alloc] initWithString:URLString encodingInvalidCharacters:encodingInvalidCharacters] autorelease];
}

- (instancetype)initWithString:(NSString *)URLString encodingInvalidCharacters:(BOOL)encodingInvalidCharacters
{
    return [self initWithString:(encodingInvalidCharacters && URLString) ? DarlingEncodeInvalidURLCharacters(URLString) : URLString];
}

// The host as it appears in the URL string. Internationalized host names are not converted to Punycode here, so
// this equals the percent-encoded host.
- (NSString *)encodedHost
{
    return [self percentEncodedHost];
}

- (void)setEncodedHost:(NSString *)host
{
    [self setPercentEncodedHost:host];
}

@end
