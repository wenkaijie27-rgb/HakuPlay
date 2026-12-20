#pragma once
#include <CoreGraphics/CGGeometry.h>
#include <math.h>
#include <stdbool.h>

// AppKit window frame and point in screen points (including the title bar).
// A button here may start system resizing. The band is only a reason to
// defer the down event, never evidence that a resize actually took place.
static inline bool HakuMayStartResize(CGPoint point, CGRect frame) {
    if (CGRectIsEmpty(frame)) return false;
    const CGFloat margin = 4;
    return CGRectContainsPoint(CGRectInset(frame, -margin, -margin), point) &&
           !CGRectContainsPoint(CGRectInset(frame, margin, margin), point);
}

// AppKit sends a frame including the title bar. Use the changed edge of the
// client area, so a drag from the top or bottom also adjusts the width.
static inline CGSize HakuAspectSize(CGSize native, CGSize current, CGSize proposed) {
    if (native.width <= 0 || native.height <= 0) return proposed;
    CGFloat dx = fabs(proposed.width - current.width) / native.width;
    CGFloat dy = fabs(proposed.height - current.height) / native.height;
    CGFloat scale = dx >= dy ? proposed.width / native.width : proposed.height / native.height;
    scale = fmax(scale, fmax(160.0 / native.width, 120.0 / native.height));
    return CGSizeMake(round(native.width * scale), round(native.height * scale));
}

// Both input and output use a top-left origin. The virtual Wine client stays
// anchored to that corner even when the visible game is centered in fullscreen.
static inline CGRect HakuFitRect(CGSize native, CGRect bounds) {
    if (native.width <= 0 || native.height <= 0 || CGRectIsEmpty(bounds)) return CGRectZero;
    CGFloat scale = fmin(bounds.size.width / native.width, bounds.size.height / native.height);
    CGSize size = CGSizeMake(native.width * scale, native.height * scale);
    return CGRectMake(CGRectGetMidX(bounds) - size.width / 2, CGRectGetMidY(bounds) - size.height / 2,
                      size.width, size.height);
}

static inline bool HakuMapClientPoint(CGPoint point, CGRect bounds, CGSize native, CGPoint *out) {
    CGRect fit = HakuFitRect(native, bounds);
    if (CGRectIsEmpty(fit) || !CGRectContainsPoint(fit, point)) return false;
    out->x = bounds.origin.x + (point.x - fit.origin.x) * native.width / fit.size.width;
    out->y = bounds.origin.y + (point.y - fit.origin.y) * native.height / fit.size.height;
    return true;
}
