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

// NSMessagePortNameServer.
// QUIRK: NSMessagePort has no transport in this Foundation (the class is empty), so ports registered here
// are visible only inside the registering process; lookups of names registered by other processes find
// nothing. portForName:host: requires an empty host, like the message port name server it models.
// Evidence tier: inference. Test: nsmessageportnameserver.m.

#import <Foundation/NSPortNameServer.h>
#import <Foundation/NSPort.h>
#import <Foundation/NSDictionary.h>
#import <Foundation/NSLock.h>
#import <Foundation/NSString.h>
#import <dispatch/dispatch.h>

@implementation NSMessagePortNameServer {
    NSMutableDictionary *_ports;
    NSLock *_lock;
}

+ (id)sharedInstance
{
    static NSMessagePortNameServer *server;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ server = [[NSMessagePortNameServer alloc] init]; });
    return server;
}

- (instancetype)init
{
    if ((self = [super init])) {
        _ports = [[NSMutableDictionary alloc] init];
        _lock = [[NSLock alloc] init];
    }
    return self;
}

- (void)dealloc
{
    [_ports release];
    [_lock release];
    [super dealloc];
}

- (NSPort *)portForName:(NSString *)name
{
    if (!name) return nil;
    [_lock lock];
    NSPort *p = [[_ports[name] retain] autorelease];
    [_lock unlock];
    return p;
}

- (NSPort *)portForName:(NSString *)name host:(NSString *)host
{
    if ([host length]) return nil;
    return [self portForName:name];
}

- (BOOL)registerPort:(NSPort *)port name:(NSString *)name
{
    if (!port || !name) return NO;
    BOOL ok = NO;
    [_lock lock];
    if (!_ports[name]) { _ports[name] = port; ok = YES; }
    [_lock unlock];
    return ok;
}

- (BOOL)removePortForName:(NSString *)name
{
    if (!name) return NO;
    BOOL ok;
    [_lock lock];
    ok = _ports[name] != nil;
    [_ports removeObjectForKey:name];
    [_lock unlock];
    return ok;
}

@end
