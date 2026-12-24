#import "HBEQCurveView.h"
#import "HBEQTheme.h"
#include "HBEQDSP.hpp"
#include <algorithm>
#include <cmath>

@interface HBEQCurveView ()
@property (nonatomic, assign) HBEQStateSpec state;
@property (nonatomic, assign) NSInteger selectedBand;
@property (nonatomic, strong) CAShapeLayer *curveLayer;
@property (nonatomic, strong) CAShapeLayer *fillMaskLayer;
@property (nonatomic, strong) CAGradientLayer *fillGradientLayer;
@end

@implementation HBEQCurveView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _state = HBEQDefaultStateSpec();
        _selectedBand = 0;
        self.backgroundColor = [HBEQTheme backgroundColor];
        self.layer.cornerRadius = 14.0;
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [HBEQTheme borderColor].CGColor;
        self.clipsToBounds = YES;

        _fillMaskLayer = [CAShapeLayer layer];
        _fillGradientLayer = [CAGradientLayer layer];
        _fillGradientLayer.colors = @[
            (__bridge id)[HBEQTheme accentColor].CGColor,
            (__bridge id)[[HBEQTheme accentColor] colorWithAlphaComponent:0.02].CGColor
        ];
        _fillGradientLayer.startPoint = CGPointMake(0.5, 0.0);
        _fillGradientLayer.endPoint = CGPointMake(0.5, 1.0);
        _fillGradientLayer.opacity = 0.28f;
        _fillGradientLayer.mask = _fillMaskLayer;
        [self.layer addSublayer:_fillGradientLayer];

        _curveLayer = [CAShapeLayer layer];
        _curveLayer.fillColor = [UIColor clearColor].CGColor;
        _curveLayer.lineWidth = 2.5;
        _curveLayer.lineJoin = kCALineJoinRound;
        _curveLayer.lineCap = kCALineCapRound;
        _curveLayer.strokeColor = [HBEQTheme accentColor].CGColor;
        _curveLayer.shadowColor = [HBEQTheme accentColor].CGColor;
        _curveLayer.shadowRadius = 6.0;
        _curveLayer.shadowOpacity = 0.55f;
        _curveLayer.shadowOffset = CGSizeZero;
        [self.layer addSublayer:_curveLayer];

        UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleTap:)];
        [self addGestureRecognizer:tap];
    }
    return self;
}

- (CGRect)plotRect {
    return CGRectInset(self.bounds, 28.0, 18.0);
}

- (CGFloat)xForFreq:(double)freq inRect:(CGRect)rect {
    double minLog = std::log10(20.0);
    double maxLog = std::log10(20000.0);
    double f = std::clamp(freq, 20.0, 20000.0);
    double t = (std::log10(f) - minLog) / (maxLog - minLog);
    return CGRectGetMinX(rect) + t * CGRectGetWidth(rect);
}

- (CGFloat)yForDb:(double)db inRect:(CGRect)rect {
    double clamped = std::clamp(db, -15.0, 15.0);
    double t = (15.0 - clamped) / 30.0;
    return CGRectGetMinY(rect) + t * CGRectGetHeight(rect);
}

- (void)handleTap:(UITapGestureRecognizer *)tap {
    if (!self.onSelectBand) return;
    CGPoint pt = [tap locationInView:self];
    CGRect rect = [self plotRect];
    NSInteger closest = -1;
    CGFloat minDist = 34.0;
    for (int i = 0; i < self.state.bandCount; ++i) {
        CGFloat bx = [self xForFreq:self.state.bands[i].freq inRect:rect];
        CGFloat dist = fabs(pt.x - bx);
        if (dist < minDist) {
            minDist = dist;
            closest = i;
        }
    }
    if (closest >= 0) {
        self.onSelectBand(closest);
    }
}

- (void)updateWithState:(HBEQStateSpec)state selectedBand:(NSInteger)selectedBand {
    self.state = state;
    self.selectedBand = selectedBand;
    [self setNeedsDisplay];
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    self.fillGradientLayer.frame = self.bounds;
    [self rebuildCurvePaths];
}

- (void)rebuildCurvePaths {
    CGRect rect = [self plotRect];
    if (CGRectGetWidth(rect) <= 10 || CGRectGetHeight(rect) <= 10) return;

    UIBezierPath *curvePath = [UIBezierPath bezierPath];
    UIBezierPath *fillPath = [UIBezierPath bezierPath];

    const int steps = 110;
    double minLog = std::log10(20.0);
    double maxLog = std::log10(20000.0);
    CGFloat zeroY = [self yForDb:0.0 inRect:rect];

    CGPoint firstPt = CGPointZero;
    CGPoint lastPt = CGPointZero;

    for (int i = 0; i <= steps; ++i) {
        double t = (double)i / (double)steps;
        double freq = std::pow(10.0, minLog + t * (maxLog - minLog));
        double db = hbeq::computeMagnitudeDb(self.state, freq, 48000.0);
        CGPoint pt = CGPointMake([self xForFreq:freq inRect:rect], [self yForDb:db inRect:rect]);
        if (i == 0) {
            firstPt = pt;
            [curvePath moveToPoint:pt];
            [fillPath moveToPoint:CGPointMake(pt.x, zeroY)];
            [fillPath addLineToPoint:pt];
        } else {
            [curvePath addLineToPoint:pt];
            [fillPath addLineToPoint:pt];
        }
        lastPt = pt;
    }

    [fillPath addLineToPoint:CGPointMake(lastPt.x, zeroY)];
    [fillPath closePath];

    UIColor *lineColor = self.state.enabled ? [HBEQTheme accentColor] : [HBEQTheme textSecondaryColor];
    self.curveLayer.strokeColor = lineColor.CGColor;
    self.curveLayer.shadowColor = lineColor.CGColor;
    self.curveLayer.shadowOpacity = self.state.enabled ? 0.55f : 0.0f;
    self.curveLayer.path = curvePath.CGPath;

    self.fillGradientLayer.colors = @[
        (__bridge id)lineColor.CGColor,
        (__bridge id)[lineColor colorWithAlphaComponent:0.02].CGColor
    ];
    self.fillGradientLayer.opacity = self.state.enabled ? 0.25f : 0.08f;
    self.fillMaskLayer.path = fillPath.CGPath;
}

- (void)drawRect:(CGRect)rectBounds {
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    if (!ctx) return;

    CGRect rect = [self plotRect];
    if (CGRectGetWidth(rect) <= 10 || CGRectGetHeight(rect) <= 10) return;

    NSDictionary *labelAttrs = @{
        NSFontAttributeName: [UIFont monospacedDigitSystemFontOfSize:9.0 weight:UIFontWeightMedium],
        NSForegroundColorAttributeName: [HBEQTheme textSecondaryColor]
    };

    // Horizontal dB lines
    const double dbs[] = {12.0, 6.0, 0.0, -6.0, -12.0};
    for (int i = 0; i < 5; ++i) {
        CGFloat y = [self yForDb:dbs[i] inRect:rect];
        CGContextSetStrokeColorWithColor(
            ctx,
            (dbs[i] == 0.0)
                ? [[HBEQTheme textSecondaryColor] colorWithAlphaComponent:0.45].CGColor
                : [[HBEQTheme borderColor] colorWithAlphaComponent:0.55].CGColor
        );
        CGContextSetLineWidth(ctx, dbs[i] == 0.0 ? 1.0 : 0.6);
        CGContextMoveToPoint(ctx, CGRectGetMinX(rect), y);
        CGContextAddLineToPoint(ctx, CGRectGetMaxX(rect), y);
        CGContextStrokePath(ctx);

        NSString *txt = (dbs[i] > 0) ? [NSString stringWithFormat:@"+%.0f", dbs[i]] : [NSString stringWithFormat:@"%.0f", dbs[i]];
        [txt drawAtPoint:CGPointMake(4.0, y - 6.0) withAttributes:labelAttrs];
    }

    // Vertical frequency grid
    static const double freqs[] = {32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000};
    static NSString *const labels[] = {@"32", @"64", @"125", @"250", @"500", @"1k", @"2k", @"4k", @"8k", @"16k"};
    for (int i = 0; i < 10; ++i) {
        CGFloat x = [self xForFreq:freqs[i] inRect:rect];
        CGContextSetStrokeColorWithColor(ctx, [[HBEQTheme borderColor] colorWithAlphaComponent:0.45].CGColor);
        CGContextSetLineWidth(ctx, 0.6);
        CGContextMoveToPoint(ctx, x, CGRectGetMinY(rect));
        CGContextAddLineToPoint(ctx, x, CGRectGetMaxY(rect));
        CGContextStrokePath(ctx);

        CGSize sz = [labels[i] sizeWithAttributes:labelAttrs];
        [labels[i] drawAtPoint:CGPointMake(x - sz.width * 0.5, CGRectGetMaxY(rect) + 3.0) withAttributes:labelAttrs];
    }

    // Band node markers
    for (int i = 0; i < self.state.bandCount; ++i) {
        HBEQBandSpec b = self.state.bands[i];
        CGFloat x = [self xForFreq:b.freq inRect:rect];
        double db = hbeq::computeMagnitudeDb(self.state, b.freq, 48000.0);
        CGFloat y = [self yForDb:db inRect:rect];

        BOOL selected = (i == self.selectedBand);
        UIColor *dotColor = !self.state.enabled || !b.enabled
            ? [HBEQTheme textSecondaryColor]
            : (selected ? [HBEQTheme secondaryAccentColor] : [HBEQTheme accentColor]);

        if (selected) {
            CGContextSetStrokeColorWithColor(ctx, [dotColor colorWithAlphaComponent:0.45].CGColor);
            CGContextSetLineWidth(ctx, 2.0);
            CGContextStrokeEllipseInRect(ctx, CGRectMake(x - 7.5, y - 7.5, 15.0, 15.0));
        }

        CGContextSetFillColorWithColor(ctx, dotColor.CGColor);
        CGContextFillEllipseInRect(ctx, CGRectMake(x - 4.0, y - 4.0, 8.0, 8.0));
    }
}

@end
