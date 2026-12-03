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

// NSIntegralRectWithOptions: rounds each edge of a rectangle as the NSAlignmentOptions say.
// Edges without an option are left alone. Width and height options apply only when exactly one of the
// two edges of that axis is specified; the rounded size is then measured from the specified edge.
// NSAlignRectFlipped makes ties of the nearest rounding go the way a flipped (top-left origin) rectangle
// looks consistent: on the Y axis they round down instead of up.
// Evidence tier: documentation of NSAlignmentOptions in the public header. Test: nsintegralrectwithoptions.m.

#import <Foundation/NSGeometry.h>
#include <math.h>

typedef enum { RoundInward, RoundOutward, RoundNearest } RoundKind;

static CGFloat roundNearest(CGFloat v, BOOL flippedTie)
{
    return flippedTie ? ceil(v - 0.5) : floor(v + 0.5);
}

static CGFloat roundMin(CGFloat v, RoundKind k, BOOL tie)
{
    return k == RoundInward ? ceil(v) : k == RoundOutward ? floor(v) : roundNearest(v, tie);
}

static CGFloat roundMax(CGFloat v, RoundKind k, BOOL tie)
{
    return k == RoundInward ? floor(v) : k == RoundOutward ? ceil(v) : roundNearest(v, tie);
}

static CGFloat roundSize(CGFloat v, RoundKind k, BOOL tie)
{
    return roundMax(v, k, tie);
}

// Finds the option of an edge: sets *kind and returns YES when one of the three options is set.
static BOOL edgeKind(NSAlignmentOptions opts, NSAlignmentOptions inward, NSAlignmentOptions outward, NSAlignmentOptions nearest, RoundKind *kind)
{
    if (opts & inward) { *kind = RoundInward; return YES; }
    if (opts & outward) { *kind = RoundOutward; return YES; }
    if (opts & nearest) { *kind = RoundNearest; return YES; }
    return NO;
}

NSRect NSIntegralRectWithOptions(NSRect aRect, NSAlignmentOptions opts)
{
    BOOL flipped = (opts & NSAlignRectFlipped) != 0;
    CGFloat minX = aRect.origin.x, maxX = aRect.origin.x + aRect.size.width;
    CGFloat minY = aRect.origin.y, maxY = aRect.origin.y + aRect.size.height;
    RoundKind k;

    BOOL hasMinX = edgeKind(opts, NSAlignMinXInward, NSAlignMinXOutward, NSAlignMinXNearest, &k);
    if (hasMinX) minX = roundMin(minX, k, NO);
    BOOL hasMaxX = edgeKind(opts, NSAlignMaxXInward, NSAlignMaxXOutward, NSAlignMaxXNearest, &k);
    if (hasMaxX) maxX = roundMax(maxX, k, NO);
    BOOL hasMinY = edgeKind(opts, NSAlignMinYInward, NSAlignMinYOutward, NSAlignMinYNearest, &k);
    if (hasMinY) minY = roundMin(minY, k, flipped);
    BOOL hasMaxY = edgeKind(opts, NSAlignMaxYInward, NSAlignMaxYOutward, NSAlignMaxYNearest, &k);
    if (hasMaxY) maxY = roundMax(maxY, k, flipped);

    if (edgeKind(opts, NSAlignWidthInward, NSAlignWidthOutward, NSAlignWidthNearest, &k) && hasMinX != hasMaxX) {
        CGFloat w = roundSize(aRect.size.width, k, NO);
        if (hasMinX) maxX = minX + w; else minX = maxX - w;
    } else if (edgeKind(opts, NSAlignWidthInward, NSAlignWidthOutward, NSAlignWidthNearest, &k) && !hasMinX && !hasMaxX) {
        maxX = minX + roundSize(aRect.size.width, k, NO);
    }
    if (edgeKind(opts, NSAlignHeightInward, NSAlignHeightOutward, NSAlignHeightNearest, &k) && hasMinY != hasMaxY) {
        CGFloat h = roundSize(aRect.size.height, k, flipped);
        if (hasMinY) maxY = minY + h; else minY = maxY - h;
    } else if (edgeKind(opts, NSAlignHeightInward, NSAlignHeightOutward, NSAlignHeightNearest, &k) && !hasMinY && !hasMaxY) {
        maxY = minY + roundSize(aRect.size.height, k, flipped);
    }

    // An axis without any option keeps its original numbers exactly.
    NSRect r = aRect;
    if (hasMinX || hasMaxX || (opts & (NSAlignWidthInward | NSAlignWidthOutward | NSAlignWidthNearest))) {
        r.origin.x = minX;
        r.size.width = maxX > minX ? maxX - minX : 0;
    }
    if (hasMinY || hasMaxY || (opts & (NSAlignHeightInward | NSAlignHeightOutward | NSAlignHeightNearest))) {
        r.origin.y = minY;
        r.size.height = maxY > minY ? maxY - minY : 0;
    }
    return r;
}
