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

// NSSpellServer. The server keeps the delegate and the registered languages; -run serves the registered
// languages by running the run loop and never returns, as documented.
// QUIRK: spelling requests normally arrive through the system spelling service over distributed objects;
// that service is not part of this Foundation, so -run only keeps the process alive. User dictionaries are
// read from ~/Library/Spelling/<language>, one word per line. Evidence tier: inference from the header and
// documentation. Test: nsspellserver.m.

#import <Foundation/NSSpellServer.h>
#import <Foundation/NSString.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSFileManager.h>
#import <Foundation/NSPathUtilities.h>
#import <Foundation/NSRunLoop.h>
#import <Foundation/NSDate.h>
#import <Foundation/NSCharacterSet.h>

NSString *const NSGrammarRange = @"NSGrammarRange";
NSString *const NSGrammarUserDescription = @"NSGrammarUserDescription";
NSString *const NSGrammarCorrections = @"NSGrammarCorrections";

@implementation NSSpellServer {
    id<NSSpellServerDelegate> _delegate;
    NSMutableDictionary *_languages; // language -> vendor
}

- (instancetype)init
{
    if ((self = [super init])) _languages = [[NSMutableDictionary alloc] init];
    return self;
}

- (void)dealloc
{
    [_languages release];
    [super dealloc];
}

- (id<NSSpellServerDelegate>)delegate { return _delegate; }
- (void)setDelegate:(id<NSSpellServerDelegate>)delegate { _delegate = delegate; }

- (BOOL)registerLanguage:(NSString *)language byVendor:(NSString *)vendor
{
    if (![language length]) return NO;
    _languages[language] = vendor ?: @"";
    return YES;
}

- (NSString *)userDictionaryDirectory
{
    return [NSHomeDirectory() stringByAppendingPathComponent:@"Library/Spelling"];
}

- (BOOL)isWordInUserDictionaries:(NSString *)word caseSensitive:(BOOL)caseSensitive
{
    if (![word length]) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *dir = [self userDictionaryDirectory];
    for (NSString *name in [fm contentsOfDirectoryAtPath:dir error:NULL]) {
        NSString *text = [NSString stringWithContentsOfFile:[dir stringByAppendingPathComponent:name] encoding:NSUTF8StringEncoding error:NULL];
        for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
            NSString *w = [line stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            if (caseSensitive ? [w isEqualToString:word] : [w caseInsensitiveCompare:word] == NSOrderedSame) return YES;
        }
    }
    return NO;
}

- (void)run
{
    // Runs until the process is terminated.
    for (;;) [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode beforeDate:[NSDate distantFuture]];
}

@end
