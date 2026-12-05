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

// NSBundle localisation and resource lookup methods and NSUserDefaults forced-value queries that the public headers
// declare and that were missing. Behaviour follows the header documentation.

#import <Foundation/Foundation.h>
#import <Foundation/NSCalendarDate.h>
#import <objc/runtime.h>
#import <stdlib.h>
#import <string.h>
#import <math.h>
#import <ctype.h>
#import <dlfcn.h>

@implementation NSBundle (DarlingPublicCompletions)

+ (NSURL *)URLForResource:(NSString *)name withExtension:(NSString *)ext subdirectory:(NSString *)subpath inBundleWithURL:(NSURL *)bundleURL
{
    return [[NSBundle bundleWithURL:bundleURL] URLForResource:name withExtension:ext subdirectory:subpath];
}

+ (NSArray *)URLsForResourcesWithExtension:(NSString *)ext subdirectory:(NSString *)subpath inBundleWithURL:(NSURL *)bundleURL
{
    return [[NSBundle bundleWithURL:bundleURL] URLsForResourcesWithExtension:ext subdirectory:subpath];
}

// The directory is the bundle (or plain resource directory) to look in.
+ (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext inDirectory:(NSString *)bundlePath
{
    return [[NSBundle bundleWithPath:bundlePath] pathForResource:name ofType:ext];
}

+ (NSArray *)preferredLocalizationsFromArray:(NSArray *)localizationsArray forPreferences:(NSArray *)preferencesArray
{
    return [(NSArray *)CFBundleCopyLocalizationsForPreferences((CFArrayRef)localizationsArray, (CFArrayRef)preferencesArray) autorelease];
}

- (NSAttributedString *)localizedAttributedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)tableName
{
    return [[[NSAttributedString alloc] initWithString:[self localizedStringForKey:key value:value table:tableName]] autorelease];
}

// QUIRK: the documentation does not say how the localizations list interacts with the bundle's own localization
// list; only the given list is consulted. Evidence tier: inference. Test: tests/nsbundle-completions.m
// Looks the key up in the table (Localizable.strings by default) of each given localization in order; the first
// localization that has the key wins. Without a hit the value is returned, or the key when the value is empty.
- (NSString *)localizedStringForKey:(NSString *)key value:(NSString *)value table:(NSString *)tableName localizations:(NSArray *)localizations
{
    NSString *table = [tableName length] ? tableName : @"Localizable";
    for (NSString *localization in localizations)
    {
        NSURL *url = [self URLForResource:table withExtension:@"strings" subdirectory:nil localization:localization];
        NSDictionary *strings = url ? [NSDictionary dictionaryWithContentsOfURL:url] : nil;
        NSString *found = strings[key];
        if (found)
            return found;
    }
    return [value length] ? value : key;
}

@end

@implementation NSUserDefaults (DarlingPublicCompletions)

- (BOOL)objectIsForcedForKey:(NSString *)key
{
    return CFPreferencesAppValueIsForced((CFStringRef)key, kCFPreferencesCurrentApplication);
}

- (BOOL)objectIsForcedForKey:(NSString *)key inDomain:(NSString *)domain
{
    return CFPreferencesAppValueIsForced((CFStringRef)key, (CFStringRef)domain);
}

@end
