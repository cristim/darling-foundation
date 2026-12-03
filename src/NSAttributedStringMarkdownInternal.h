#import <Foundation/NSAttributedString.h>
#import <Foundation/NSURL.h>

// Inline Markdown parsing shared by the parser files (hidden symbols).
#define MD_HIDDEN __attribute__((visibility("hidden")))
MD_HIDDEN void _NSMarkdownParseInline(NSString *s, NSDictionary *attrs, NSURL *baseURL, BOOL preserveWS, BOOL extended, NSMutableAttributedString *out);
MD_HIDDEN void _NSMarkdownAppendText(NSMutableAttributedString *out, NSString *text, NSDictionary *attrs);
MD_HIDDEN NSDictionary *_NSMarkdownWithIntent(NSDictionary *attrs, NSUInteger intent);
