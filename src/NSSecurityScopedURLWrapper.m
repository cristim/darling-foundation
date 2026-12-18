// Shape observed on macOS 26.1 (probe X79b): an NSObject subclass conforming to NSSecureCoding and
// NSCoding (not NSCopying), with -init, -initWithURL:, -url, -initWithCoder:, -encodeWithCoder:,
// -isEqual:, -hash and -description.
#import <Foundation/NSObject.h>
#import <Foundation/NSURL.h>
#import <Foundation/NSCoder.h>

@interface NSSecurityScopedURLWrapper : NSObject <NSSecureCoding>
{
    NSURL *_url;
}
- (instancetype)initWithURL:(NSURL *)url;
- (NSURL *)url;
@end

@implementation NSSecurityScopedURLWrapper

+ (BOOL)supportsSecureCoding
{
    return YES;
}

- (instancetype)init
{
    return [self initWithURL:nil];
}

- (instancetype)initWithURL:(NSURL *)url
{
    if ((self = [super init]))
    {
        _url = [url copy];
    }
    return self;
}

// GUESS: the archive key is not observable without reading the archive format of the native class.
- (instancetype)initWithCoder:(NSCoder *)coder
{
    return [self initWithURL:[coder decodeObjectOfClass:[NSURL class] forKey:@"NS.url"]];
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:_url forKey:@"NS.url"];
}

- (NSURL *)url
{
    return _url;
}

- (BOOL)isEqual:(id)other
{
    if (other == self)
    {
        return YES;
    }
    if (![other isKindOfClass:[NSSecurityScopedURLWrapper class]])
    {
        return NO;
    }
    NSURL *otherURL = ((NSSecurityScopedURLWrapper *)other)->_url;
    return _url == otherURL || [_url isEqual:otherURL];
}

- (NSUInteger)hash
{
    return [_url hash];
}

// GUESS: the native description format was not probed.
- (NSString *)description
{
    return [NSString stringWithFormat:@"<%@: %p url=%@>", [self class], self, _url];
}

- (void)dealloc
{
    [_url release];
    [super dealloc];
}

@end
