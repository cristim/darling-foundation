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

#import <Foundation/NSScriptCommand.h>

@class NSScriptObjectSpecifier;

typedef NS_ENUM(NSUInteger, NSSaveOptions) {
    NSSaveOptionsYes = 0,
    NSSaveOptionsNo,
    NSSaveOptionsAsk
};

@interface NSCreateCommand : NSScriptCommand

@end

@interface NSCloneCommand : NSScriptCommand

@end

@interface NSDeleteCommand : NSScriptCommand

@end

@interface NSMoveCommand : NSScriptCommand

@end

@interface NSCloseCommand : NSScriptCommand

// The "SaveOptions" argument as a constant; NSSaveOptionsAsk when the argument is absent.
@property (readonly) NSSaveOptions saveOptions;

@end

@interface NSQuitCommand : NSScriptCommand

// The "SaveOptions" argument as a constant; NSSaveOptionsAsk when the argument is absent.
@property (readonly) NSSaveOptions saveOptions;

@end

@interface NSSetCommand : NSScriptCommand

// Splits off the inner-most child specifier: the rest is the receivers specifier and the child is the key specifier.
- (void)setReceiversSpecifier:(NSScriptObjectSpecifier *)receiversRef;
@property (readonly, retain) NSScriptObjectSpecifier *keySpecifier;

@end
