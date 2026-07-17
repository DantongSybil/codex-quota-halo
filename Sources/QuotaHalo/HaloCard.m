#import "HaloCard.h"

static NSString * const HaloEnabledKey = @"QuotaHaloEnabled";
static NSString * const HaloCollapsedKey = @"QuotaHaloCollapsed";
static NSString * const HaloExpandedXKey = @"QuotaHaloOriginX";
static NSString * const HaloExpandedYKey = @"QuotaHaloOriginY";
static NSString * const HaloCollapsedXKey = @"QuotaHaloCollapsedX";
static NSString * const HaloCollapsedYKey = @"QuotaHaloCollapsedY";
static NSString * const HaloWidthKey = @"QuotaHaloWidth";
static NSString * const HaloHeightKey = @"QuotaHaloHeight";
static NSString * const HaloOrbQuotaPreferenceKey = @"QuotaHaloOrbQuotaPreference";
static const CGFloat HaloMinWidth = 280;
static const CGFloat HaloMinHeight = 88;
static const CGFloat HaloMaxWidth = 620;
static const CGFloat HaloMaxHeight = 220;
static const CGFloat HaloSurfaceInset = 9;
static const CGFloat HaloOrbVisibleSize = 52;
static const CGFloat HaloOrbPanelSize = 70;

typedef NS_ENUM(NSInteger, HaloOrbQuotaPreference) {
    HaloOrbQuotaPreferenceWeekly,
    HaloOrbQuotaPreferenceFiveHour,
};

static CGFloat Clamp(CGFloat value, CGFloat minimum, CGFloat maximum) {
    return MAX(minimum, MIN(maximum, value));
}

@protocol HaloFloatingSurfaceDelegate <NSObject>
- (void)surfaceRequestedToggle;
- (void)surfaceRequestedMoveFromFrame:(NSRect)frame delta:(NSPoint)delta;
- (void)surfaceRequestedResizeFromFrame:(NSRect)frame delta:(NSPoint)delta;
@end

@interface GradientQuotaBar : NSView
@property CGFloat progress;
@property(strong) NSColor *startColor;
@property(strong) NSColor *endColor;
- (void)setProgress:(CGFloat)progress start:(NSColor *)start end:(NSColor *)end;
@end

@implementation GradientQuotaBar

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (self) {
        _startColor = NSColor.systemBlueColor;
        _endColor = NSColor.systemBlueColor;
        self.wantsLayer = YES;
    }
    return self;
}

- (void)setProgress:(CGFloat)progress start:(NSColor *)start end:(NSColor *)end {
    self.progress = Clamp(progress, 0, 1);
    self.startColor = start;
    self.endColor = end;
    self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSRect trackRect = NSInsetRect(self.bounds, 0.5, 0.5);
    CGFloat radius = NSHeight(trackRect) / 2.0;
    NSBezierPath *track = [NSBezierPath bezierPathWithRoundedRect:trackRect xRadius:radius yRadius:radius];
    [track addClip];
    NSGradient *trackGradient = [[NSGradient alloc] initWithColors:@[
        [self.startColor colorWithAlphaComponent:0.11],
        [self.endColor colorWithAlphaComponent:0.13]
    ]];
    [trackGradient drawInRect:trackRect angle:0];
    if (self.progress <= 0) return;

    NSRect fillRect = trackRect;
    fillRect.size.width = MAX(NSHeight(trackRect), NSWidth(trackRect) * self.progress);
    NSBezierPath *fill = [NSBezierPath bezierPathWithRoundedRect:fillRect xRadius:radius yRadius:radius];
    [NSGraphicsContext saveGraphicsState];
    NSShadow *glow = [[NSShadow alloc] init];
    glow.shadowColor = [self.endColor colorWithAlphaComponent:0.22];
    glow.shadowBlurRadius = 4;
    glow.shadowOffset = NSZeroSize;
    [glow set];
    [fill addClip];
    NSGradient *gradient = [[NSGradient alloc] initWithStartingColor:self.startColor endingColor:self.endColor];
    [gradient drawInRect:fillRect angle:0];
    [NSGraphicsContext restoreGraphicsState];
}
@end

@interface HaloGlassOverlayView : NSView
@end

@implementation HaloGlassOverlayView
- (BOOL)isOpaque { return NO; }
- (NSView *)hitTest:(NSPoint)point { return nil; }
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    CGFloat radius = NSHeight(self.bounds) / 2.0;
    NSRect outerRect = NSInsetRect(self.bounds, 0.75, 0.75);
    NSBezierPath *outer = [NSBezierPath bezierPathWithRoundedRect:outerRect xRadius:radius yRadius:radius];

    [NSGraphicsContext saveGraphicsState];
    [outer addClip];
    NSGradient *horizontalTint = [[NSGradient alloc] initWithColorsAndLocations:
        [NSColor colorWithSRGBRed:0.30 green:0.63 blue:1 alpha:0.075], 0.0,
        [NSColor colorWithWhite:1 alpha:0.018], 0.48,
        [NSColor colorWithSRGBRed:0.64 green:0.42 blue:1 alpha:0.085], 1.0,
        nil];
    [horizontalTint drawInRect:self.bounds angle:0];

    NSGradient *verticalSheen = [[NSGradient alloc] initWithStartingColor:[NSColor colorWithWhite:1 alpha:0.015]
                                                              endingColor:[NSColor colorWithWhite:1 alpha:0.22]];
    [verticalSheen drawInRect:self.bounds angle:90];

    NSRect bottomGlowRect = NSMakeRect(14, 1.0, MAX(1, NSWidth(self.bounds) - 28), 2.2);
    NSBezierPath *bottomGlow = [NSBezierPath bezierPathWithRoundedRect:bottomGlowRect xRadius:1.1 yRadius:1.1];
    [bottomGlow addClip];
    NSGradient *edgeGlow = [[NSGradient alloc] initWithStartingColor:[NSColor colorWithSRGBRed:0.28 green:0.67 blue:1 alpha:0.28]
                                                          endingColor:[NSColor colorWithSRGBRed:0.68 green:0.43 blue:1 alpha:0.28]];
    [edgeGlow drawInRect:bottomGlowRect angle:0];
    [NSGraphicsContext restoreGraphicsState];

    [[NSColor colorWithWhite:1 alpha:0.72] setStroke];
    outer.lineWidth = 1.0;
    [outer stroke];
    NSRect innerRect = NSInsetRect(self.bounds, 2.2, 2.2);
    NSBezierPath *inner = [NSBezierPath bezierPathWithRoundedRect:innerRect
                                                         xRadius:MAX(0, radius - 2.2)
                                                         yRadius:MAX(0, radius - 2.2)];
    [[NSColor colorWithWhite:1 alpha:0.25] setStroke];
    inner.lineWidth = 0.7;
    [inner stroke];
}
@end

@interface HaloSurfaceContainerView : NSView
@property(strong) NSView *surfaceView;
@property BOOL circular;
- (instancetype)initWithFrame:(NSRect)frame surfaceView:(NSView *)surfaceView circular:(BOOL)circular;
@end

@implementation HaloSurfaceContainerView
- (instancetype)initWithFrame:(NSRect)frame surfaceView:(NSView *)surfaceView circular:(BOOL)circular {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.wantsLayer = YES;
    self.surfaceView = surfaceView;
    self.circular = circular;
    [self addSubview:surfaceView];
    self.layer.shadowColor = [NSColor colorWithSRGBRed:0.31 green:0.39 blue:0.64 alpha:1].CGColor;
    self.layer.shadowOpacity = circular ? 0.18 : 0.20;
    self.layer.shadowRadius = circular ? 6 : 7;
    self.layer.shadowOffset = NSMakeSize(0, -2);
    return self;
}
- (BOOL)isOpaque { return NO; }
- (void)layout {
    [super layout];
    NSRect surfaceFrame = NSInsetRect(self.bounds, HaloSurfaceInset, HaloSurfaceInset);
    self.surfaceView.frame = surfaceFrame;
    CGFloat radius = self.circular ? NSWidth(surfaceFrame) / 2.0 : NSHeight(surfaceFrame) / 2.0;
    self.layer.shadowPath = [NSBezierPath bezierPathWithRoundedRect:surfaceFrame xRadius:radius yRadius:radius].CGPath;
}
- (NSView *)hitTest:(NSPoint)point {
    NSPoint surfacePoint = [self.surfaceView convertPoint:point fromView:self];
    if (!NSPointInRect(surfacePoint, self.surfaceView.bounds)) return nil;
    return [self.surfaceView hitTest:surfacePoint];
}
@end

@interface HaloResizeGripView : NSView
@end

@implementation HaloResizeGripView
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    [[NSColor colorWithWhite:0.34 alpha:0.34] setStroke];
    for (NSInteger index = 0; index < 3; index++) {
        NSBezierPath *line = [NSBezierPath bezierPath];
        line.lineWidth = 1.2;
        CGFloat offset = index * 5;
        [line moveToPoint:NSMakePoint(4 + offset, 20)];
        [line lineToPoint:NSMakePoint(16 + offset, 8)];
        [line stroke];
    }
}
@end

@interface HaloOrbRingsView : NSView
@property BOOL hasFiveHour;
@property BOOL hasWeekly;
@property NSInteger fiveHourRemaining;
@property NSInteger weeklyRemaining;
@property HaloOrbQuotaPreference quotaPreference;
- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining;
@end

@implementation HaloOrbRingsView
- (BOOL)isOpaque { return NO; }
- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining {
    self.hasFiveHour = hasFiveHour;
    self.hasWeekly = hasWeekly;
    self.fiveHourRemaining = fiveHourRemaining;
    self.weeklyRemaining = weeklyRemaining;
    self.needsDisplay = YES;
}
- (void)drawArcWithCenter:(NSPoint)center radius:(CGFloat)radius progress:(CGFloat)progress color:(NSColor *)color lineWidth:(CGFloat)lineWidth {
    NSBezierPath *track = [NSBezierPath bezierPath];
    [track appendBezierPathWithArcWithCenter:center radius:radius startAngle:90 endAngle:-270 clockwise:YES];
    track.lineWidth = lineWidth;
    track.lineCapStyle = NSLineCapStyleRound;
    [[NSColor colorWithWhite:0.46 alpha:0.17] setStroke];
    [track stroke];
    if (progress <= 0) return;
    NSBezierPath *arc = [NSBezierPath bezierPath];
    [arc appendBezierPathWithArcWithCenter:center radius:radius startAngle:90 endAngle:90 - 360 * Clamp(progress, 0, 1) clockwise:YES];
    arc.lineWidth = lineWidth;
    arc.lineCapStyle = NSLineCapStyleRound;
    [color setStroke];
    [arc stroke];
}
- (void)drawRect:(NSRect)dirtyRect {
    [super drawRect:dirtyRect];
    NSPoint center = NSMakePoint(NSMidX(self.bounds), NSMidY(self.bounds));
    NSColor *blue = [NSColor colorWithSRGBRed:0.30 green:0.63 blue:1 alpha:1];
    NSColor *purple = [NSColor colorWithSRGBRed:0.62 green:0.43 blue:0.96 alpha:1];
    if (self.hasFiveHour && self.hasWeekly) {
        [self drawArcWithCenter:center radius:18 progress:self.fiveHourRemaining / 100.0 color:blue lineWidth:5];
        [self drawArcWithCenter:center radius:10.5 progress:self.weeklyRemaining / 100.0 color:purple lineWidth:4.5];
    } else if (self.hasWeekly) {
        [self drawArcWithCenter:center radius:16 progress:self.weeklyRemaining / 100.0 color:purple lineWidth:5.5];
    } else if (self.hasFiveHour) {
        [self drawArcWithCenter:center radius:16 progress:self.fiveHourRemaining / 100.0 color:blue lineWidth:5.5];
    }

    BOOL hasDisplayedValue = self.hasFiveHour || self.hasWeekly;
    BOOL displayWeekly = self.hasWeekly &&
        (self.quotaPreference == HaloOrbQuotaPreferenceWeekly || !self.hasFiveHour);
    NSInteger displayedRemaining = displayWeekly ? self.weeklyRemaining : self.fiveHourRemaining;
    NSColor *textColor = hasDisplayedValue ? (displayWeekly ? purple : blue) : NSColor.secondaryLabelColor;
    NSString *value = hasDisplayedValue ? [NSString stringWithFormat:@"%ld", displayedRemaining] : @"--";
    CGFloat fontSize = (self.hasFiveHour && self.hasWeekly) ? 8.5 : 10.5;
    NSDictionary *attributes = @{
        NSFontAttributeName: [NSFont monospacedDigitSystemFontOfSize:fontSize weight:NSFontWeightSemibold],
        NSForegroundColorAttributeName: textColor
    };
    NSSize valueSize = [value sizeWithAttributes:attributes];
    [value drawAtPoint:NSMakePoint(center.x - valueSize.width / 2.0,
                                   center.y - valueSize.height / 2.0)
         withAttributes:attributes];
}
@end

@interface HaloCapsuleView : NSVisualEffectView
@property(weak) id<HaloFloatingSurfaceDelegate> interactionDelegate;
@property(strong) NSTextField *primaryName;
@property(strong) NSTextField *secondaryName;
@property(strong) NSTextField *primaryPercent;
@property(strong) NSTextField *secondaryPercent;
@property(strong) NSTextField *primaryDeadline;
@property(strong) NSTextField *secondaryDeadline;
@property(strong) GradientQuotaBar *primaryBar;
@property(strong) GradientQuotaBar *secondaryBar;
@property(strong) NSView *divider;
@property(strong) HaloResizeGripView *gripView;
@property(strong) HaloGlassOverlayView *glassOverlay;
@property BOOL hasFiveHour;
@property BOOL hasWeekly;
@property NSPoint mouseDownScreenPoint;
@property NSRect mouseDownWindowFrame;
@property BOOL resizing;
@property BOOL moved;
- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
         fiveHourDeadline:(NSString *)fiveHourDeadline
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining
           weeklyDeadline:(NSString *)weeklyDeadline;
- (void)showUnavailable;
@end

@implementation HaloCapsuleView

- (NSTextField *)label:(NSString *)text alignment:(NSTextAlignment)alignment {
    NSTextField *label = [NSTextField labelWithString:text];
    label.alignment = alignment;
    label.lineBreakMode = NSLineBreakByClipping;
    label.maximumNumberOfLines = 1;
    return label;
}

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (!self) return nil;
    self.material = NSVisualEffectMaterialUnderWindowBackground;
    self.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    self.state = NSVisualEffectStateActive;
    self.wantsLayer = YES;
    self.layer.cornerRadius = NSHeight(frameRect) / 2.0;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 0;

    self.glassOverlay = [[HaloGlassOverlayView alloc] initWithFrame:self.bounds];
    self.glassOverlay.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self addSubview:self.glassOverlay];

    self.primaryName = [self label:@"5 小时" alignment:NSTextAlignmentLeft];
    self.secondaryName = [self label:@"本周" alignment:NSTextAlignmentLeft];
    self.primaryPercent = [self label:@"--%" alignment:NSTextAlignmentLeft];
    self.secondaryPercent = [self label:@"--%" alignment:NSTextAlignmentLeft];
    self.primaryDeadline = [self label:@"等待数据" alignment:NSTextAlignmentRight];
    self.secondaryDeadline = [self label:@"等待数据" alignment:NSTextAlignmentRight];
    self.primaryBar = [[GradientQuotaBar alloc] initWithFrame:NSZeroRect];
    self.secondaryBar = [[GradientQuotaBar alloc] initWithFrame:NSZeroRect];
    self.divider = [[NSView alloc] initWithFrame:NSZeroRect];
    self.divider.wantsLayer = YES;
    self.divider.layer.backgroundColor = [NSColor colorWithWhite:1 alpha:0.48].CGColor;
    self.gripView = [[HaloResizeGripView alloc] initWithFrame:NSMakeRect(0, 0, 34, 30)];
    self.hasFiveHour = YES;
    self.hasWeekly = YES;

    for (NSView *view in @[self.primaryName, self.secondaryName, self.primaryPercent, self.secondaryPercent,
                           self.primaryDeadline, self.secondaryDeadline, self.primaryBar, self.secondaryBar,
                           self.divider, self.gripView]) {
        [self addSubview:view];
    }
    return self;
}

- (NSView *)hitTest:(NSPoint)point { return NSPointInRect(point, self.bounds) ? self : nil; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (NSMenu *)menuForEvent:(NSEvent *)event { return self.menu; }
- (void)rightMouseDown:(NSEvent *)event { [NSMenu popUpContextMenu:self.menu withEvent:event forView:self]; }

- (void)layout {
    [super layout];
    CGFloat width = NSWidth(self.bounds);
    CGFloat height = NSHeight(self.bounds);
    CGFloat columnWidth = width / 2.0;
    CGFloat padding = Clamp(width * 0.048, 13, 30);
    CGFloat labelSize = Clamp(height * 0.10, 9.5, 15);
    CGFloat percentSize = Clamp(height * 0.29, 22, 50);
    CGFloat deadlineSize = Clamp(height * 0.092, 8.5, 14);
    CGFloat labelY = height - Clamp(height * 0.34, 28, 54);
    CGFloat percentY = Clamp(height * 0.30, 22, 57);
    CGFloat barY = Clamp(height * 0.115, 8, 21);
    CGFloat barHeight = Clamp(height * 0.045, 4, 8);
    BOOL dual = self.hasFiveHour && self.hasWeekly;

    self.layer.cornerRadius = height / 2.0;
    self.primaryName.font = [NSFont systemFontOfSize:labelSize weight:NSFontWeightMedium];
    self.secondaryName.font = [NSFont systemFontOfSize:labelSize weight:NSFontWeightMedium];
    self.primaryName.textColor = [NSColor colorWithSRGBRed:0.28 green:0.56 blue:0.98 alpha:1];
    self.secondaryName.textColor = [NSColor colorWithSRGBRed:0.55 green:0.38 blue:0.92 alpha:1];
    self.primaryPercent.font = [NSFont monospacedDigitSystemFontOfSize:percentSize weight:NSFontWeightSemibold];
    self.secondaryPercent.font = [NSFont monospacedDigitSystemFontOfSize:percentSize weight:NSFontWeightSemibold];
    self.primaryPercent.textColor = [NSColor colorWithSRGBRed:0.24 green:0.52 blue:0.94 alpha:1];
    self.secondaryPercent.textColor = [NSColor colorWithSRGBRed:0.52 green:0.35 blue:0.90 alpha:1];
    self.primaryDeadline.font = [NSFont monospacedDigitSystemFontOfSize:deadlineSize weight:NSFontWeightRegular];
    self.secondaryDeadline.font = [NSFont monospacedDigitSystemFontOfSize:deadlineSize weight:NSFontWeightRegular];
    self.primaryDeadline.textColor = NSColor.secondaryLabelColor;
    self.secondaryDeadline.textColor = NSColor.secondaryLabelColor;

    self.primaryName.hidden = !self.hasFiveHour;
    self.primaryPercent.hidden = !self.hasFiveHour;
    self.primaryDeadline.hidden = !self.hasFiveHour;
    self.primaryBar.hidden = !self.hasFiveHour;
    self.secondaryName.hidden = !self.hasWeekly;
    self.secondaryPercent.hidden = !self.hasWeekly;
    self.secondaryDeadline.hidden = !self.hasWeekly;
    self.secondaryBar.hidden = !self.hasWeekly;
    self.divider.hidden = !dual;

    if (dual) {
        CGFloat nameWidth = columnWidth * 0.40;
        CGFloat deadlineX = columnWidth * 0.51;
        CGFloat deadlineWidth = columnWidth - deadlineX - padding;
        self.primaryName.frame = NSMakeRect(padding, labelY, nameWidth, MAX(14, labelSize + 5));
        self.secondaryName.frame = NSMakeRect(columnWidth + padding, labelY, nameWidth, MAX(14, labelSize + 5));
        self.primaryPercent.frame = NSMakeRect(padding, percentY, columnWidth * 0.54, percentSize + 6);
        self.secondaryPercent.frame = NSMakeRect(columnWidth + padding, percentY, columnWidth * 0.54, percentSize + 6);
        self.primaryDeadline.frame = NSMakeRect(deadlineX, percentY + 2, deadlineWidth, MAX(14, deadlineSize + 5));
        self.secondaryDeadline.frame = NSMakeRect(columnWidth + deadlineX, percentY + 2, deadlineWidth, MAX(14, deadlineSize + 5));
        self.primaryBar.frame = NSMakeRect(padding, barY, columnWidth - padding * 2, barHeight);
        self.secondaryBar.frame = NSMakeRect(columnWidth + padding, barY, columnWidth - padding * 2, barHeight);
        self.divider.frame = NSMakeRect(columnWidth - 0.5, 12, 1, MAX(20, height - 24));
    } else {
        NSTextField *name = self.hasWeekly ? self.secondaryName : self.primaryName;
        NSTextField *percent = self.hasWeekly ? self.secondaryPercent : self.primaryPercent;
        NSTextField *deadline = self.hasWeekly ? self.secondaryDeadline : self.primaryDeadline;
        GradientQuotaBar *bar = self.hasWeekly ? self.secondaryBar : self.primaryBar;
        name.frame = NSMakeRect(padding, labelY, width * 0.32, MAX(14, labelSize + 5));
        percent.frame = NSMakeRect(padding, percentY, width * 0.58, percentSize + 6);
        CGFloat deadlineX = width * 0.55;
        deadline.frame = NSMakeRect(deadlineX, percentY + 2, width - deadlineX - padding, MAX(14, deadlineSize + 5));
        bar.frame = NSMakeRect(padding, barY, width - padding * 2, barHeight);
    }
    CGFloat gripScale = Clamp(height / 130.0, 0.72, 1.0);
    self.gripView.frame = NSMakeRect(width - 36 * gripScale, height - 34 * gripScale, 34 * gripScale, 30 * gripScale);
}

- (NSArray<NSColor *> *)colorsForRemaining:(NSInteger)remaining primary:(BOOL)primary {
    if (remaining <= 10) return @[NSColor.systemRedColor, [NSColor colorWithSRGBRed:1 green:0.40 blue:0.33 alpha:1]];
    if (remaining <= 25) return @[NSColor.systemOrangeColor, [NSColor colorWithSRGBRed:1 green:0.67 blue:0.25 alpha:1]];
    if (primary) return @[[NSColor colorWithSRGBRed:0.20 green:0.68 blue:1 alpha:1], [NSColor colorWithSRGBRed:0.38 green:0.47 blue:1 alpha:1]];
    return @[[NSColor colorWithSRGBRed:0.47 green:0.35 blue:0.98 alpha:1], [NSColor colorWithSRGBRed:0.76 green:0.43 blue:1 alpha:1]];
}

- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
         fiveHourDeadline:(NSString *)fiveHourDeadline
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining
           weeklyDeadline:(NSString *)weeklyDeadline {
    self.hasFiveHour = hasFiveHour;
    self.hasWeekly = hasWeekly;
    self.primaryPercent.stringValue = [NSString stringWithFormat:@"%ld%%", fiveHourRemaining];
    self.secondaryPercent.stringValue = [NSString stringWithFormat:@"%ld%%", weeklyRemaining];
    self.primaryDeadline.stringValue = fiveHourDeadline;
    self.secondaryDeadline.stringValue = weeklyDeadline;
    NSArray<NSColor *> *fiveHourColors = [self colorsForRemaining:fiveHourRemaining primary:YES];
    NSArray<NSColor *> *weeklyColors = [self colorsForRemaining:weeklyRemaining primary:NO];
    [self.primaryBar setProgress:fiveHourRemaining / 100.0 start:fiveHourColors[0] end:fiveHourColors[1]];
    [self.secondaryBar setProgress:weeklyRemaining / 100.0 start:weeklyColors[0] end:weeklyColors[1]];
    self.needsLayout = YES;
}

- (void)showUnavailable {
    self.hasFiveHour = YES;
    self.hasWeekly = YES;
    self.primaryPercent.stringValue = @"--%";
    self.secondaryPercent.stringValue = @"--%";
    self.primaryDeadline.stringValue = @"等待数据";
    self.secondaryDeadline.stringValue = @"等待数据";
    [self.primaryBar setProgress:0 start:NSColor.systemOrangeColor end:NSColor.systemOrangeColor];
    [self.secondaryBar setProgress:0 start:NSColor.systemOrangeColor end:NSColor.systemOrangeColor];
}

- (void)resetCursorRects {
    [super resetCursorRects];
    NSRect resizeRect = NSMakeRect(NSWidth(self.bounds) - 46, NSHeight(self.bounds) - 46, 46, 46);
    [self addCursorRect:resizeRect cursor:NSCursor.crosshairCursor];
}

- (BOOL)isResizePoint:(NSPoint)point {
    return point.x >= NSWidth(self.bounds) - 46 && point.y >= NSHeight(self.bounds) - 46;
}

- (void)mouseDown:(NSEvent *)event {
    self.mouseDownScreenPoint = NSEvent.mouseLocation;
    self.mouseDownWindowFrame = self.window.frame;
    self.resizing = [self isResizePoint:[self convertPoint:event.locationInWindow fromView:nil]];
    self.moved = NO;
}

- (void)mouseDragged:(NSEvent *)event {
    NSPoint current = NSEvent.mouseLocation;
    NSPoint delta = NSMakePoint(current.x - self.mouseDownScreenPoint.x, current.y - self.mouseDownScreenPoint.y);
    if (fabs(delta.x) > 2 || fabs(delta.y) > 2) self.moved = YES;
    if (self.resizing) {
        [self.interactionDelegate surfaceRequestedResizeFromFrame:self.mouseDownWindowFrame delta:delta];
    } else {
        [self.interactionDelegate surfaceRequestedMoveFromFrame:self.mouseDownWindowFrame delta:delta];
    }
}

- (void)mouseUp:(NSEvent *)event {
    if (!self.moved && !self.resizing) [self.interactionDelegate surfaceRequestedToggle];
}
@end

@interface HaloOrbView : NSVisualEffectView
@property(weak) id<HaloFloatingSurfaceDelegate> interactionDelegate;
@property NSPoint mouseDownScreenPoint;
@property NSRect mouseDownWindowFrame;
@property BOOL moved;
@property(strong) HaloOrbRingsView *ringsView;
@property(strong) HaloGlassOverlayView *glassOverlay;
- (void)setQuotaPreference:(HaloOrbQuotaPreference)quotaPreference;
- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining;
@end

@implementation HaloOrbView

- (instancetype)initWithFrame:(NSRect)frameRect {
    self = [super initWithFrame:frameRect];
    if (!self) return nil;
    self.material = NSVisualEffectMaterialUnderWindowBackground;
    self.blendingMode = NSVisualEffectBlendingModeBehindWindow;
    self.state = NSVisualEffectStateActive;
    self.wantsLayer = YES;
    self.layer.cornerRadius = NSWidth(frameRect) / 2.0;
    self.layer.masksToBounds = YES;
    self.layer.borderWidth = 0;
    self.glassOverlay = [[HaloGlassOverlayView alloc] initWithFrame:self.bounds];
    self.glassOverlay.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self addSubview:self.glassOverlay];
    self.ringsView = [[HaloOrbRingsView alloc] initWithFrame:self.bounds];
    self.ringsView.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [self addSubview:self.ringsView];
    return self;
}

- (NSView *)hitTest:(NSPoint)point { return NSPointInRect(point, self.bounds) ? self : nil; }
- (BOOL)acceptsFirstMouse:(NSEvent *)event { return YES; }
- (NSMenu *)menuForEvent:(NSEvent *)event { return self.menu; }
- (void)rightMouseDown:(NSEvent *)event { [NSMenu popUpContextMenu:self.menu withEvent:event forView:self]; }

- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining {
    [self.ringsView updateHasFiveHour:hasFiveHour
                   fiveHourRemaining:fiveHourRemaining
                           hasWeekly:hasWeekly
                     weeklyRemaining:weeklyRemaining];
}

- (void)setQuotaPreference:(HaloOrbQuotaPreference)quotaPreference {
    self.ringsView.quotaPreference = quotaPreference;
    self.ringsView.needsDisplay = YES;
}

- (void)mouseDown:(NSEvent *)event {
    self.mouseDownScreenPoint = NSEvent.mouseLocation;
    self.mouseDownWindowFrame = self.window.frame;
    self.moved = NO;
}

- (void)mouseDragged:(NSEvent *)event {
    NSPoint current = NSEvent.mouseLocation;
    NSPoint delta = NSMakePoint(current.x - self.mouseDownScreenPoint.x, current.y - self.mouseDownScreenPoint.y);
    if (fabs(delta.x) > 2 || fabs(delta.y) > 2) self.moved = YES;
    [self.interactionDelegate surfaceRequestedMoveFromFrame:self.mouseDownWindowFrame delta:delta];
}

- (void)mouseUp:(NSEvent *)event {
    if (!self.moved) [self.interactionDelegate surfaceRequestedToggle];
}
@end

@interface HaloCardController () <HaloFloatingSurfaceDelegate, NSMenuDelegate>
@property(strong) NSPanel *panel;
@property(strong) HaloCapsuleView *capsuleView;
@property(strong) HaloOrbView *orbView;
@property(strong) HaloSurfaceContainerView *capsuleContainer;
@property(strong) HaloSurfaceContainerView *orbContainer;
@property(nonatomic, readwrite) BOOL enabled;
@property(nonatomic, readwrite) BOOL collapsed;
@property NSSize expandedSize;
@property BOOL movingProgrammatically;
@property(strong) NSTimer *visibilityTimer;
@property(strong) NSTimer *hideTimer;
@property(strong) NSMenu *contextMenu;
@property(strong) NSMenuItem *collapseMenuItem;
@property(strong) NSMenuItem *weeklyOrbQuotaMenuItem;
@property(strong) NSMenuItem *fiveHourOrbQuotaMenuItem;
@property HaloOrbQuotaPreference orbQuotaPreference;
@property BOOL contextMenuOpen;
@end

@implementation HaloCardController

- (instancetype)init {
    self = [super init];
    if (!self) return nil;
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    self.enabled = [defaults objectForKey:HaloEnabledKey] ? [defaults boolForKey:HaloEnabledKey] : YES;
    self.collapsed = [defaults boolForKey:HaloCollapsedKey];
    NSInteger savedQuotaPreference = [defaults integerForKey:HaloOrbQuotaPreferenceKey];
    self.orbQuotaPreference = savedQuotaPreference == HaloOrbQuotaPreferenceFiveHour
        ? HaloOrbQuotaPreferenceFiveHour
        : HaloOrbQuotaPreferenceWeekly;
    CGFloat width = [defaults objectForKey:HaloWidthKey] ? [defaults doubleForKey:HaloWidthKey] : 340;
    CGFloat height = [defaults objectForKey:HaloHeightKey] ? [defaults doubleForKey:HaloHeightKey] : 104;
    self.expandedSize = NSMakeSize(Clamp(width, HaloMinWidth, HaloMaxWidth),
                                   Clamp(height, HaloMinHeight, HaloMaxHeight));

    NSRect initialFrame = NSMakeRect(0, 0, self.expandedSize.width, self.expandedSize.height);
    self.panel = [[NSPanel alloc] initWithContentRect:initialFrame
                                            styleMask:NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel
                                              backing:NSBackingStoreBuffered
                                                defer:NO];
    self.panel.opaque = NO;
    self.panel.backgroundColor = NSColor.clearColor;
    self.panel.hasShadow = NO;
    self.panel.level = NSFloatingWindowLevel;
    self.panel.hidesOnDeactivate = NO;
    self.panel.delegate = self;
    self.panel.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                                    NSWindowCollectionBehaviorFullScreenAuxiliary |
                                    NSWindowCollectionBehaviorStationary;
    self.capsuleView = [[HaloCapsuleView alloc] initWithFrame:initialFrame];
    self.capsuleView.interactionDelegate = self;
    self.capsuleContainer = [[HaloSurfaceContainerView alloc] initWithFrame:initialFrame
                                                                   surfaceView:self.capsuleView
                                                                      circular:NO];
    self.orbView = [[HaloOrbView alloc] initWithFrame:NSMakeRect(0, 0, HaloOrbVisibleSize, HaloOrbVisibleSize)];
    self.orbView.interactionDelegate = self;
    [self.orbView setQuotaPreference:self.orbQuotaPreference];
    self.orbContainer = [[HaloSurfaceContainerView alloc] initWithFrame:NSMakeRect(0, 0, HaloOrbPanelSize, HaloOrbPanelSize)
                                                               surfaceView:self.orbView
                                                                  circular:YES];
    [self configureContextMenu];
    [self restoreFrame];

    [NSWorkspace.sharedWorkspace.notificationCenter addObserver:self selector:@selector(frontmostChanged:)
                                                           name:NSWorkspaceDidActivateApplicationNotification object:nil];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(screenChanged:)
                                               name:NSApplicationDidChangeScreenParametersNotification object:nil];
    [self updateVisibility];
    __weak HaloCardController *weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf updateVisibility];
    });
    self.visibilityTimer = [NSTimer scheduledTimerWithTimeInterval:1.0 repeats:YES block:^(NSTimer *timer) {
        (void)timer;
        [weakSelf updateVisibility];
    }];
    return self;
}

- (void)dealloc {
    [self.visibilityTimer invalidate];
    [self.hideTimer invalidate];
    [NSWorkspace.sharedWorkspace.notificationCenter removeObserver:self];
    [NSNotificationCenter.defaultCenter removeObserver:self];
}

- (NSScreen *)preferredScreen {
    NSPoint mouse = NSEvent.mouseLocation;
    for (NSScreen *screen in NSScreen.screens) if (NSPointInRect(mouse, screen.frame)) return screen;
    return NSScreen.mainScreen ?: NSScreen.screens.firstObject;
}

- (NSPoint)defaultOriginForSize:(NSSize)size {
    NSRect visible = self.preferredScreen.visibleFrame;
    return NSMakePoint(NSMaxX(visible) - size.width - 24, NSMinY(visible) + 24);
}

- (NSRect)clampedFrame:(NSRect)frame {
    NSScreen *best = nil;
    CGFloat bestArea = 0;
    for (NSScreen *screen in NSScreen.screens) {
        NSRect intersection = NSIntersectionRect(screen.visibleFrame, frame);
        CGFloat area = MAX(0, NSWidth(intersection)) * MAX(0, NSHeight(intersection));
        if (area > bestArea) { best = screen; bestArea = area; }
    }
    if (!best) best = self.preferredScreen;
    NSRect visible = NSInsetRect(best.visibleFrame, 8, 8);
    frame.size.width = MIN(frame.size.width, NSWidth(visible));
    frame.size.height = MIN(frame.size.height, NSHeight(visible));
    frame.origin.x = Clamp(frame.origin.x, NSMinX(visible), NSMaxX(visible) - frame.size.width);
    frame.origin.y = Clamp(frame.origin.y, NSMinY(visible), NSMaxY(visible) - frame.size.height);
    return frame;
}

- (void)restoreFrame {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSSize size = self.collapsed ? NSMakeSize(HaloOrbPanelSize, HaloOrbPanelSize) : self.expandedSize;
    NSString *xKey = self.collapsed ? HaloCollapsedXKey : HaloExpandedXKey;
    NSString *yKey = self.collapsed ? HaloCollapsedYKey : HaloExpandedYKey;
    NSPoint origin = ([defaults objectForKey:xKey] && [defaults objectForKey:yKey])
        ? NSMakePoint([defaults doubleForKey:xKey], [defaults doubleForKey:yKey])
        : [self defaultOriginForSize:size];
    NSRect frame = [self clampedFrame:NSMakeRect(origin.x, origin.y, size.width, size.height)];
    self.panel.contentView = self.collapsed ? self.orbContainer : self.capsuleContainer;
    self.movingProgrammatically = YES;
    [self.panel setFrame:frame display:YES];
    self.movingProgrammatically = NO;
}

- (void)saveCurrentFrame {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSRect frame = self.panel.frame;
    if (self.collapsed) {
        [defaults setDouble:frame.origin.x forKey:HaloCollapsedXKey];
        [defaults setDouble:frame.origin.y forKey:HaloCollapsedYKey];
    } else {
        self.expandedSize = frame.size;
        [defaults setDouble:frame.origin.x forKey:HaloExpandedXKey];
        [defaults setDouble:frame.origin.y forKey:HaloExpandedYKey];
        [defaults setDouble:frame.size.width forKey:HaloWidthKey];
        [defaults setDouble:frame.size.height forKey:HaloHeightKey];
    }
}

- (BOOL)isCodexFrontmost {
    return [NSWorkspace.sharedWorkspace.frontmostApplication.bundleIdentifier isEqualToString:@"com.openai.codex"];
}

- (void)hideIfStillInactive:(NSTimer *)timer {
    (void)timer;
    self.hideTimer = nil;
    if (!self.isCodexFrontmost && !self.contextMenuOpen) {
        [self.panel orderOut:nil];
    }
}

- (void)updateVisibility {
    BOOL shouldShow = self.enabled && (self.isCodexFrontmost || self.contextMenuOpen);
    if (shouldShow) {
        [self.hideTimer invalidate];
        self.hideTimer = nil;
        [self.panel orderFrontRegardless];
    } else if (!self.hideTimer) {
        // macOS can briefly report a helper, dialog, or WindowServer as the
        // frontmost app while Codex changes spaces/full-screen state. Delay
        // hiding so the card does not flicker or get stuck out of view.
        self.hideTimer = [NSTimer scheduledTimerWithTimeInterval:1.5
                                                            target:self
                                                          selector:@selector(hideIfStillInactive:)
                                                          userInfo:nil
                                                           repeats:NO];
    }
}

- (void)frontmostChanged:(NSNotification *)notification { [self updateVisibility]; }
- (void)screenChanged:(NSNotification *)notification {
    self.movingProgrammatically = YES;
    [self.panel setFrame:[self clampedFrame:self.panel.frame] display:YES];
    self.movingProgrammatically = NO;
    [self saveCurrentFrame];
}

- (void)windowDidMove:(NSNotification *)notification {
    if (!self.movingProgrammatically) [self saveCurrentFrame];
}

- (void)windowDidResize:(NSNotification *)notification {
    if (!self.movingProgrammatically && !self.collapsed) [self saveCurrentFrame];
}

- (void)setEnabledAndUpdate:(BOOL)enabled {
    self.enabled = enabled;
    [NSUserDefaults.standardUserDefaults setBool:enabled forKey:HaloEnabledKey];
    [self updateVisibility];
}

- (void)toggleCollapsed {
    NSRect oldFrame = self.panel.frame;
    self.collapsed = !self.collapsed;
    [NSUserDefaults.standardUserDefaults setBool:self.collapsed forKey:HaloCollapsedKey];
    NSSize newSize = self.collapsed ? NSMakeSize(HaloOrbPanelSize, HaloOrbPanelSize) : self.expandedSize;
    NSRect newFrame = NSMakeRect(NSMaxX(oldFrame) - newSize.width,
                                 NSMaxY(oldFrame) - newSize.height,
                                 newSize.width, newSize.height);
    newFrame = [self clampedFrame:newFrame];
    self.panel.contentView = self.collapsed ? self.orbContainer : self.capsuleContainer;
    self.movingProgrammatically = YES;
    [self.panel setFrame:newFrame display:YES animate:YES];
    self.movingProgrammatically = NO;
    [self saveCurrentFrame];
    [self updateContextMenuTitle];
}

- (void)configureContextMenu {
    self.contextMenu = [[NSMenu alloc] initWithTitle:@"Quota Halo"];
    self.contextMenu.delegate = self;

    NSMenuItem *refresh = [[NSMenuItem alloc] initWithTitle:@"立即刷新" action:@selector(contextRefresh:) keyEquivalent:@""];
    refresh.target = self;
    [self.contextMenu addItem:refresh];

    self.collapseMenuItem = [[NSMenuItem alloc] initWithTitle:@"收起为漂浮球" action:@selector(contextToggleCollapsed:) keyEquivalent:@""];
    self.collapseMenuItem.target = self;
    [self.contextMenu addItem:self.collapseMenuItem];

    NSMenuItem *orbQuotaMenuItem = [[NSMenuItem alloc] initWithTitle:@"收起时显示" action:nil keyEquivalent:@""];
    NSMenu *orbQuotaMenu = [[NSMenu alloc] initWithTitle:@"收起时显示"];
    self.weeklyOrbQuotaMenuItem = [[NSMenuItem alloc] initWithTitle:@"周额度" action:@selector(contextShowWeeklyQuota:) keyEquivalent:@""];
    self.weeklyOrbQuotaMenuItem.target = self;
    [orbQuotaMenu addItem:self.weeklyOrbQuotaMenuItem];
    self.fiveHourOrbQuotaMenuItem = [[NSMenuItem alloc] initWithTitle:@"5 小时额度" action:@selector(contextShowFiveHourQuota:) keyEquivalent:@""];
    self.fiveHourOrbQuotaMenuItem.target = self;
    [orbQuotaMenu addItem:self.fiveHourOrbQuotaMenuItem];
    orbQuotaMenuItem.submenu = orbQuotaMenu;
    [self.contextMenu addItem:orbQuotaMenuItem];

    NSMenuItem *reset = [[NSMenuItem alloc] initWithTitle:@"重置悬浮位置" action:@selector(contextReset:) keyEquivalent:@""];
    reset.target = self;
    [self.contextMenu addItem:reset];
    [self.contextMenu addItem:NSMenuItem.separatorItem];

    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"退出额度光环" action:@selector(contextQuit:) keyEquivalent:@""];
    quit.target = self;
    [self.contextMenu addItem:quit];

    self.capsuleView.menu = self.contextMenu;
    self.orbView.menu = self.contextMenu;
    [self updateContextMenuTitle];
    [self updateOrbQuotaMenuState];
}

- (void)updateContextMenuTitle {
    self.collapseMenuItem.title = self.collapsed ? @"展开额度卡片" : @"收起为漂浮球";
}

- (void)updateOrbQuotaMenuState {
    self.weeklyOrbQuotaMenuItem.state = self.orbQuotaPreference == HaloOrbQuotaPreferenceWeekly
        ? NSControlStateValueOn
        : NSControlStateValueOff;
    self.fiveHourOrbQuotaMenuItem.state = self.orbQuotaPreference == HaloOrbQuotaPreferenceFiveHour
        ? NSControlStateValueOn
        : NSControlStateValueOff;
}

- (void)selectOrbQuotaPreference:(HaloOrbQuotaPreference)quotaPreference {
    self.orbQuotaPreference = quotaPreference;
    [NSUserDefaults.standardUserDefaults setInteger:quotaPreference forKey:HaloOrbQuotaPreferenceKey];
    [self.orbView setQuotaPreference:quotaPreference];
    [self updateOrbQuotaMenuState];
}

- (void)contextRefresh:(id)sender { [self.delegate haloCardRequestedRefresh]; }
- (void)contextToggleCollapsed:(id)sender { [self toggleCollapsed]; }
- (void)contextShowWeeklyQuota:(id)sender { [self selectOrbQuotaPreference:HaloOrbQuotaPreferenceWeekly]; }
- (void)contextShowFiveHourQuota:(id)sender { [self selectOrbQuotaPreference:HaloOrbQuotaPreferenceFiveHour]; }
- (void)contextReset:(id)sender { [self resetPosition]; }
- (void)contextQuit:(id)sender { [self.delegate haloCardRequestedQuit]; }

- (void)menuWillOpen:(NSMenu *)menu {
    self.contextMenuOpen = YES;
    [self updateContextMenuTitle];
}

- (void)menuDidClose:(NSMenu *)menu {
    self.contextMenuOpen = NO;
    [self updateVisibility];
}

- (void)resetPosition {
    NSSize size = self.collapsed ? NSMakeSize(HaloOrbPanelSize, HaloOrbPanelSize) : self.expandedSize;
    NSPoint origin = [self defaultOriginForSize:size];
    self.movingProgrammatically = YES;
    [self.panel setFrameOrigin:origin];
    self.movingProgrammatically = NO;
    [self saveCurrentFrame];
}

- (void)surfaceRequestedToggle { [self toggleCollapsed]; }

- (void)surfaceRequestedMoveFromFrame:(NSRect)frame delta:(NSPoint)delta {
    frame.origin.x += delta.x;
    frame.origin.y += delta.y;
    self.movingProgrammatically = YES;
    [self.panel setFrame:[self clampedFrame:frame] display:YES];
    self.movingProgrammatically = NO;
    [self saveCurrentFrame];
}

- (void)surfaceRequestedResizeFromFrame:(NSRect)frame delta:(NSPoint)delta {
    if (self.collapsed) return;
    frame.size.width = Clamp(frame.size.width + delta.x, HaloMinWidth, HaloMaxWidth);
    frame.size.height = Clamp(frame.size.height + delta.y, HaloMinHeight, HaloMaxHeight);
    frame = [self clampedFrame:frame];
    self.movingProgrammatically = YES;
    [self.panel setFrame:frame display:YES];
    self.movingProgrammatically = NO;
    [self saveCurrentFrame];
}

- (void)updateHasFiveHour:(BOOL)hasFiveHour
        fiveHourRemaining:(NSInteger)fiveHourRemaining
         fiveHourDeadline:(NSString *)fiveHourDeadline
                hasWeekly:(BOOL)hasWeekly
          weeklyRemaining:(NSInteger)weeklyRemaining
           weeklyDeadline:(NSString *)weeklyDeadline {
    [self.capsuleView updateHasFiveHour:hasFiveHour
                     fiveHourRemaining:fiveHourRemaining
                      fiveHourDeadline:fiveHourDeadline
                             hasWeekly:hasWeekly
                       weeklyRemaining:weeklyRemaining
                        weeklyDeadline:weeklyDeadline];
    [self.orbView updateHasFiveHour:hasFiveHour
                 fiveHourRemaining:fiveHourRemaining
                         hasWeekly:hasWeekly
                   weeklyRemaining:weeklyRemaining];
}

- (void)showUnavailable {
    [self.capsuleView showUnavailable];
    [self.orbView updateHasFiveHour:NO fiveHourRemaining:0 hasWeekly:NO weeklyRemaining:0];
}
@end
