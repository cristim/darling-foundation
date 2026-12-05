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

// NSXPCConnection and NSXPCListener -activate, and NSXPCConnection -scheduleSendBarrierBlock:, from the public header
// documentation. -setCodeSigningRequirement: and -setConnectionCodeSigningRequirement: are not implemented: they
// restrict who may connect, and there is no code signature check behind this Foundation to enforce them, so accepting
// them silently would give a false assurance.

#import <Foundation/Foundation.h>
#import <Foundation/NSXPCConnection.h>
#import <objc/runtime.h>

extern void xpc_connection_send_barrier(xpc_connection_t connection, dispatch_block_t barrier);

static char DarlingXPCActivatedKey;

// Documented: a connection or listener starts inactive, -activate starts it, and activating an active one has no
// effect. -resume on an inactive, otherwise not suspended object has the same effect as -activate, so the first
// activation is a -resume.
static BOOL DarlingActivateOnce(id object)
{
    @synchronized(object)
    {
        if (objc_getAssociatedObject(object, &DarlingXPCActivatedKey))
            return NO;
        objc_setAssociatedObject(object, &DarlingXPCActivatedKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return YES;
    }
}

@implementation NSXPCConnection (NSXPCConnectionActivation)

- (void)activate
{
    if (DarlingActivateOnce(self))
        [self resume];
}

// Documented: the block runs once the messages sent before the call have been sent. QUIRK: that is what
// xpc_connection_send_barrier does; the documentation does not say on which queue the block runs (it runs on the
// connection's queue here). Evidence tier: documentation for the ordering, inference for the queue.
// Test: tests/nsxpc-activation.m
- (void)scheduleSendBarrierBlock:(void (^)(void))block
{
    xpc_connection_send_barrier(_xpcConnection, block);
}

@end

@implementation NSXPCListener (NSXPCListenerActivation)

- (void)activate
{
    if (DarlingActivateOnce(self))
        [self resume];
}

@end
