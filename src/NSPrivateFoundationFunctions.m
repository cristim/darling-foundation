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

// Private Foundation functions that other frameworks bind.
// QUIRK: _NSErrorWithFilePathErrnoAndVariant(path, errno, variant) builds the NSCocoaErrorDomain error of a
// failed file operation: the Cocoa code for the errno, the path as NSFilePath (or NSURL when `path` is a
// URL, plus its path), the POSIX error as the underlying error, and `variant` (when set) as the
// NSUserStringVariant that selects the wording of the description. A variant of "Read" selects the read
// error codes, any other variant the write codes. Evidence tier: inference from the name and the sibling
// helpers in _NSFileErrors.m. Test: nserror-filepath-errno-variant.m.
// QUIRK: NSRequestConcreteImplementation(self, _cmd, cls) raises NSInvalidArgumentException naming the
// method that a concrete subclass of the abstract class `cls` must override. Evidence tier: inference
// from the name and from the macro of the same name used inside this Foundation. Test:
// nsrequestconcreteimplementation.m.
// Both log one line on stderr when DARLING_LOG_PRIVATE_SYMBOLS is set.

#import <Foundation/NSError.h>
#import <Foundation/NSException.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSString.h>
#import <Foundation/NSObjCRuntime.h>
#import "_NSFileErrors.h"
#import <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>

static void logPrivate(const char *name)
{
    if (getenv("DARLING_LOG_PRIVATE_SYMBOLS")) fprintf(stderr, "Foundation: private symbol %s called\n", name);
}

FOUNDATION_EXPORT NSError *_NSErrorWithFilePathErrnoAndVariant(id path, int err, NSString *variant);
FOUNDATION_EXPORT void NSRequestConcreteImplementation(id self, SEL _cmd, Class cls) __attribute__((noreturn));

NSError *_NSErrorWithFilePathErrnoAndVariant(id path, int err, NSString *variant)
{
    logPrivate("_NSErrorWithFilePathErrnoAndVariant");
    BOOL isURL = [path isKindOfClass:[NSURL class]];
    NSMutableDictionary *extra = [NSMutableDictionary dictionary];
    if (isURL) extra[NSURLErrorKey] = path;
    if (variant) extra[@"NSUserStringVariant"] = @[variant];
    return _NSFileErrorWithErrno(err, isURL ? [path path] : path, [variant isEqualToString:@"Read"], extra);
}

void NSRequestConcreteImplementation(id self, SEL _cmd, Class cls)
{
    logPrivate("NSRequestConcreteImplementation");
    Class target = cls ?: [self class];
    BOOL isClass = object_isClass(self);
    [NSException raise:NSInvalidArgumentException format:@"*** %c[%@ %@]: concrete implementation required (subclass of %@ must override)",
        isClass ? '+' : '-', NSStringFromClass(isClass ? (Class)self : [self class]), NSStringFromSelector(_cmd), NSStringFromClass(target)];
    abort();
}
