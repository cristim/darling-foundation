#import <Foundation/NSAttributedString.h>

@class NSURL, NSError;

NS_ASSUME_NONNULL_BEGIN

// a NSString
FOUNDATION_EXPORT const NSAttributedStringKey NSAlternateDescriptionAttributeName NS_SWIFT_NAME(alternateDescription);
// a NSURL
FOUNDATION_EXPORT const NSAttributedStringKey NSImageURLAttributeName NS_SWIFT_NAME(imageURL);
// a NSAttributedStringMarkdownSourcePosition
FOUNDATION_EXPORT const NSAttributedStringKey NSMarkdownSourcePositionAttributeName NS_SWIFT_NAME(markdownSourcePosition);

typedef NS_ENUM(NSInteger, NSAttributedStringMarkdownParsingFailurePolicy) {
    // If parsing fails, return an error from the appropriate constructor.
    NSAttributedStringMarkdownParsingFailureReturnError = 0,
    // If parsing fails, and if possible, return a partial string.
    NSAttributedStringMarkdownParsingFailureReturnPartiallyParsedIfPossible = 1,
} NS_REFINED_FOR_SWIFT;

typedef NS_ENUM(NSInteger, NSAttributedStringMarkdownInterpretedSyntax) {
    // Interpret the full Markdown syntax and produce all relevant attributes.
    NSAttributedStringMarkdownInterpretedSyntaxFull = 0,
    // Parse all Markdown text, but interpret only attributes that apply to inline spans.
    NSAttributedStringMarkdownInterpretedSyntaxInlineOnly = 1,
    // Like InlineOnly, but keep consecutive whitespace as written.
    NSAttributedStringMarkdownInterpretedSyntaxInlineOnlyPreservingWhitespace = 2
} NS_REFINED_FOR_SWIFT;

NS_REFINED_FOR_SWIFT
@interface NSAttributedStringMarkdownSourcePosition : NSObject <NSCopying, NSSecureCoding>

@property (readonly) NSInteger startLine;
@property (readonly) NSInteger startColumn;
@property (readonly) NSInteger endLine;
@property (readonly) NSInteger endColumn;

- (instancetype)initWithStartLine:(NSInteger)startLine startColumn:(NSInteger)startColumn endLine:(NSInteger)endLine endColumn:(NSInteger)endColumn;
- (NSRange)rangeInString:(NSString *)string;

@end

NS_REFINED_FOR_SWIFT
@interface NSAttributedStringMarkdownParsingOptions : NSObject <NSCopying>

- (instancetype)init;

// Whether to allow parsing extensions to Markdown that specify extended attributes. Defaults to NO.
@property BOOL allowsExtendedAttributes;
@property NSAttributedStringMarkdownInterpretedSyntax interpretedSyntax;
@property NSAttributedStringMarkdownParsingFailurePolicy failurePolicy;
// The BCP-47 language code applied as NSLanguageIdentifierAttributeName where no other language is set.
@property (nullable, copy) NSString *languageCode;
@property BOOL appliesSourcePositionAttributes;

@end

@interface NSAttributedString (NSAttributedStringCreateFromMarkdown)

- (nullable instancetype)initWithContentsOfMarkdownFileAtURL:(NSURL *)markdownFile
                                                     options:(nullable NSAttributedStringMarkdownParsingOptions *)options
                                                     baseURL:(nullable NSURL *)baseURL
                                                       error:(NSError **)error NS_REFINED_FOR_SWIFT;
- (nullable instancetype)initWithMarkdown:(NSData *)markdown
                                  options:(nullable NSAttributedStringMarkdownParsingOptions *)options
                                  baseURL:(nullable NSURL *)baseURL
                                    error:(NSError **)error NS_REFINED_FOR_SWIFT;
- (nullable instancetype)initWithMarkdownString:(NSString *)markdownString
                                        options:(nullable NSAttributedStringMarkdownParsingOptions *)options
                                        baseURL:(nullable NSURL *)baseURL
                                          error:(NSError **)error NS_REFINED_FOR_SWIFT;

@end

NS_ASSUME_NONNULL_END
