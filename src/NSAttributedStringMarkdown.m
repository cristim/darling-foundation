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

// Markdown parsing options, source positions and the NSAttributedString Markdown initializers.
// The parser handles CommonMark inline syntax (emphasis, strong emphasis, strikethrough, code spans, links,
// images, autolinks, escapes, soft and hard breaks) and the common block syntax (paragraphs, ATX and setext
// headings, fenced and indented code, block quotes, list items).
// QUIRK: NSPresentationIntent does not exist in this Foundation, so block structure produces no
// NSPresentationIntentAttributeName; blocks are separated by a newline in the result (Apple joins them
// without a separator and carries the structure in the intent attribute), and list markers are dropped.
// Evidence tier: inference from the header. Extended attributes (^[text](key: value)) are only recognized
// when allowsExtendedAttributes is set, and then only keys that are already attribute names of this
// Foundation are applied. Tests: nsattributedstring-markdown.m.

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

const NSAttributedStringKey NSAlternateDescriptionAttributeName = @"NSAlternateDescription";
const NSAttributedStringKey NSImageURLAttributeName = @"NSImageURL";
const NSAttributedStringKey NSMarkdownSourcePositionAttributeName = @"NSMarkdownSourcePosition";

@implementation NSAttributedStringMarkdownSourcePosition {
    NSInteger _startLine, _startColumn, _endLine, _endColumn;
}

@synthesize startLine = _startLine, startColumn = _startColumn, endLine = _endLine, endColumn = _endColumn;

+ (BOOL)supportsSecureCoding { return YES; }

- (instancetype)initWithStartLine:(NSInteger)startLine startColumn:(NSInteger)startColumn endLine:(NSInteger)endLine endColumn:(NSInteger)endColumn
{
    if ((self = [super init])) { _startLine = startLine; _startColumn = startColumn; _endLine = endLine; _endColumn = endColumn; }
    return self;
}

- (id)copyWithZone:(NSZone *)zone { return [self retain]; }

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeInteger:_startLine forKey:@"startLine"];
    [coder encodeInteger:_startColumn forKey:@"startColumn"];
    [coder encodeInteger:_endLine forKey:@"endLine"];
    [coder encodeInteger:_endColumn forKey:@"endColumn"];
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    return [self initWithStartLine:[coder decodeIntegerForKey:@"startLine"] startColumn:[coder decodeIntegerForKey:@"startColumn"]
                           endLine:[coder decodeIntegerForKey:@"endLine"] endColumn:[coder decodeIntegerForKey:@"endColumn"]];
}

- (BOOL)isEqual:(id)o
{
    if (o == self) return YES;
    if (![o isKindOfClass:[NSAttributedStringMarkdownSourcePosition class]]) return NO;
    NSAttributedStringMarkdownSourcePosition *p = o;
    return _startLine == p->_startLine && _startColumn == p->_startColumn && _endLine == p->_endLine && _endColumn == p->_endColumn;
}

- (NSUInteger)hash { return _startLine * 31 + _startColumn * 17 + _endLine * 7 + _endColumn; }

// Lines and columns are 1-based; a column counts UTF-8 bytes of its line and the end column is the column of the
// last character (inclusive). QUIRK: inferred from the CommonMark parser convention. Evidence tier: inference.
- (NSRange)rangeInString:(NSString *)string
{
    NSMutableArray *lineStarts = [NSMutableArray arrayWithObject:@0];
    NSUInteger i = 0, n = [string length];
    while (i < n) {
        NSUInteger end;
        [string getLineStart:NULL end:&end contentsEnd:NULL forRange:NSMakeRange(i, 0)];
        if (end >= n) break;
        [lineStarts addObject:@(end)];
        i = end;
    }
    if (_startLine < 1 || _endLine < _startLine || _endLine > (NSInteger)[lineStarts count] || _startColumn < 1 || _endColumn < 1) return NSMakeRange(NSNotFound, 0);
    NSUInteger (^offset)(NSInteger, NSInteger, BOOL) = ^NSUInteger(NSInteger line, NSInteger column, BOOL after) {
        NSUInteger start = [lineStarts[line - 1] unsignedIntegerValue];
        NSUInteger end = line < (NSInteger)[lineStarts count] ? [lineStarts[line] unsignedIntegerValue] : n;
        NSString *lineText = [string substringWithRange:NSMakeRange(start, end - start)];
        NSData *bytes = [lineText dataUsingEncoding:NSUTF8StringEncoding];
        NSUInteger byteIndex = (NSUInteger)(column - 1) + (after ? 1 : 0);
        if (byteIndex > [bytes length]) return NSNotFound;
        NSString *prefix = [[[NSString alloc] initWithData:[bytes subdataWithRange:NSMakeRange(0, byteIndex)] encoding:NSUTF8StringEncoding] autorelease];
        return prefix ? start + [prefix length] : NSNotFound;
    };
    NSUInteger from = offset(_startLine, _startColumn, NO), to = offset(_endLine, _endColumn, YES);
    if (from == NSNotFound || to == NSNotFound || to < from) return NSMakeRange(NSNotFound, 0);
    return NSMakeRange(from, to - from);
}

@end

@implementation NSAttributedStringMarkdownParsingOptions

@synthesize allowsExtendedAttributes, interpretedSyntax, failurePolicy, languageCode, appliesSourcePositionAttributes;

- (instancetype)init { return [super init]; }

- (void)dealloc { [languageCode release]; [super dealloc]; }

- (id)copyWithZone:(NSZone *)zone
{
    NSAttributedStringMarkdownParsingOptions *o = [[[self class] allocWithZone:zone] init];
    o.allowsExtendedAttributes = allowsExtendedAttributes;
    o.interpretedSyntax = interpretedSyntax;
    o.failurePolicy = failurePolicy;
    o.languageCode = languageCode;
    o.appliesSourcePositionAttributes = appliesSourcePositionAttributes;
    return o;
}

@end

static NSAttributedStringKey const LinkKey = @"NSLink";

static BOOL isPunct(unichar c) { return c < 128 && ispunct((int)c); }

static NSDictionary *withIntent(NSDictionary *attrs, NSUInteger intent)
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

static void parseInline(NSString *s, NSDictionary *attrs, NSURL *baseURL, BOOL preserveWS, BOOL extended, NSMutableAttributedString *out);

static void appendText(NSMutableAttributedString *out, NSString *text, NSDictionary *attrs)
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

static void parseInline(NSString *s, NSDictionary *attrs, NSURL *baseURL, BOOL preserveWS, BOOL extended, NSMutableAttributedString *out)
{
    NSUInteger n = [s length];
    NSMutableString *plain = [NSMutableString string];
    void (^flush)(void) = ^{ appendText(out, plain, attrs); [plain setString:@""]; };
    for (NSUInteger i = 0; i < n; ) {
        unichar c = [s characterAtIndex:i];
        if (c == '\\' && i + 1 < n) {
            unichar nx = [s characterAtIndex:i + 1];
            if (nx == '\n') { flush(); appendText(out, @"\n", withIntent(attrs, NSInlinePresentationIntentLineBreak)); i += 2; continue; }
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
                appendText(out, code, withIntent(attrs, NSInlinePresentationIntentCode));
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
                    appendText(out, inner, u ? withAttr(attrs, LinkKey, u) : attrs);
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
                        parseInline(label, ea, baseURL, preserveWS, extended, out);
                    } else {
                        // Destination is the first whitespace-separated word; an optional title after it is ignored.
                        NSString *d1 = [dest stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                        NSRange sp = [d1 rangeOfCharacterFromSet:[NSCharacterSet whitespaceCharacterSet]];
                        if (sp.location != NSNotFound && ![d1 hasPrefix:@"<"]) d1 = [d1 substringToIndex:sp.location];
                        if ([d1 hasPrefix:@"<"] && [d1 hasSuffix:@">"]) d1 = [d1 substringWithRange:NSMakeRange(1, [d1 length] - 2)];
                        NSURL *u = [d1 length] ? resolvedURL(d1, baseURL) : nil;
                        if (image) {
                            NSMutableAttributedString *alt = [[[NSMutableAttributedString alloc] init] autorelease];
                            parseInline(label, attrs, baseURL, preserveWS, extended, alt);
                            NSDictionary *ia = attrs;
                            if (u) ia = withAttr(ia, NSImageURLAttributeName, u);
                            ia = withAttr(ia, NSAlternateDescriptionAttributeName, [alt string]);
                            appendText(out, [alt string], ia);
                        } else {
                            parseInline(label, u ? withAttr(attrs, LinkKey, u) : attrs, baseURL, preserveWS, extended, out);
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
                parseInline([s substringWithRange:NSMakeRange(i + 2, e - i - 2)], withIntent(attrs, NSInlinePresentationIntentStrikethrough), baseURL, preserveWS, extended, out);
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
                parseInline([s substringWithRange:NSMakeRange(i + 3, e - i - 3)],
                            withIntent(attrs, NSInlinePresentationIntentStronglyEmphasized | NSInlinePresentationIntentEmphasized),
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
                    parseInline([s substringWithRange:NSMakeRange(after, e - after)],
                                withIntent(attrs, strong ? NSInlinePresentationIntentStronglyEmphasized : NSInlinePresentationIntentEmphasized),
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
            appendText(out, hard ? @"\n" : @" ", withIntent(attrs, hard ? NSInlinePresentationIntentLineBreak : NSInlinePresentationIntentSoftBreak));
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

typedef struct { NSUInteger firstLine, lastLine; } LineSpan;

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
        if ([out length]) appendText(out, @"\n", base);
        NSMutableAttributedString *block = [[[NSMutableAttributedString alloc] init] autorelease];
        parseInline(text, attrs, baseURL, preserve, extended, block);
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
                if ([out length]) appendText(out, @"\n", base);
                NSMutableAttributedString *blk = [[[NSMutableAttributedString alloc] init] autorelease];
                appendText(blk, code, withIntent(base, NSInlinePresentationIntentCode));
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
                    if ([out length]) appendText(out, @"\n", base);
                    appendText(out, [codeLines componentsJoinedByString:@"\n"], withIntent(base, NSInlinePresentationIntentCode));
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
