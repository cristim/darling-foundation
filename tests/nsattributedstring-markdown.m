// NSAttributedString Markdown initializers, parsing options and source positions.
#import <Foundation/Foundation.h>
static int fails, checks;
#define CK(c, ...) do { checks++; if (!(c)) { fails++; printf("FAIL line %d: ", __LINE__); printf(__VA_ARGS__); printf("\n"); } } while (0)
#define S(x) ([(x) UTF8String])

static NSAttributedString *md(NSString *s, NSAttributedStringMarkdownParsingOptions *o)
{
    NSError *e = nil;
    NSAttributedString *a = [[NSAttributedString alloc] initWithMarkdownString:s options:o baseURL:nil error:&e];
    if (!a) printf("parse error: %s\n", S([e description]));
    return a;
}
static NSUInteger intentAt(NSAttributedString *a, NSUInteger i)
{
    return [[a attribute:NSInlinePresentationIntentAttributeName atIndex:i effectiveRange:NULL] unsignedIntegerValue];
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    @autoreleasepool {
        NSAttributedStringMarkdownParsingOptions *o = [[NSAttributedStringMarkdownParsingOptions alloc] init];
        CK(!o.allowsExtendedAttributes && o.interpretedSyntax == NSAttributedStringMarkdownInterpretedSyntaxFull && o.failurePolicy == NSAttributedStringMarkdownParsingFailureReturnError && o.languageCode == nil && !o.appliesSourcePositionAttributes, "option defaults");
        NSAttributedStringMarkdownParsingOptions *oc = [o copy];
        o.languageCode = @"fr"; o.allowsExtendedAttributes = YES;
        CK(oc.languageCode == nil && !oc.allowsExtendedAttributes, "copy is independent");
        NSAttributedStringMarkdownParsingOptions *oc2 = [o copy];
        CK([oc2.languageCode isEqual:@"fr"] && oc2.allowsExtendedAttributes, "copy keeps values");

        NSAttributedString *a = md(@"plain **bold** and *em* and ~~gone~~ `code`", nil);
        CK([[a string] isEqual:@"plain bold and em and gone code"], "text: %s", S([a string]));
        CK(intentAt(a, 6) == NSInlinePresentationIntentStronglyEmphasized, "strong");
        CK(intentAt(a, 15) == NSInlinePresentationIntentEmphasized, "emphasis");
        CK(intentAt(a, 22) == NSInlinePresentationIntentStrikethrough, "strikethrough");
        CK(intentAt(a, 27) == NSInlinePresentationIntentCode, "code span");
        CK(intentAt(a, 0) == 0, "plain has no intent");

        a = md(@"***both***", nil);
        CK([[a string] isEqual:@"both"] && intentAt(a, 0) == (NSInlinePresentationIntentEmphasized | NSInlinePresentationIntentStronglyEmphasized), "nested emphasis: %s %lu", S([a string]), (unsigned long)intentAt(a, 0));

        a = md(@"see [the docs](https://example.com/a?b=1) now", nil);
        CK([[a string] isEqual:@"see the docs now"], "link text: %s", S([a string]));
        id link = [a attribute:@"NSLink" atIndex:5 effectiveRange:NULL];
        CK([link isKindOfClass:[NSURL class]] && [[link absoluteString] isEqual:@"https://example.com/a?b=1"], "link url");
        CK([a attribute:@"NSLink" atIndex:0 effectiveRange:NULL] == nil, "link scope");

        a = md(@"![alt text](pic.png)", nil);
        CK([[a string] isEqual:@"alt text"] && [[a attribute:NSAlternateDescriptionAttributeName atIndex:0 effectiveRange:NULL] isEqual:@"alt text"] && [[[a attribute:NSImageURLAttributeName atIndex:0 effectiveRange:NULL] absoluteString] isEqual:@"pic.png"], "image");

        NSError *e = nil;
        a = [[NSAttributedString alloc] initWithMarkdownString:@"[rel](page.html)" options:nil baseURL:[NSURL URLWithString:@"https://example.org/dir/"] error:&e];
        CK([[[a attribute:@"NSLink" atIndex:0 effectiveRange:NULL] absoluteString] isEqual:@"https://example.org/dir/page.html"], "relative link against baseURL");

        a = md(@"<https://auto.example>", nil);
        CK([[a string] isEqual:@"https://auto.example"] && [a attribute:@"NSLink" atIndex:0 effectiveRange:NULL] != nil, "autolink");

        a = md(@"a \\*not em\\* b `` `tick` `` c", nil);
        CK([[a string] isEqual:@"a *not em* b `tick` c"], "escapes and double-backtick code: %s", S([a string]));

        a = md(@"snake_case_word and 2*3*4", nil);
        CK(intentAt(a, 6) == 0, "intraword underscores are literal: %s", S([a string]));

        // breaks
        a = md(@"one\ntwo  \nthree", nil);
        CK([[a string] isEqual:@"one two\nthree"], "soft and hard breaks: %s", S([[a string] stringByReplacingOccurrencesOfString:@"\n" withString:@"\\n"]));
        CK(intentAt(a, 3) == NSInlinePresentationIntentSoftBreak && intentAt(a, 7) == NSInlinePresentationIntentLineBreak, "break intents");

        // blocks
        a = md(@"# Title\n\nbody text\n\n- one\n- two\n\n> quoted\n\n```\ncode line\n```", nil);
        CK([[a string] isEqual:@"Title\nbody text\none\ntwo\nquoted\ncode line"], "blocks: %s", S([[a string] stringByReplacingOccurrencesOfString:@"\n" withString:@"|"]));
        CK(intentAt(a, [[a string] length] - 2) == NSInlinePresentationIntentCode, "fenced code is code");
        a = md(@"Heading\n=======\ntext", nil);
        CK([[a string] isEqual:@"Heading\ntext"], "setext heading: %s", S([[a string] stringByReplacingOccurrencesOfString:@"\n" withString:@"|"]));
        a = md(@"a\n\n---\n\nb", nil);
        CK([[a string] isEqual:@"a\nb"], "thematic break dropped");
        a = md(@"1. first\n2. second", nil);
        CK([[a string] isEqual:@"first\nsecond"], "ordered list: %s", S([a string]));

        // options
        a = md(@"hello", o);
        CK([[a attribute:NSLanguageIdentifierAttributeName atIndex:0 effectiveRange:NULL] isEqual:@"fr"], "language code applied");
        a = md(@"a    b", nil);
        CK([[a string] isEqual:@"a b"], "whitespace collapsed");
        NSAttributedStringMarkdownParsingOptions *keep = [[NSAttributedStringMarkdownParsingOptions alloc] init];
        keep.interpretedSyntax = NSAttributedStringMarkdownInterpretedSyntaxInlineOnlyPreservingWhitespace;
        a = md(@"a    b", keep);
        CK([[a string] isEqual:@"a    b"], "whitespace preserved: '%s'", S([a string]));
        a = md(@"^[text](customkey: value)", nil);
        CK([[a string] isEqual:@"^text"] && [[[a attribute:@"NSLink" atIndex:1 effectiveRange:NULL] absoluteString] isEqual:@"customkey:"], "without extended attributes it is a caret plus a link: %s", S([a string]));
        a = md(@"^[text](customkey: value)", o);
        CK([[a string] isEqual:@"text"] && [[a attribute:@"customkey" atIndex:0 effectiveRange:NULL] isEqual:@"value"], "extended attribute applied: %s", S([a string]));

        // source positions
        NSAttributedStringMarkdownParsingOptions *pos = [[NSAttributedStringMarkdownParsingOptions alloc] init];
        pos.appliesSourcePositionAttributes = YES;
        NSString *src = @"first line\n\nsecond line";
        a = md(src, pos);
        NSAttributedStringMarkdownSourcePosition *p = [a attribute:NSMarkdownSourcePositionAttributeName atIndex:[[a string] length] - 1 effectiveRange:NULL];
        CK(p && p.startLine == 3 && p.endLine == 3 && p.startColumn == 1, "source position of the second block");
        CK(p && NSEqualRanges([p rangeInString:src], NSMakeRange(12, 11)), "rangeInString: %s", p ? S(NSStringFromRange([p rangeInString:src])) : "nil");
        CK(NSEqualRanges([[[NSAttributedStringMarkdownSourcePosition alloc] initWithStartLine:9 startColumn:1 endLine:9 endColumn:2] rangeInString:src], NSMakeRange(NSNotFound, 0)), "out of range gives NSNotFound");
        NSData *d = [NSKeyedArchiver archivedDataWithRootObject:p requiringSecureCoding:YES error:NULL];
        id r = [NSKeyedUnarchiver unarchivedObjectOfClass:[NSAttributedStringMarkdownSourcePosition class] fromData:d error:NULL];
        CK([r isEqual:p], "source position round trip");
        a = md(@"x", nil);
        CK([a attribute:NSMarkdownSourcePositionAttributeName atIndex:0 effectiveRange:NULL] == nil, "no positions by default");

        // data and file entry points
        a = [[NSAttributedString alloc] initWithMarkdown:[@"**d**" dataUsingEncoding:NSUTF8StringEncoding] options:nil baseURL:nil error:&e];
        CK([[a string] isEqual:@"d"], "initWithMarkdown:");
        unsigned char bad[] = {0xff, 0xfe, 0xfd};
        e = nil;
        a = [[NSAttributedString alloc] initWithMarkdown:[NSData dataWithBytes:bad length:3] options:nil baseURL:nil error:&e];
        CK(a == nil && e != nil, "invalid UTF-8 fails with an error");
        NSString *path = [NSTemporaryDirectory() stringByAppendingPathComponent:@"md-test.md"];
        [@"*from file*" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL];
        a = [[NSAttributedString alloc] initWithContentsOfMarkdownFileAtURL:[NSURL fileURLWithPath:path] options:nil baseURL:nil error:&e];
        CK([[a string] isEqual:@"from file"] && intentAt(a, 0) == NSInlinePresentationIntentEmphasized, "initWithContentsOfMarkdownFileAtURL:");
        e = nil;
        a = [[NSAttributedString alloc] initWithContentsOfMarkdownFileAtURL:[NSURL fileURLWithPath:@"/nonexistent/x.md"] options:nil baseURL:nil error:&e];
        CK(a == nil && e != nil, "missing file");
        [[NSFileManager defaultManager] removeItemAtPath:path error:NULL];
    }
    printf("%s: %d checks, %d failures\n", fails ? "FAIL" : "PASS", checks, fails);
    return fails != 0;
}
