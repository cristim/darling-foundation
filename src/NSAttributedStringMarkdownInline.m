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

// Inline Markdown syntax for -[NSAttributedString initWithMarkdown...]: emphasis, strong emphasis, strikethrough,
// code spans, links, images, autolinks, escapes, soft and hard breaks, and extended attributes (^[text](key: value),
// only when allowsExtendedAttributes is set). Test: nsattributedstring-markdown.m.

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

static BOOL isPunct(unichar c) { return c < 128 && ispunct((int)c); }

NSDictionary *_NSMarkdownWithIntent(NSDictionary *attrs, NSUInteger intent)
{
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary:attrs];
    d[NSInlinePresentationIntentAttributeName] = @([attrs[NSInlinePresentationIntentAttributeName] unsignedIntegerValue] | intent);
    return d;
}

static NSDictionary *withAttr(NSDictionary *attrs, NSString *key, id value)
{
    NSMutableDictionary *d = [NSMutableDictionary dictionaryWithDictionary:attrs];
    d[key] = value;
    return d;
}

static NSURL *resolvedURL(NSString *s, NSURL *base)
{
    NSString *t = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSURL *u = [NSURL URLWithString:t relativeToURL:base];
    return u ?: [NSURL URLWithString:[t stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] relativeToURL:base];
}

// Index of the "]" matching the "[" before `from`, or NSNotFound.
static NSUInteger matchBracket(NSString *s, NSUInteger from)
{
    NSInteger depth = 1;
    for (NSUInteger i = from; i < [s length]; i++) {
        unichar c = [s characterAtIndex:i];
        if (c == '\\') { i++; continue; }
        if (c == '`') { // skip code spans
            NSUInteger run = 1; while (i + run < [s length] && [s characterAtIndex:i + run] == '`') run++;
            NSRange rest = NSMakeRange(i + run, [s length] - i - run);
            NSString *fence = [@"" stringByPaddingToLength:run withString:@"`" startingAtIndex:0];
            NSRange close = [s rangeOfString:fence options:0 range:rest];
            if (close.location != NSNotFound) i = NSMaxRange(close) - 1; else i += run - 1;
            continue;
        }
        if (c == '[') depth++;
        else if (c == ']' && --depth == 0) return i;
    }
    return NSNotFound;
}

void _NSMarkdownAppendText(NSMutableAttributedString *out, NSString *text, NSDictionary *attrs)
{
    if ([text length]) [out appendAttributedString:[[[NSAttributedString alloc] initWithString:text attributes:attrs] autorelease]];
}

// Finds the closing delimiter for an emphasis run starting at `from` (after the opener).
static NSUInteger findCloser(NSString *s, NSUInteger from, NSString *delim)
{
    NSUInteger n = [s length], dl = [delim length];
    unichar d0 = [delim characterAtIndex:0];
    for (NSUInteger i = from; i + dl <= n; i++) {
        unichar c = [s characterAtIndex:i];
        if (c == '\\') { i++; continue; }
        if (c == '`') {
            NSUInteger run = 1; while (i + run < n && [s characterAtIndex:i + run] == '`') run++;
            NSRange close = [s rangeOfString:[@"" stringByPaddingToLength:run withString:@"`" startingAtIndex:0] options:0 range:NSMakeRange(i + run, n - i - run)];
            if (close.location != NSNotFound) i = NSMaxRange(close) - 1; else i += run - 1;
            continue;
        }
        if (c != d0 || ![[s substringWithRange:NSMakeRange(i, dl)] isEqualToString:delim]) continue;
        if (i == from) continue;
        unichar prev = [s characterAtIndex:i - 1];
        if (prev == ' ' || prev == '\n' || prev == '\t') continue; // right-flanking
        if (d0 == '_' && i + dl < n && isalnum([s characterAtIndex:i + dl])) continue; // no intraword underscore emphasis
        return i;
    }
    return NSNotFound;
}

void _NSMarkdownParseInline(NSString *s, NSDictionary *attrs, NSURL *baseURL, BOOL preserveWS, BOOL extended, NSMutableAttributedString *out)
{
    NSUInteger n = [s length];
    NSMutableString *plain = [NSMutableString string];
    void (^flush)(void) = ^{ _NSMarkdownAppendText(out, plain, attrs); [plain setString:@""]; };
    for (NSUInteger i = 0; i < n; ) {
        unichar c = [s characterAtIndex:i];
        if (c == '\\' && i + 1 < n) {
            unichar nx = [s characterAtIndex:i + 1];
            if (nx == '\n') { flush(); _NSMarkdownAppendText(out, @"\n", _NSMarkdownWithIntent(attrs, NSInlinePresentationIntentLineBreak)); i += 2; continue; }
            if (isPunct(nx)) { [plain appendFormat:@"%C", nx]; i += 2; continue; }
        }
        if (c == '`') {
            NSUInteger run = 1; while (i + run < n && [s characterAtIndex:i + run] == '`') run++;
            NSString *fence = [@"" stringByPaddingToLength:run withString:@"`" startingAtIndex:0];
            NSUInteger searchFrom = i + run;
            NSRange close = NSMakeRange(NSNotFound, 0);
            while (searchFrom < n) {
                NSRange r = [s rangeOfString:fence options:0 range:NSMakeRange(searchFrom, n - searchFrom)];
                if (r.location == NSNotFound) break;
                NSUInteger e = NSMaxRange(r);
                if ((r.location == 0 || [s characterAtIndex:r.location - 1] != '`') && (e >= n || [s characterAtIndex:e] != '`')) { close = r; break; }
                searchFrom = e;
            }
            if (close.location != NSNotFound) {
                flush();
                NSString *code = [[s substringWithRange:NSMakeRange(i + run, close.location - i - run)] stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
                if ([code length] > 2 && [code hasPrefix:@" "] && [code hasSuffix:@" "] && [[code stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@" "]] length])
                    code = [code substringWithRange:NSMakeRange(1, [code length] - 2)];
                _NSMarkdownAppendText(out, code, _NSMarkdownWithIntent(attrs, NSInlinePresentationIntentCode));
                i = NSMaxRange(close);
                continue;
            }
            [plain appendString:fence]; i += run; continue;
        }
        if (c == '<') {
            NSRange close = [s rangeOfString:@">" options:0 range:NSMakeRange(i + 1, n - i - 1)];
            if (close.location != NSNotFound) {
                NSString *inner = [s substringWithRange:NSMakeRange(i + 1, close.location - i - 1)];
                NSRange colon = [inner rangeOfString:@":"];
                if (colon.location != NSNotFound && colon.location >= 2 && [inner rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]].location == NSNotFound) {
                    flush();
                    NSURL *u = [NSURL URLWithString:inner];
                    _NSMarkdownAppendText(out, inner, u ? withAttr(attrs, LinkKey, u) : attrs);
                    i = NSMaxRange(close);
                    continue;
                }
            }
        }
        BOOL image = (c == '!' && i + 1 < n && [s characterAtIndex:i + 1] == '[');
        BOOL extAttr = (extended && c == '^' && i + 1 < n && [s characterAtIndex:i + 1] == '[');
        if (c == '[' || image || extAttr) {
            NSUInteger open = i + ((image || extAttr) ? 1 : 0);
            NSUInteger close = matchBracket(s, open + 1);
            if (close != NSNotFound && close + 1 < n && [s characterAtIndex:close + 1] == '(') {
                NSInteger depth = 1; NSUInteger j = close + 2;
                for (; j < n; j++) {
                    unichar d = [s characterAtIndex:j];
                    if (d == '\\') { j++; continue; }
                    if (d == '(') depth++;
                    else if (d == ')' && --depth == 0) break;
                }
                if (j < n) {
                    NSString *label = [s substringWithRange:NSMakeRange(open + 1, close - open - 1)];
                    NSString *dest = [s substringWithRange:NSMakeRange(close + 2, j - close - 2)];
                    flush();
                    if (extAttr) {
                        // ^[text](key: value, ...)
                        NSMutableDictionary *ea = [NSMutableDictionary dictionaryWithDictionary:attrs];
                        for (NSString *pair in [dest componentsSeparatedByString:@","]) {
                            NSRange colon = [pair rangeOfString:@":"];
                            if (colon.location == NSNotFound) continue;
                            NSString *k = [[pair substringToIndex:colon.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                            NSString *v = [[pair substringFromIndex:NSMaxRange(colon)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                            if ([k length]) ea[k] = [v isEqualToString:@"true"] ? @YES : [v isEqualToString:@"false"] ? @NO : v;
                        }
                        _NSMarkdownParseInline(label, ea, baseURL, preserveWS, extended, out);
                    } else {
                        // Destination is the first whitespace-separated word; an optional title after it is ignored.
                        NSString *d1 = [dest stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                        NSRange sp = [d1 rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]];
                        if (sp.location != NSNotFound && ![d1 hasPrefix:@"<"]) d1 = [d1 substringToIndex:sp.location];
                        if ([d1 hasPrefix:@"<"] && [d1 hasSuffix:@">"]) d1 = [d1 substringWithRange:NSMakeRange(1, [d1 length] - 2)];
                        NSURL *u = [d1 length] ? resolvedURL(d1, baseURL) : nil;
                        if (image) {
                            NSMutableAttributedString *alt = [[[NSMutableAttributedString alloc] init] autorelease];
                            _NSMarkdownParseInline(label, attrs, baseURL, preserveWS, extended, alt);
                            NSDictionary *ia = attrs;
                            if (u) ia = withAttr(ia, NSImageURLAttributeName, u);
                            ia = withAttr(ia, NSAlternateDescriptionAttributeName, [alt string]);
                            _NSMarkdownAppendText(out, [alt string], ia);
                        } else {
                            _NSMarkdownParseInline(label, u ? withAttr(attrs, LinkKey, u) : attrs, baseURL, preserveWS, extended, out);
                        }
                    }
                    i = j + 1;
                    continue;
                }
            }
        }
        if (c == '~' && i + 1 < n && [s characterAtIndex:i + 1] == '~' && i + 2 < n && [s characterAtIndex:i + 2] != ' ') {
            NSUInteger e = findCloser(s, i + 2, @"~~");
            if (e != NSNotFound) {
                flush();
                _NSMarkdownParseInline([s substringWithRange:NSMakeRange(i + 2, e - i - 2)], _NSMarkdownWithIntent(attrs, NSInlinePresentationIntentStrikethrough), baseURL, preserveWS, extended, out);
                i = e + 2;
                continue;
            }
        }
        if ((c == '*' || c == '_') && i + 3 < n && [s characterAtIndex:i + 1] == c && [s characterAtIndex:i + 2] == c && [s characterAtIndex:i + 3] != c && [s characterAtIndex:i + 3] != ' ') {
            // ***text*** is emphasis inside strong emphasis
            NSString *triple = [@"" stringByPaddingToLength:3 withString:[NSString stringWithFormat:@"%C", c] startingAtIndex:0];
            NSUInteger e = findCloser(s, i + 3, triple);
            if (e != NSNotFound) {
                flush();
                _NSMarkdownParseInline([s substringWithRange:NSMakeRange(i + 3, e - i - 3)],
                            _NSMarkdownWithIntent(attrs, NSInlinePresentationIntentStronglyEmphasized | NSInlinePresentationIntentEmphasized),
                            baseURL, preserveWS, extended, out);
                i = e + 3;
                continue;
            }
        }
        if ((c == '*' || c == '_') && i + 1 < n) {
            BOOL leftOK = (c == '*') || i == 0 || !isalnum([s characterAtIndex:i - 1]);
            BOOL strong = [s characterAtIndex:i + 1] == c && i + 2 < n;
            NSString *delim = [@"" stringByPaddingToLength:strong ? 2 : 1 withString:[NSString stringWithFormat:@"%C", c] startingAtIndex:0];
            NSUInteger after = i + [delim length];
            if (leftOK && after < n && [s characterAtIndex:after] != ' ' && [s characterAtIndex:after] != '\n') {
                NSUInteger e = findCloser(s, after, delim);
                if (e != NSNotFound) {
                    flush();
                    _NSMarkdownParseInline([s substringWithRange:NSMakeRange(after, e - after)],
                                _NSMarkdownWithIntent(attrs, strong ? NSInlinePresentationIntentStronglyEmphasized : NSInlinePresentationIntentEmphasized),
                                baseURL, preserveWS, extended, out);
                    i = e + [delim length];
                    continue;
                }
            }
        }
        if (c == '\n') {
            BOOL hard = i >= 2 && [s characterAtIndex:i - 1] == ' ' && [s characterAtIndex:i - 2] == ' ';
            while ([plain hasSuffix:@" "]) [plain deleteCharactersInRange:NSMakeRange([plain length] - 1, 1)];
            flush();
            _NSMarkdownAppendText(out, hard ? @"\n" : @" ", _NSMarkdownWithIntent(attrs, hard ? NSInlinePresentationIntentLineBreak : NSInlinePresentationIntentSoftBreak));
            i++;
            while (i < n && [s characterAtIndex:i] == ' ') i++; // leading spaces of the next line are dropped
            continue;
        }
        if (!preserveWS && (c == ' ' || c == '\t') && [plain length] && ([plain characterAtIndex:[plain length] - 1] == ' ')) { i++; continue; }
        [plain appendFormat:@"%C", (unichar)((!preserveWS && c == '\t') ? ' ' : c)];
        i++;
    }
    flush();
}

