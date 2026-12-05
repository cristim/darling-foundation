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

// NSMorphology, NSMorphologyPronoun, NSMorphologyCustomPronoun, NSTermOfAddress and NSInflectionRule,
// from the public headers and documentation.
// QUIRK: there is no per-user grammar setting in Darling, so +[NSMorphology userMorphology] is unspecified
// and +[NSTermOfAddress currentUser] is the neutral term. Evidence tier: inference. Test: nsmorphology.m
// (test_user_morphology_unspecified, test_term_current_user).

#import <Foundation/NSMorphology.h>
#import <Foundation/NSInflectionRule.h>
#import <Foundation/NSTermOfAddress.h>
#import <Foundation/NSCoder.h>
#import <Foundation/NSException.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSSet.h>
#import <Foundation/NSLocale.h>
#import <Foundation/FoundationErrors.h>
#import <dispatch/dispatch.h>

static NSString *baseLanguage(NSString *language)
{
    NSString *l = [[language lowercaseString] stringByReplacingOccurrencesOfString:@"_" withString:@"-"];
    NSRange r = [l rangeOfString:@"-"];
    return r.location == NSNotFound ? l : [l substringToIndex:r.location];
}

// Languages with grammatical agreement support (documented for inflection: English, French, German,
// Italian, Portuguese, Spanish, Hindi). Evidence tier: inference from Apple documentation.
static BOOL languageSupportsInflection(NSString *language)
{
    static NSSet *langs;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ langs = [[NSSet alloc] initWithObjects:@"en", @"fr", @"de", @"it", @"pt", @"es", @"hi", nil]; });
    return language && [langs containsObject:baseLanguage(language)];
}

@implementation NSMorphology {
    NSGrammaticalGender _grammaticalGender;
    NSGrammaticalPartOfSpeech _partOfSpeech;
    NSGrammaticalNumber _number;
    NSGrammaticalCase _grammaticalCase;
    NSGrammaticalDetermination _determination;
    NSGrammaticalPerson _grammaticalPerson;
    NSGrammaticalPronounType _pronounType;
    NSGrammaticalDefiniteness _definiteness;
    NSMutableDictionary *_customPronouns;
}

@synthesize grammaticalGender = _grammaticalGender, partOfSpeech = _partOfSpeech, number = _number,
    grammaticalCase = _grammaticalCase, determination = _determination, grammaticalPerson = _grammaticalPerson,
    pronounType = _pronounType, definiteness = _definiteness;

+ (BOOL)supportsSecureCoding { return YES; }

- (id)copyWithZone:(NSZone *)zone
{
    NSMorphology *m = [[[self class] allocWithZone:zone] init];
    m->_grammaticalGender = _grammaticalGender;
    m->_partOfSpeech = _partOfSpeech;
    m->_number = _number;
    m->_grammaticalCase = _grammaticalCase;
    m->_determination = _determination;
    m->_grammaticalPerson = _grammaticalPerson;
    m->_pronounType = _pronounType;
    m->_definiteness = _definiteness;
    if (_customPronouns) m->_customPronouns = [[NSMutableDictionary alloc] initWithDictionary:_customPronouns copyItems:YES];
    return m;
}

- (void)dealloc
{
    [_customPronouns release];
    [super dealloc];
}

static NSArray *morphologyKeys(void)
{
    return @[@"NSGrammaticalGender", @"NSGrammaticalPartOfSpeech", @"NSGrammaticalNumber", @"NSGrammaticalCase",
             @"NSGrammaticalDetermination", @"NSGrammaticalPerson", @"NSGrammaticalPronounType", @"NSGrammaticalDefiniteness"];
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    NSArray *k = morphologyKeys();
    NSInteger v[] = {_grammaticalGender, _partOfSpeech, _number, _grammaticalCase, _determination, _grammaticalPerson, _pronounType, _definiteness};
    for (NSUInteger i = 0; i < 8; i++) [coder encodeInteger:v[i] forKey:k[i]];
    if ([_customPronouns count]) [coder encodeObject:_customPronouns forKey:@"NSCustomPronouns"];
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    if (![coder allowsKeyedCoding]) { [self release]; return nil; }
    if ((self = [super init])) {
        NSArray *k = morphologyKeys();
        _grammaticalGender = (NSGrammaticalGender)[coder decodeIntegerForKey:k[0]];
        _partOfSpeech = (NSGrammaticalPartOfSpeech)[coder decodeIntegerForKey:k[1]];
        _number = (NSGrammaticalNumber)[coder decodeIntegerForKey:k[2]];
        _grammaticalCase = (NSGrammaticalCase)[coder decodeIntegerForKey:k[3]];
        _determination = (NSGrammaticalDetermination)[coder decodeIntegerForKey:k[4]];
        _grammaticalPerson = (NSGrammaticalPerson)[coder decodeIntegerForKey:k[5]];
        _pronounType = (NSGrammaticalPronounType)[coder decodeIntegerForKey:k[6]];
        _definiteness = (NSGrammaticalDefiniteness)[coder decodeIntegerForKey:k[7]];
        NSDictionary *c = [coder decodeObjectOfClasses:[NSSet setWithObjects:[NSDictionary class], [NSString class], [NSMorphologyCustomPronoun class], nil] forKey:@"NSCustomPronouns"];
        if ([c isKindOfClass:[NSDictionary class]]) _customPronouns = [[NSMutableDictionary alloc] initWithDictionary:c];
    }
    return self;
}

- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSMorphology class]]) return NO;
    NSMorphology *o = other;
    return _grammaticalGender == o->_grammaticalGender && _partOfSpeech == o->_partOfSpeech && _number == o->_number
        && _grammaticalCase == o->_grammaticalCase && _determination == o->_determination
        && _grammaticalPerson == o->_grammaticalPerson && _pronounType == o->_pronounType && _definiteness == o->_definiteness
        && ([_customPronouns count] == [o->_customPronouns count]) && (![_customPronouns count] || [_customPronouns isEqual:o->_customPronouns]);
}

- (NSUInteger)hash
{
    return _grammaticalGender | (_partOfSpeech << 3) | (_number << 8) | (_grammaticalCase << 12) | (_determination << 17)
        | (_grammaticalPerson << 19) | (_pronounType << 22) | ((NSUInteger)_definiteness << 25);
}

- (NSString *)description
{
    return [NSString stringWithFormat:@"<morphology: gender=%ld partOfSpeech=%ld number=%ld case=%ld determination=%ld person=%ld pronounType=%ld definiteness=%ld>",
            (long)_grammaticalGender, (long)_partOfSpeech, (long)_number, (long)_grammaticalCase, (long)_determination,
            (long)_grammaticalPerson, (long)_pronounType, (long)_definiteness];
}

- (NSMorphologyCustomPronoun *)customPronounForLanguage:(NSString *)language
{
    return _customPronouns[baseLanguage(language)];
}

- (BOOL)setCustomPronoun:(NSMorphologyCustomPronoun *)features forLanguage:(NSString *)language error:(NSError **)error
{
    if (![NSMorphologyCustomPronoun isSupportedForLanguage:language]) {
        if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFeatureUnsupportedError userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Custom pronouns are not supported for language %@.", language]}];
        return NO;
    }
    if (features) {
        // QUIRK: every required form must be present; the error code is inferred. Evidence tier: inference.
        for (NSString *key in [NSMorphologyCustomPronoun requiredKeysForLanguage:language]) {
            if (![[features valueForKey:key] length]) {
                if (error) *error = [NSError errorWithDomain:NSCocoaErrorDomain code:NSFormattingError userInfo:@{NSLocalizedDescriptionKey: [NSString stringWithFormat:@"The custom pronoun is missing the required form %@.", key]}];
                return NO;
            }
        }
    }
    NSString *l = baseLanguage(language);
    if (features) {
        if (!_customPronouns) _customPronouns = [[NSMutableDictionary alloc] init];
        _customPronouns[l] = [[features copy] autorelease];
    } else {
        [_customPronouns removeObjectForKey:l];
    }
    return YES;
}

- (BOOL)isUnspecified
{
    return !_grammaticalGender && !_partOfSpeech && !_number && !_grammaticalCase && !_determination
        && !_grammaticalPerson && !_pronounType && !_definiteness && ![_customPronouns count];
}

+ (NSMorphology *)userMorphology
{
    return [[[NSMorphology alloc] init] autorelease];
}

@end

@implementation NSMorphologyPronoun {
    NSString *_pronoun;
    NSMorphology *_morphology;
    NSMorphology *_dependentMorphology;
}

+ (BOOL)supportsSecureCoding { return YES; }

- (instancetype)initWithPronoun:(NSString *)pronoun morphology:(NSMorphology *)morphology dependentMorphology:(NSMorphology *)dependentMorphology
{
    if (!pronoun || !morphology) {
        [self release];
        [NSException raise:NSInvalidArgumentException format:@"*** -[NSMorphologyPronoun initWithPronoun:morphology:dependentMorphology:]: nil pronoun or morphology"];
    }
    if ((self = [super init])) {
        _pronoun = [pronoun copy];
        _morphology = [morphology copy];
        _dependentMorphology = [dependentMorphology copy];
    }
    return self;
}

- (void)dealloc
{
    [_pronoun release]; [_morphology release]; [_dependentMorphology release];
    [super dealloc];
}

- (NSString *)pronoun { return _pronoun; }
- (NSMorphology *)morphology { return _morphology; }
- (NSMorphology *)dependentMorphology { return _dependentMorphology; }

- (id)copyWithZone:(NSZone *)zone { return [self retain]; }

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:_pronoun forKey:@"NSPronoun"];
    [coder encodeObject:_morphology forKey:@"NSMorphology"];
    [coder encodeObject:_dependentMorphology forKey:@"NSDependentMorphology"];
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    NSString *p = [coder decodeObjectOfClass:[NSString class] forKey:@"NSPronoun"];
    NSMorphology *m = [coder decodeObjectOfClass:[NSMorphology class] forKey:@"NSMorphology"];
    NSMorphology *d = [coder decodeObjectOfClass:[NSMorphology class] forKey:@"NSDependentMorphology"];
    if (!p || !m) { [self release]; return nil; }
    return [self initWithPronoun:p morphology:m dependentMorphology:d];
}

- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSMorphologyPronoun class]]) return NO;
    NSMorphologyPronoun *o = other;
    return [_pronoun isEqual:o->_pronoun] && [_morphology isEqual:o->_morphology]
        && (_dependentMorphology == o->_dependentMorphology || [_dependentMorphology isEqual:o->_dependentMorphology]);
}

- (NSUInteger)hash { return [_pronoun hash] ^ [_morphology hash]; }

@end

@implementation NSMorphologyCustomPronoun {
    NSString *_subjectForm, *_objectForm, *_possessiveForm, *_possessiveAdjectiveForm, *_reflexiveForm;
}

@dynamic subjectForm, objectForm, possessiveForm, possessiveAdjectiveForm, reflexiveForm;

+ (BOOL)supportsSecureCoding { return YES; }

+ (BOOL)isSupportedForLanguage:(NSString *)language { return languageSupportsInflection(language); }

// QUIRK: the set of required forms per language is not documented; all five forms are required.
// Evidence tier: inference. Test: nsmorphology.m (test_custom_pronoun_required_keys).
+ (NSArray *)requiredKeysForLanguage:(NSString *)language
{
    if (![self isSupportedForLanguage:language]) return @[];
    return @[@"subjectForm", @"objectForm", @"possessiveForm", @"possessiveAdjectiveForm", @"reflexiveForm"];
}

#define ACCESSORS(name, setter) \
- (NSString *)name { return _##name; } \
- (void)setter:(NSString *)v { if (v != _##name) { [_##name release]; _##name = [v copy]; } }
ACCESSORS(subjectForm, setSubjectForm)
ACCESSORS(objectForm, setObjectForm)
ACCESSORS(possessiveForm, setPossessiveForm)
ACCESSORS(possessiveAdjectiveForm, setPossessiveAdjectiveForm)
ACCESSORS(reflexiveForm, setReflexiveForm)

- (void)dealloc
{
    [_subjectForm release]; [_objectForm release]; [_possessiveForm release]; [_possessiveAdjectiveForm release]; [_reflexiveForm release];
    [super dealloc];
}

- (id)copyWithZone:(NSZone *)zone
{
    NSMorphologyCustomPronoun *c = [[[self class] allocWithZone:zone] init];
    c.subjectForm = _subjectForm; c.objectForm = _objectForm; c.possessiveForm = _possessiveForm;
    c.possessiveAdjectiveForm = _possessiveAdjectiveForm; c.reflexiveForm = _reflexiveForm;
    return c;
}

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeObject:_subjectForm forKey:@"subjectForm"];
    [coder encodeObject:_objectForm forKey:@"objectForm"];
    [coder encodeObject:_possessiveForm forKey:@"possessiveForm"];
    [coder encodeObject:_possessiveAdjectiveForm forKey:@"possessiveAdjectiveForm"];
    [coder encodeObject:_reflexiveForm forKey:@"reflexiveForm"];
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    if ((self = [super init])) {
        self.subjectForm = [coder decodeObjectOfClass:[NSString class] forKey:@"subjectForm"];
        self.objectForm = [coder decodeObjectOfClass:[NSString class] forKey:@"objectForm"];
        self.possessiveForm = [coder decodeObjectOfClass:[NSString class] forKey:@"possessiveForm"];
        self.possessiveAdjectiveForm = [coder decodeObjectOfClass:[NSString class] forKey:@"possessiveAdjectiveForm"];
        self.reflexiveForm = [coder decodeObjectOfClass:[NSString class] forKey:@"reflexiveForm"];
    }
    return self;
}

#define EQ(a, b) ((a) == (b) || [(a) isEqual:(b)])
- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSMorphologyCustomPronoun class]]) return NO;
    NSMorphologyCustomPronoun *o = other;
    return EQ(_subjectForm, o->_subjectForm) && EQ(_objectForm, o->_objectForm) && EQ(_possessiveForm, o->_possessiveForm)
        && EQ(_possessiveAdjectiveForm, o->_possessiveAdjectiveForm) && EQ(_reflexiveForm, o->_reflexiveForm);
}

- (NSUInteger)hash { return [_subjectForm hash] ^ [_objectForm hash]; }

@end

@interface NSInflectionRule ()
- (instancetype)initInternal;
@end

@implementation NSInflectionRule

+ (BOOL)supportsSecureCoding { return YES; }

+ (NSInflectionRule *)automaticRule
{
    static NSInflectionRule *rule;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ rule = [[NSInflectionRule alloc] initInternal]; });
    return rule;
}

- (instancetype)initInternal { return [super init]; }
- (id)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"NSInflectionRule is abstract: use +automaticRule"]; return nil; }
- (id)copyWithZone:(NSZone *)zone { return [self retain]; }
- (void)encodeWithCoder:(NSCoder *)coder {}
- (instancetype)initWithCoder:(NSCoder *)coder { return [self initInternal]; }
- (BOOL)isEqual:(id)other { return other == self || ([other class] == [self class] && [self class] == [NSInflectionRule class]); }
- (NSUInteger)hash { return 1; }

+ (BOOL)canInflectLanguage:(NSString *)language { return languageSupportsInflection(language); }

+ (BOOL)canInflectPreferredLocalization
{
    NSString *l = [[NSLocale preferredLanguages] firstObject];
    return l ? languageSupportsInflection(l) : NO;
}

@end

@implementation NSInflectionRuleExplicit {
    NSMorphology *_morphology;
}

+ (BOOL)supportsSecureCoding { return YES; }

- (instancetype)initWithMorphology:(NSMorphology *)morphology
{
    if (!morphology) { [self release]; [NSException raise:NSInvalidArgumentException format:@"*** -[NSInflectionRuleExplicit initWithMorphology:]: nil morphology"]; }
    if ((self = [super initInternal])) _morphology = [morphology copy];
    return self;
}

- (instancetype)initInternal { return [self initWithMorphology:[[[NSMorphology alloc] init] autorelease]]; }
- (void)dealloc { [_morphology release]; [super dealloc]; }
- (NSMorphology *)morphology { return _morphology; }
- (void)encodeWithCoder:(NSCoder *)coder { [coder encodeObject:_morphology forKey:@"NSMorphology"]; }

- (instancetype)initWithCoder:(NSCoder *)coder
{
    NSMorphology *m = [coder decodeObjectOfClass:[NSMorphology class] forKey:@"NSMorphology"];
    if (!m) { [self release]; return nil; }
    return [self initWithMorphology:m];
}

- (BOOL)isEqual:(id)other
{
    return other == self || ([other isKindOfClass:[NSInflectionRuleExplicit class]] && [_morphology isEqual:[(NSInflectionRuleExplicit *)other morphology]]);
}

- (NSUInteger)hash { return [_morphology hash]; }

@end

typedef NS_ENUM(NSInteger, TermKind) { TermKindNeutral, TermKindFeminine, TermKindMasculine, TermKindLocalized };

@implementation NSTermOfAddress {
    TermKind _kind;
    NSString *_languageIdentifier;
    NSArray *_pronouns;
}

+ (BOOL)supportsSecureCoding { return YES; }

- (instancetype)initWithKind:(TermKind)kind language:(NSString *)language pronouns:(NSArray *)pronouns
{
    if ((self = [super init])) {
        _kind = kind;
        _languageIdentifier = [language copy];
        _pronouns = [pronouns copy];
    }
    return self;
}

+ (instancetype)termOfKind:(TermKind)kind
{
    return [[[self alloc] initWithKind:kind language:nil pronouns:nil] autorelease];
}

+ (instancetype)neutral { return [self termOfKind:TermKindNeutral]; }
+ (instancetype)feminine { return [self termOfKind:TermKindFeminine]; }
+ (instancetype)masculine { return [self termOfKind:TermKindMasculine]; }
+ (instancetype)currentUser { return [self termOfKind:TermKindNeutral]; }

+ (instancetype)localizedForLanguageIdentifier:(NSString *)language withPronouns:(NSArray *)pronouns
{
    if (!language || !pronouns) [NSException raise:NSInvalidArgumentException format:@"*** +[NSTermOfAddress localizedForLanguageIdentifier:withPronouns:]: nil argument"];
    return [[[self alloc] initWithKind:TermKindLocalized language:language pronouns:pronouns] autorelease];
}

+ (instancetype)new { [NSException raise:NSInvalidArgumentException format:@"+[NSTermOfAddress new] is unavailable"]; return nil; }
- (instancetype)init { [self release]; [NSException raise:NSInvalidArgumentException format:@"-[NSTermOfAddress init] is unavailable"]; return nil; }
- (void)dealloc { [_languageIdentifier release]; [_pronouns release]; [super dealloc]; }
- (NSString *)languageIdentifier { return _languageIdentifier; }
- (NSArray *)pronouns { return _pronouns; }
- (id)copyWithZone:(NSZone *)zone { return [self retain]; }

- (void)encodeWithCoder:(NSCoder *)coder
{
    [coder encodeInteger:_kind forKey:@"NSTermKind"];
    [coder encodeObject:_languageIdentifier forKey:@"NSLanguageIdentifier"];
    [coder encodeObject:_pronouns forKey:@"NSPronouns"];
}

- (instancetype)initWithCoder:(NSCoder *)coder
{
    TermKind kind = (TermKind)[coder decodeIntegerForKey:@"NSTermKind"];
    NSString *lang = [coder decodeObjectOfClass:[NSString class] forKey:@"NSLanguageIdentifier"];
    NSArray *p = [coder decodeObjectOfClasses:[NSSet setWithObjects:[NSArray class], [NSMorphologyPronoun class], nil] forKey:@"NSPronouns"];
    if (kind < TermKindNeutral || kind > TermKindLocalized || (kind == TermKindLocalized && (!lang || !p))) { [self release]; return nil; }
    return [self initWithKind:kind language:lang pronouns:p];
}

- (BOOL)isEqual:(id)other
{
    if (other == self) return YES;
    if (![other isKindOfClass:[NSTermOfAddress class]]) return NO;
    NSTermOfAddress *o = other;
    return _kind == o->_kind && EQ(_languageIdentifier, o->_languageIdentifier) && EQ(_pronouns, o->_pronouns);
}

- (NSUInteger)hash { return (NSUInteger)_kind ^ [_languageIdentifier hash]; }

@end
