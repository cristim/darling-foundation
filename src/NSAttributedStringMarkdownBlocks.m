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

// Block-level Markdown parsing and the NSAttributedString Markdown initializers.
// QUIRK: NSPresentationIntent does not exist in this Foundation, so block structure produces no
// NSPresentationIntentAttributeName; blocks are separated by a newline (Apple joins them without a separator and
// carries the structure in the intent attribute), and list markers are dropped. Evidence tier: inference.
// Test: nsattributedstring-markdown.m.

#import <Foundation/NSAttributedStringMarkdown.h>
#import <Foundation/NSAttributedString.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSData.h>
#import <Foundation/NSError.h>
#import <Foundation/NSCoder.h>
#import <Foundation/NSArray.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSCharacterSet.h>
#import <Foundation/FoundationErrors.h>
#import "NSAttributedStringMarkdownInternal.h"

static NSAttributedStringKey const LinkKey = @"NSLink";

static NSAttributedString *parseMarkdown(NSString *source, NSAttributedStringMarkdownParsingOptions *options, NSURL *baseURL)
{
    BOOL preserve = options.interpretedSyntax == NSAttributedStringMarkdownInterpretedSyntaxInlineOnlyPreservingWhitespace;
    BOOL extended = options.allowsExtendedAttributes;
    NSMutableDictionary *base = [NSMutableDictionary dictionary];
    if (options.languageCode) base[NSLanguageIdentifierAttributeName] = options.languageCode;

    NSString *normalized = [[source stringByReplacingOccurrencesOfString:@"\r\n" withString:@"\n"] stringByReplacingOccurrencesOfString:@"\r" withString:@"\n"];
    NSArray *lines = [normalized componentsSeparatedByString:@"\n"];
    NSMutableAttributedString *out = [[[NSMutableAttributedString alloc] init] autorelease];
    BOOL positions = options.appliesSourcePositionAttributes;

    void (^emit)(NSString *, NSDictionary *, NSUInteger, NSUInteger, NSUInteger) = ^(NSString *text, NSDictionary *attrs, NSUInteger first, NSUInteger last, NSUInteger lastLen) {
        if (![text length] && !([out length])) return;
        if ([out length]) _NSMarkdownAppendText(out, @"\n", base);
        NSMutableAttributedString *block = [[[NSMutableAttributedString alloc] init] autorelease];
        _NSMarkdownParseInline(text, attrs, baseURL, preserve, extended, block);
        if (positions && [block length]) {
            NSAttributedStringMarkdownSourcePosition *p = [[[NSAttributedStringMarkdownSourcePosition alloc] initWithStartLine:(NSInteger)first + 1 startColumn:1 endLine:(NSInteger)last + 1 endColumn:MAX((NSInteger)lastLen, 1)] autorelease];
            [block addAttribute:NSMarkdownSourcePositionAttributeName value:p range:NSMakeRange(0, [block length])];
        }
        [out appendAttributedString:block];
    };

    NSUInteger i = 0, count = [lines count];
    NSCharacterSet *ws = [NSCharacterSet whitespaceCharacterSet];
    while (i < count) {
        NSString *line = lines[i];
        NSString *trim = [line stringByTrimmingCharactersInSet:ws];
        if (![trim length]) { i++; continue; }

        // fenced code block
        if ([trim hasPrefix:@"```"] || [trim hasPrefix:@"~~~"]) {
            NSString *fence = [trim substringToIndex:3];
            NSUInteger start = i++;
            NSMutableArray *body = [NSMutableArray array];
            while (i < count && ![[lines[i] stringByTrimmingCharactersInSet:ws] hasPrefix:fence]) [body addObject:lines[i++]];
            NSUInteger last = i < count ? i : count - 1;
            if (i < count) i++;
            {
                NSString *code = [body componentsJoinedByString:@"\n"];
                if ([out length]) _NSMarkdownAppendText(out, @"\n", base);
                NSMutableAttributedString *blk = [[[NSMutableAttributedString alloc] init] autorelease];
                _NSMarkdownAppendText(blk, code, _NSMarkdownWithIntent(base, NSInlinePresentationIntentCode));
                if (positions && [blk length])
                    [blk addAttribute:NSMarkdownSourcePositionAttributeName value:[[[NSAttributedStringMarkdownSourcePosition alloc] initWithStartLine:(NSInteger)start + 1 startColumn:1 endLine:(NSInteger)last + 1 endColumn:MAX((NSInteger)[lines[last] length], 1)] autorelease] range:NSMakeRange(0, [blk length])];
                [out appendAttributedString:blk];
            }
            continue;
        }
        // thematic break
        NSString *noSpace = [trim stringByReplacingOccurrencesOfString:@" " withString:@""];
        if ([noSpace length] >= 3 && ([[noSpace stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"-"]] length] == 0 ||
            [[noSpace stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"*"]] length] == 0 ||
            [[noSpace stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"_"]] length] == 0)) { i++; continue; }
        // ATX heading
        if ([trim hasPrefix:@"#"]) {
            NSUInteger level = 0; while (level < [trim length] && [trim characterAtIndex:level] == '#') level++;
            if (level <= 6 && (level == [trim length] || [trim characterAtIndex:level] == ' ')) {
                NSString *text = [[trim substringFromIndex:level] stringByTrimmingCharactersInSet:ws];
                while ([text hasSuffix:@"#"]) text = [[text substringToIndex:[text length] - 1] stringByTrimmingCharactersInSet:ws];
                emit(text, base, i, i, [line length]);
                i++;
                continue;
            }
        }
        // block quote, list item, indented code: take the item text, one block per line group
        NSMutableArray *para = [NSMutableArray array];
        NSUInteger first = i;
        while (i < count) {
            NSString *l = lines[i], *t = [l stringByTrimmingCharactersInSet:ws];
            if (![t length]) break;
            if ([para count] && ([t hasPrefix:@"#"] || [t hasPrefix:@"```"] || [t hasPrefix:@"~~~"])) break;
            // setext heading underline
            if ([para count] && [[t stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"=-"]] length] == 0 && ([t hasPrefix:@"="] || [t hasPrefix:@"-"])) {
                NSString *text = [para componentsJoinedByString:@"\n"];
                emit(text, base, first, i, [l length]);
                para = nil; i++;
                break;
            }
            NSString *content = l;
            if ([t hasPrefix:@">"]) { content = [[t substringFromIndex:1] stringByTrimmingCharactersInSet:ws]; }
            else if ([t hasPrefix:@"- "] || [t hasPrefix:@"* "] || [t hasPrefix:@"+ "]) {
                if ([para count]) break;
                content = [[t substringFromIndex:2] stringByTrimmingCharactersInSet:ws];
            } else {
                NSUInteger d = 0;
                while (d < [t length] && [t characterAtIndex:d] >= '0' && [t characterAtIndex:d] <= '9') d++;
                if (d > 0 && d + 1 < [t length] && ([t characterAtIndex:d] == '.' || [t characterAtIndex:d] == ')') && [t characterAtIndex:d + 1] == ' ') {
                    if ([para count]) break;
                    content = [[t substringFromIndex:d + 2] stringByTrimmingCharactersInSet:ws];
                } else if ([l hasPrefix:@"    "] && ![para count]) {
                    NSString *code = [l substringFromIndex:4];
                    NSMutableArray *codeLines = [NSMutableArray arrayWithObject:code];
                    i++;
                    while (i < count && ([lines[i] hasPrefix:@"    "] || ![[lines[i] stringByTrimmingCharactersInSet:ws] length])) { [codeLines addObject:[lines[i] length] >= 4 ? [lines[i] substringFromIndex:4] : @""]; i++; }
                    while ([[codeLines lastObject] length] == 0 && [codeLines count] > 1) [codeLines removeLastObject];
                    if ([out length]) _NSMarkdownAppendText(out, @"\n", base);
                    _NSMarkdownAppendText(out, [codeLines componentsJoinedByString:@"\n"], _NSMarkdownWithIntent(base, NSInlinePresentationIntentCode));
                    para = nil;
                    break;
                }
            }
            [para addObject:content];
            i++;
        }
        if (para && [para count]) {
            NSString *text = [para componentsJoinedByString:@"\n"];
            emit(text, base, first, i - 1, [lines[i - 1] length]);
        }
    }
    return out;
}

@implementation NSAttributedString (NSAttributedStringCreateFromMarkdown)

- (instancetype)initWithMarkdownString:(NSString *)markdownString options:(NSAttributedStringMarkdownParsingOptions *)options baseURL:(NSURL *)baseURL error:(NSError **)error
{
    if (!markdownString) { [self release]; return nil; }
    NSAttributedString *parsed = parseMarkdown(markdownString, options ?: [[[NSAttributedStringMarkdownParsingOptions alloc] init] autorelease], baseURL);
    NSAttributedString *result = [self initWithAttributedString:parsed];
    return result;
}

- (instancetype)initWithMarkdown:(NSData *)markdown options:(NSAttributedStringMarkdownParsingOptions *)options baseURL:(NSURL *)baseURL error:(NSError **)error
{
    NSString *s = markdown ? [[[NSString alloc] initWithData:markdown encoding:NSUTF8StringEncoding] autorelease] : nil;
    if (!s) {
        if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFileReadInapplicableStringEncodingError userInfo:@{NSLocalizedDescriptionKey: @"The Markdown data is not valid UTF-8."}];
        [self release];
        return nil;
    }
    return [self initWithMarkdownString:s options:options baseURL:baseURL error:error];
}

- (instancetype)initWithContentsOfMarkdownFileAtURL:(NSURL *)markdownFile options:(NSAttributedStringMarkdownParsingOptions *)options baseURL:(NSURL *)baseURL error:(NSError **)error
{
    NSData *data = [NSData dataWithContentsOfURL:markdownFile options:0 error:error];
    if (!data) { [self release]; return nil; }
    return [self initWithMarkdown:data options:options baseURL:baseURL ?: [markdownFile URLByDeletingLastPathComponent] error:error];
}

@end
