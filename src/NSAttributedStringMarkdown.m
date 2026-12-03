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

// NSAttributedStringMarkdownParsingOptions, NSAttributedStringMarkdownSourcePosition and the attribute keys of the
// Markdown initializers. Tests: nsattributedstring-markdown.m.
// QUIRK: source position columns count UTF-8 bytes of the line and the end column is inclusive (inferred from
// the CommonMark parser convention).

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
