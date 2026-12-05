/*
 This file is part of Darling.

 Copyright (C) 2025 Darling Developers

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

#import <Foundation/NSScriptStandardSuiteCommands.h>
#import <Foundation/NSMethodSignature.h>
#import <Foundation/NSInvocation.h>

@implementation NSCreateCommand

- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector
{
    return [NSMethodSignature signatureWithObjCTypes: "v@:"];
}

- (void)forwardInvocation:(NSInvocation *)anInvocation
{
    NSLog(@"Stub called: %@ in %@", NSStringFromSelector([anInvocation selector]), [self class]);
}

@end

// The remaining standard suite commands. Scriptable applications subclass them, so the
// classes have to exist; like NSCreateCommand, unimplemented methods only log.

@implementation NSCloneCommand

- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector
{
    return [NSMethodSignature signatureWithObjCTypes: "v@:"];
}

- (void)forwardInvocation:(NSInvocation *)anInvocation
{
    NSLog(@"Stub called: %@ in %@", NSStringFromSelector([anInvocation selector]), [self class]);
}

@end

@implementation NSDeleteCommand

- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector
{
    return [NSMethodSignature signatureWithObjCTypes: "v@:"];
}

- (void)forwardInvocation:(NSInvocation *)anInvocation
{
    NSLog(@"Stub called: %@ in %@", NSStringFromSelector([anInvocation selector]), [self class]);
}

@end

@implementation NSMoveCommand

- (NSMethodSignature *)methodSignatureForSelector:(SEL)aSelector
{
    return [NSMethodSignature signatureWithObjCTypes: "v@:"];
}

- (void)forwardInvocation:(NSInvocation *)anInvocation
{
    NSLog(@"Stub called: %@ in %@", NSStringFromSelector([anInvocation selector]), [self class]);
}

@end

// NSCloseCommand, NSQuitCommand and NSSetCommand.
// QUIRK: the script command execution machinery (evaluatedArguments, specifier evaluation) is not part of
// this Foundation yet, so these classes read what a subclass or a later NSScriptCommand implementation
// provides: -evaluatedArguments for the "SaveOptions" argument (four-character codes 'yes ', 'no  ',
// 'ask ' or NSSaveOptions values) and -childSpecifier / -containerSpecifier to split a specifier chain.
// Evidence tier: inference from the header. Test: nsscript-standard-suite-commands.m.

#import <Foundation/NSDictionary.h>
#import <Foundation/NSValue.h>
#import <Foundation/NSString.h>

@interface NSScriptCommand (DarlingStandardSuiteHelpers)
- (NSDictionary *)evaluatedArguments;
- (void)setReceiversSpecifier:(NSScriptObjectSpecifier *)receiversRef;
@end

@interface NSObject (DarlingSpecifierChain)
- (id)childSpecifier;
- (void)setChildSpecifier:(id)child;
@end

static NSSaveOptions saveOptionsOfCommand(NSScriptCommand *command)
{
    NSDictionary *args = [command respondsToSelector:@selector(evaluatedArguments)] ? [command evaluatedArguments] : nil;
    id value = [args isKindOfClass:[NSDictionary class]] ? args[@"SaveOptions"] : nil;
    if ([value isKindOfClass:[NSNumber class]]) {
        unsigned int code = (unsigned int)[value unsignedLongValue];
        if (code == 'yes ') return NSSaveOptionsYes;
        if (code == 'no  ') return NSSaveOptionsNo;
        if (code == 'ask ') return NSSaveOptionsAsk;
        if (code <= NSSaveOptionsAsk) return (NSSaveOptions)code;
    } else if ([value isKindOfClass:[NSString class]]) {
        if ([value isEqualToString:@"yes "] || [value isEqualToString:@"yes"]) return NSSaveOptionsYes;
        if ([value isEqualToString:@"no  "] || [value isEqualToString:@"no"]) return NSSaveOptionsNo;
    }
    return NSSaveOptionsAsk;
}

@implementation NSCloseCommand
- (NSSaveOptions)saveOptions { return saveOptionsOfCommand(self); }
@end

@implementation NSQuitCommand
- (NSSaveOptions)saveOptions { return saveOptionsOfCommand(self); }
@end

@implementation NSSetCommand {
    NSScriptObjectSpecifier *_keySpecifier;
}

- (void)dealloc
{
    [_keySpecifier release];
    [super dealloc];
}

- (NSScriptObjectSpecifier *)keySpecifier { return _keySpecifier; }

- (void)setReceiversSpecifier:(NSScriptObjectSpecifier *)receiversRef
{
    // Walk to the inner-most child of the chain; it becomes the key specifier and is detached from the chain.
    [_keySpecifier release]; _keySpecifier = nil;
    id outer = receiversRef, parent = nil, node = receiversRef;
    while ([node respondsToSelector:@selector(childSpecifier)] && [node childSpecifier]) { parent = node; node = [node childSpecifier]; }
    if (parent) {
        _keySpecifier = [node retain];
        if ([parent respondsToSelector:@selector(setChildSpecifier:)]) [parent setChildSpecifier:nil];
    }
    if ([NSScriptCommand instancesRespondToSelector:@selector(setReceiversSpecifier:)] && [[self superclass] instancesRespondToSelector:@selector(setReceiversSpecifier:)]) {
        [super setReceiversSpecifier:outer];
    }
}

@end
