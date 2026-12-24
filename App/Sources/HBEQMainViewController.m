#import "HBEQMainViewController.h"
#import "HBEQConfigStore.h"
#import "HBEQCurveView.h"
#import "HBEQLocalizer.h"
#import "HBEQTheme.h"
#include <math.h>

static inline double HBEQClamp(double v, double lo, double hi) {
    return (v < lo) ? lo : ((v > hi) ? hi : v);
}

#pragma mark - Custom Vertical Fader

@interface HBEQVerticalFader : UIControl
@property (nonatomic, assign) double value;     // -12.0 to +12.0
@property (nonatomic, assign) double minValue;
@property (nonatomic, assign) double maxValue;
@property (nonatomic, assign) BOOL bandActive;
@property (nonatomic, assign) BOOL selectedFader;
@end

@implementation HBEQVerticalFader {
    CALayer *_trackLayer;
    CALayer *_fillLayer;
    CALayer *_zeroTickLayer;
    CALayer *_thumbLayer;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _minValue = -12.0;
        _maxValue = 12.0;
        _value = 0.0;
        _bandActive = YES;
        self.backgroundColor = [UIColor clearColor];
        self.exclusiveTouch = YES;

        _trackLayer = [CALayer layer];
        _trackLayer.backgroundColor = [HBEQTheme elevatedColor].CGColor;
        _trackLayer.cornerRadius = 3.0;
        [self.layer addSublayer:_trackLayer];

        _zeroTickLayer = [CALayer layer];
        _zeroTickLayer.backgroundColor = [[HBEQTheme textSecondaryColor] colorWithAlphaComponent:0.5].CGColor;
        [self.layer addSublayer:_zeroTickLayer];

        _fillLayer = [CALayer layer];
        _fillLayer.cornerRadius = 3.0;
        [self.layer addSublayer:_fillLayer];

        _thumbLayer = [CALayer layer];
        _thumbLayer.cornerRadius = 9.0;
        _thumbLayer.borderWidth = 2.0;
        _thumbLayer.shadowRadius = 4.0;
        _thumbLayer.shadowOpacity = 0.4f;
        _thumbLayer.shadowOffset = CGSizeZero;
        [self.layer addSublayer:_thumbLayer];
    }
    return self;
}

- (void)setValue:(double)value {
    _value = HBEQClamp(value, _minValue, _maxValue);
    [self setNeedsLayout];
}

- (void)setBandActive:(BOOL)bandActive {
    _bandActive = bandActive;
    [self setNeedsLayout];
}

- (void)setSelectedFader:(BOOL)selectedFader {
    _selectedFader = selectedFader;
    [self setNeedsLayout];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    [CATransaction begin];
    [CATransaction setDisableActions:YES];

    CGFloat w = CGRectGetWidth(self.bounds);
    CGFloat h = CGRectGetHeight(self.bounds);
    CGFloat padY = 12.0;
    CGFloat trackH = MAX(h - padY * 2.0, 20.0);
    CGFloat cx = w * 0.5;

    _trackLayer.frame = CGRectMake(cx - 3.0, padY, 6.0, trackH);

    CGFloat zeroRatio = (_maxValue - 0.0) / (_maxValue - _minValue);
    CGFloat zeroY = padY + zeroRatio * trackH;
    _zeroTickLayer.frame = CGRectMake(cx - 10.0, zeroY - 0.5, 20.0, 1.0);

    CGFloat valRatio = (_maxValue - _value) / (_maxValue - _minValue);
    CGFloat thumbY = padY + valRatio * trackH;

    UIColor *activeColor = !_bandActive
        ? [HBEQTheme textSecondaryColor]
        : (_selectedFader ? [HBEQTheme secondaryAccentColor] : [HBEQTheme accentColor]);

    CGFloat fillTop = MIN(zeroY, thumbY);
    CGFloat fillH = fabs(thumbY - zeroY);
    _fillLayer.frame = CGRectMake(cx - 3.0, fillTop, 6.0, fillH);
    _fillLayer.backgroundColor = activeColor.CGColor;

    _thumbLayer.frame = CGRectMake(cx - 9.0, thumbY - 9.0, 18.0, 18.0);
    _thumbLayer.backgroundColor = [HBEQTheme cardColor].CGColor;
    _thumbLayer.borderColor = activeColor.CGColor;
    _thumbLayer.shadowColor = activeColor.CGColor;

    [CATransaction commit];
}

- (void)updateFromTouch:(UITouch *)touch {
    CGPoint pt = [touch locationInView:self];
    CGFloat padY = 12.0;
    CGFloat trackH = MAX(CGRectGetHeight(self.bounds) - padY * 2.0, 20.0);
    double ratio = 1.0 - HBEQClamp((pt.y - padY) / trackH, 0.0, 1.0);
    double raw = _minValue + ratio * (_maxValue - _minValue);
    // Snap gently to 0.0 within +/-0.25 dB
    if (fabs(raw) < 0.25) raw = 0.0;
    self.value = round(raw * 10.0) / 10.0;
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}

- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self updateFromTouch:touch];
    return YES;
}

- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    [self updateFromTouch:touch];
    return YES;
}

@end

#pragma mark - Main View Controller

@interface HBEQMainViewController ()
@property (nonatomic, assign) NSInteger selectedBandIndex;
@property (nonatomic, assign) NSInteger activeTabIndex;

// Header
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *subtitleLabel;
@property (nonatomic, strong) UIButton *powerButton;

// Curve & Tabs
@property (nonatomic, strong) HBEQCurveView *curveView;
@property (nonatomic, strong) UISegmentedControl *tabSegmentedControl;

// Content containers
@property (nonatomic, strong) UIScrollView *eqPageScrollView;
@property (nonatomic, strong) UIScrollView *presetsPageScrollView;
@property (nonatomic, strong) UIScrollView *settingsPageScrollView;

// EQ Page controls
@property (nonatomic, strong) UILabel *preampTitleLabel;
@property (nonatomic, strong) UILabel *preampValueLabel;
@property (nonatomic, strong) UISlider *preampSlider;
@property (nonatomic, strong) UIButton *flatButton;
@property (nonatomic, strong) NSMutableArray<UIView *> *bandColumns;
@property (nonatomic, strong) NSMutableArray<HBEQVerticalFader *> *bandFaders;
@property (nonatomic, strong) NSMutableArray<UILabel *> *bandGainLabels;
@property (nonatomic, strong) NSMutableArray<UILabel *> *bandFreqLabels;

// Inspector
@property (nonatomic, strong) UILabel *inspectorHeaderLabel;
@property (nonatomic, strong) UILabel *inspectorBandEnableLabel;
@property (nonatomic, strong) UISwitch *inspectorBandSwitch;
@property (nonatomic, strong) UILabel *inspectorFreqTitleLabel;
@property (nonatomic, strong) UILabel *inspectorFreqValueLabel;
@property (nonatomic, strong) UISlider *inspectorFreqSlider;
@property (nonatomic, strong) UILabel *inspectorQTitleLabel;
@property (nonatomic, strong) UILabel *inspectorQValueLabel;
@property (nonatomic, strong) UISlider *inspectorQSlider;
@property (nonatomic, strong) UILabel *inspectorTypeTitleLabel;
@property (nonatomic, strong) UISegmentedControl *inspectorTypeSegment;

// Presets Page
@property (nonatomic, strong) UIStackView *presetsStackView;
@property (nonatomic, strong) UIButton *savePresetButton;

// Settings Page
@property (nonatomic, strong) UILabel *langTitleLabel;
@property (nonatomic, strong) UILabel *langDescLabel;
@property (nonatomic, strong) UISegmentedControl *langSegment;
@property (nonatomic, strong) UILabel *audioSectionLabel;
@property (nonatomic, strong) UILabel *limiterTitleLabel;
@property (nonatomic, strong) UILabel *limiterDescLabel;
@property (nonatomic, strong) UISwitch *limiterSwitch;
@property (nonatomic, strong) UIButton *reloadAudioButton;
@property (nonatomic, strong) UIButton *restartDaemonButton;
@property (nonatomic, strong) UILabel *aboutSectionLabel;
@property (nonatomic, strong) UILabel *aboutDetailsLabel;
@end

@implementation HBEQMainViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [HBEQTheme backgroundColor];
    self.selectedBandIndex = 0;
    self.activeTabIndex = 0;
    self.bandColumns = [NSMutableArray array];
    self.bandFaders = [NSMutableArray array];
    self.bandGainLabels = [NSMutableArray array];
    self.bandFreqLabels = [NSMutableArray array];

    [self buildHeader];
    [self buildCurveAndTabs];
    [self buildEQPage];
    [self buildPresetsPage];
    [self buildSettingsPage];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(applyLocalizedTexts)
                                                 name:HBEQLanguageChangedNotification
                                               object:nil];

    [self applyLocalizedTexts];
    [self syncUIFromStore];
    [self switchToTab:0];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

#pragma mark - UI Construction

- (void)buildHeader {
    UIView *header = [[UIView alloc] init];
    header.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:header];

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.text = @"HoBang EQE";
    self.titleLabel.font = [UIFont systemFontOfSize:22.0 weight:UIFontWeightBold];
    self.titleLabel.textColor = [HBEQTheme textPrimaryColor];
    [header addSubview:self.titleLabel];

    self.subtitleLabel = [[UILabel alloc] init];
    self.subtitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.subtitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    self.subtitleLabel.textColor = [HBEQTheme textSecondaryColor];
    [header addSubview:self.subtitleLabel];

    self.powerButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.powerButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.powerButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightBold];
    self.powerButton.layer.cornerRadius = 16.0;
    [self.powerButton addTarget:self action:@selector(toggleMasterPower) forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:self.powerButton];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [header.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8.0],
        [header.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16.0],
        [header.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16.0],
        [header.heightAnchor constraintEqualToConstant:48.0],

        [self.titleLabel.topAnchor constraintEqualToAnchor:header.topAnchor],
        [self.titleLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],

        [self.subtitleLabel.topAnchor constraintEqualToAnchor:self.titleLabel.bottomAnchor constant:2.0],
        [self.subtitleLabel.leadingAnchor constraintEqualToAnchor:header.leadingAnchor],

        [self.powerButton.centerYAnchor constraintEqualToAnchor:header.centerYAnchor],
        [self.powerButton.trailingAnchor constraintEqualToAnchor:header.trailingAnchor],
        [self.powerButton.widthAnchor constraintGreaterThanOrEqualToConstant:96.0],
        [self.powerButton.heightAnchor constraintEqualToConstant:32.0]
    ]];

    header.tag = 9001;
}

- (void)buildCurveAndTabs {
    UIView *header = [self.view viewWithTag:9001];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;

    self.curveView = [[HBEQCurveView alloc] init];
    self.curveView.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    self.curveView.onSelectBand = ^(NSInteger bandIndex) {
        weakSelf.selectedBandIndex = bandIndex;
        [weakSelf syncUIFromStore];
    };
    [self.view addSubview:self.curveView];

    self.tabSegmentedControl = [[UISegmentedControl alloc] initWithItems:@[@"", @"", @""]];
    self.tabSegmentedControl.translatesAutoresizingMaskIntoConstraints = NO;
    self.tabSegmentedControl.backgroundColor = [HBEQTheme cardColor];
    if (@available(iOS 13.0, *)) {
        self.tabSegmentedControl.selectedSegmentTintColor = [HBEQTheme accentColor];
    } else {
        self.tabSegmentedControl.tintColor = [HBEQTheme accentColor];
    }
    [self.tabSegmentedControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: [HBEQTheme textSecondaryColor],
        NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold]
    } forState:UIControlStateNormal];
    [self.tabSegmentedControl setTitleTextAttributes:@{
        NSForegroundColorAttributeName: [HBEQTheme backgroundColor],
        NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold]
    } forState:UIControlStateSelected];
    [self.tabSegmentedControl addTarget:self action:@selector(tabChanged:) forControlEvents:UIControlEventValueChanged];
    self.tabSegmentedControl.selectedSegmentIndex = 0;
    [self.view addSubview:self.tabSegmentedControl];

    [NSLayoutConstraint activateConstraints:@[
        [self.curveView.topAnchor constraintEqualToAnchor:header.bottomAnchor constant:10.0],
        [self.curveView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16.0],
        [self.curveView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16.0],
        [self.curveView.heightAnchor constraintEqualToConstant:156.0],

        [self.tabSegmentedControl.topAnchor constraintEqualToAnchor:self.curveView.bottomAnchor constant:12.0],
        [self.tabSegmentedControl.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16.0],
        [self.tabSegmentedControl.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16.0],
        [self.tabSegmentedControl.heightAnchor constraintEqualToConstant:36.0]
    ]];
}

- (UIScrollView *)createPageScrollView {
    UIScrollView *sv = [[UIScrollView alloc] init];
    sv.translatesAutoresizingMaskIntoConstraints = NO;
    sv.alwaysBounceVertical = YES;
    sv.showsVerticalScrollIndicator = NO;
    [self.view addSubview:sv];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [sv.topAnchor constraintEqualToAnchor:self.tabSegmentedControl.bottomAnchor constant:12.0],
        [sv.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [sv.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [sv.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]
    ]];
    return sv;
}

- (void)buildEQPage {
    self.eqPageScrollView = [self createPageScrollView];

    UIView *content = [[UIView alloc] init];
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [self.eqPageScrollView addSubview:content];

    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:self.eqPageScrollView.topAnchor],
        [content.leadingAnchor constraintEqualToAnchor:self.eqPageScrollView.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:self.eqPageScrollView.trailingAnchor],
        [content.bottomAnchor constraintEqualToAnchor:self.eqPageScrollView.bottomAnchor],
        [content.widthAnchor constraintEqualToAnchor:self.eqPageScrollView.widthAnchor]
    ]];

    // Preamp card
    UIView *preampCard = [[UIView alloc] init];
    preampCard.translatesAutoresizingMaskIntoConstraints = NO;
    [HBEQTheme styleCardView:preampCard cornerRadius:14.0];
    [content addSubview:preampCard];

    self.preampTitleLabel = [[UILabel alloc] init];
    self.preampTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.preampTitleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
    self.preampTitleLabel.textColor = [HBEQTheme textPrimaryColor];
    [preampCard addSubview:self.preampTitleLabel];

    self.preampValueLabel = [[UILabel alloc] init];
    self.preampValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.preampValueLabel.font = [UIFont monospacedDigitSystemFontOfSize:13.0 weight:UIFontWeightBold];
    self.preampValueLabel.textColor = [HBEQTheme accentColor];
    [preampCard addSubview:self.preampValueLabel];

    self.flatButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.flatButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.flatButton.titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    [self.flatButton setTitleColor:[HBEQTheme secondaryAccentColor] forState:UIControlStateNormal];
    self.flatButton.backgroundColor = [HBEQTheme elevatedColor];
    self.flatButton.layer.cornerRadius = 10.0;
    [self.flatButton addTarget:self action:@selector(resetFlatTapped) forControlEvents:UIControlEventTouchUpInside];
    [preampCard addSubview:self.flatButton];

    self.preampSlider = [[UISlider alloc] init];
    self.preampSlider.translatesAutoresizingMaskIntoConstraints = NO;
    self.preampSlider.minimumValue = -12.0f;
    self.preampSlider.maximumValue = 12.0f;
    self.preampSlider.minimumTrackTintColor = [HBEQTheme accentColor];
    self.preampSlider.maximumTrackTintColor = [HBEQTheme elevatedColor];
    [self.preampSlider addTarget:self action:@selector(preampSliderChanged:) forControlEvents:UIControlEventValueChanged];
    [preampCard addSubview:self.preampSlider];

    // 10-band horizontal fader rack
    UIView *rackCard = [[UIView alloc] init];
    rackCard.translatesAutoresizingMaskIntoConstraints = NO;
    [HBEQTheme styleCardView:rackCard cornerRadius:14.0];
    [content addSubview:rackCard];

    UIScrollView *faderScroll = [[UIScrollView alloc] init];
    faderScroll.translatesAutoresizingMaskIntoConstraints = NO;
    faderScroll.showsHorizontalScrollIndicator = NO;
    faderScroll.delaysContentTouches = NO;
    [rackCard addSubview:faderScroll];

    UIStackView *faderStack = [[UIStackView alloc] init];
    faderStack.translatesAutoresizingMaskIntoConstraints = NO;
    faderStack.axis = UILayoutConstraintAxisHorizontal;
    faderStack.spacing = 6.0;
    faderStack.distribution = UIStackViewDistributionFillEqually;
    [faderScroll addSubview:faderStack];

    for (int i = 0; i < HBEQ_MAX_BANDS; ++i) {
        UIView *col = [[UIView alloc] init];
        col.translatesAutoresizingMaskIntoConstraints = NO;
        col.layer.cornerRadius = 10.0;
        col.tag = i;

        UITapGestureRecognizer *tapCol = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(bandColumnTapped:)];
        [col addGestureRecognizer:tapCol];

        UILabel *gainLbl = [[UILabel alloc] init];
        gainLbl.translatesAutoresizingMaskIntoConstraints = NO;
        gainLbl.font = [UIFont monospacedDigitSystemFontOfSize:11.0 weight:UIFontWeightBold];
        gainLbl.textAlignment = NSTextAlignmentCenter;
        gainLbl.textColor = [HBEQTheme textPrimaryColor];
        [col addSubview:gainLbl];

        HBEQVerticalFader *fader = [[HBEQVerticalFader alloc] init];
        fader.translatesAutoresizingMaskIntoConstraints = NO;
        fader.tag = i;
        [fader addTarget:self action:@selector(bandFaderChanged:) forControlEvents:UIControlEventValueChanged];
        [col addSubview:fader];

        UILabel *freqLbl = [[UILabel alloc] init];
        freqLbl.translatesAutoresizingMaskIntoConstraints = NO;
        freqLbl.font = [UIFont monospacedDigitSystemFontOfSize:11.0 weight:UIFontWeightSemibold];
        freqLbl.textAlignment = NSTextAlignmentCenter;
        freqLbl.textColor = [HBEQTheme textSecondaryColor];
        [col addSubview:freqLbl];

        [NSLayoutConstraint activateConstraints:@[
            [col.widthAnchor constraintEqualToConstant:48.0],
            [gainLbl.topAnchor constraintEqualToAnchor:col.topAnchor constant:6.0],
            [gainLbl.leadingAnchor constraintEqualToAnchor:col.leadingAnchor constant:2.0],
            [gainLbl.trailingAnchor constraintEqualToAnchor:col.trailingAnchor constant:-2.0],

            [fader.topAnchor constraintEqualToAnchor:gainLbl.bottomAnchor constant:4.0],
            [fader.leadingAnchor constraintEqualToAnchor:col.leadingAnchor],
            [fader.trailingAnchor constraintEqualToAnchor:col.trailingAnchor],
            [fader.heightAnchor constraintEqualToConstant:158.0],

            [freqLbl.topAnchor constraintEqualToAnchor:fader.bottomAnchor constant:4.0],
            [freqLbl.leadingAnchor constraintEqualToAnchor:col.leadingAnchor constant:2.0],
            [freqLbl.trailingAnchor constraintEqualToAnchor:col.trailingAnchor constant:-2.0],
            [freqLbl.bottomAnchor constraintEqualToAnchor:col.bottomAnchor constant:-6.0]
        ]];

        [faderStack addArrangedSubview:col];
        [self.bandColumns addObject:col];
        [self.bandFaders addObject:fader];
        [self.bandGainLabels addObject:gainLbl];
        [self.bandFreqLabels addObject:freqLbl];
    }

    // Selected Band Inspector card
    UIView *inspectorCard = [[UIView alloc] init];
    inspectorCard.translatesAutoresizingMaskIntoConstraints = NO;
    [HBEQTheme styleCardView:inspectorCard cornerRadius:14.0];
    [content addSubview:inspectorCard];

    self.inspectorHeaderLabel = [[UILabel alloc] init];
    self.inspectorHeaderLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorHeaderLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightBold];
    self.inspectorHeaderLabel.textColor = [HBEQTheme secondaryAccentColor];
    [inspectorCard addSubview:self.inspectorHeaderLabel];

    self.inspectorBandEnableLabel = [[UILabel alloc] init];
    self.inspectorBandEnableLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorBandEnableLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    self.inspectorBandEnableLabel.textColor = [HBEQTheme textSecondaryColor];
    [inspectorCard addSubview:self.inspectorBandEnableLabel];

    self.inspectorBandSwitch = [[UISwitch alloc] init];
    self.inspectorBandSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorBandSwitch.onTintColor = [HBEQTheme accentColor];
    [self.inspectorBandSwitch addTarget:self action:@selector(inspectorBandSwitchChanged:) forControlEvents:UIControlEventValueChanged];
    [inspectorCard addSubview:self.inspectorBandSwitch];

    self.inspectorFreqTitleLabel = [[UILabel alloc] init];
    self.inspectorFreqTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorFreqTitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    self.inspectorFreqTitleLabel.textColor = [HBEQTheme textPrimaryColor];
    [inspectorCard addSubview:self.inspectorFreqTitleLabel];

    self.inspectorFreqValueLabel = [[UILabel alloc] init];
    self.inspectorFreqValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorFreqValueLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightBold];
    self.inspectorFreqValueLabel.textColor = [HBEQTheme accentColor];
    [inspectorCard addSubview:self.inspectorFreqValueLabel];

    self.inspectorFreqSlider = [[UISlider alloc] init];
    self.inspectorFreqSlider.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorFreqSlider.minimumValue = (float)log10(20.0);
    self.inspectorFreqSlider.maximumValue = (float)log10(20000.0);
    self.inspectorFreqSlider.minimumTrackTintColor = [HBEQTheme secondaryAccentColor];
    self.inspectorFreqSlider.maximumTrackTintColor = [HBEQTheme elevatedColor];
    [self.inspectorFreqSlider addTarget:self action:@selector(inspectorFreqChanged:) forControlEvents:UIControlEventValueChanged];
    [inspectorCard addSubview:self.inspectorFreqSlider];

    self.inspectorQTitleLabel = [[UILabel alloc] init];
    self.inspectorQTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorQTitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    self.inspectorQTitleLabel.textColor = [HBEQTheme textPrimaryColor];
    [inspectorCard addSubview:self.inspectorQTitleLabel];

    self.inspectorQValueLabel = [[UILabel alloc] init];
    self.inspectorQValueLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorQValueLabel.font = [UIFont monospacedDigitSystemFontOfSize:12.0 weight:UIFontWeightBold];
    self.inspectorQValueLabel.textColor = [HBEQTheme accentColor];
    [inspectorCard addSubview:self.inspectorQValueLabel];

    self.inspectorQSlider = [[UISlider alloc] init];
    self.inspectorQSlider.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorQSlider.minimumValue = 0.3f;
    self.inspectorQSlider.maximumValue = 8.0f;
    self.inspectorQSlider.minimumTrackTintColor = [HBEQTheme secondaryAccentColor];
    self.inspectorQSlider.maximumTrackTintColor = [HBEQTheme elevatedColor];
    [self.inspectorQSlider addTarget:self action:@selector(inspectorQChanged:) forControlEvents:UIControlEventValueChanged];
    [inspectorCard addSubview:self.inspectorQSlider];

    self.inspectorTypeTitleLabel = [[UILabel alloc] init];
    self.inspectorTypeTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorTypeTitleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold];
    self.inspectorTypeTitleLabel.textColor = [HBEQTheme textPrimaryColor];
    [inspectorCard addSubview:self.inspectorTypeTitleLabel];

    self.inspectorTypeSegment = [[UISegmentedControl alloc] initWithItems:@[@"", @"", @""]];
    self.inspectorTypeSegment.translatesAutoresizingMaskIntoConstraints = NO;
    self.inspectorTypeSegment.backgroundColor = [HBEQTheme elevatedColor];
    if (@available(iOS 13.0, *)) {
        self.inspectorTypeSegment.selectedSegmentTintColor = [HBEQTheme secondaryAccentColor];
    }
    [self.inspectorTypeSegment setTitleTextAttributes:@{NSForegroundColorAttributeName: [HBEQTheme textSecondaryColor], NSFontAttributeName: [UIFont systemFontOfSize:11.0 weight:UIFontWeightSemibold]} forState:UIControlStateNormal];
    [self.inspectorTypeSegment setTitleTextAttributes:@{NSForegroundColorAttributeName: [HBEQTheme backgroundColor], NSFontAttributeName: [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold]} forState:UIControlStateSelected];
    [self.inspectorTypeSegment addTarget:self action:@selector(inspectorTypeChanged:) forControlEvents:UIControlEventValueChanged];
    [inspectorCard addSubview:self.inspectorTypeSegment];

    [NSLayoutConstraint activateConstraints:@[
        [preampCard.topAnchor constraintEqualToAnchor:content.topAnchor],
        [preampCard.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16.0],
        [preampCard.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16.0],

        [self.preampTitleLabel.topAnchor constraintEqualToAnchor:preampCard.topAnchor constant:12.0],
        [self.preampTitleLabel.leadingAnchor constraintEqualToAnchor:preampCard.leadingAnchor constant:14.0],

        [self.preampValueLabel.centerYAnchor constraintEqualToAnchor:self.preampTitleLabel.centerYAnchor],
        [self.preampValueLabel.leadingAnchor constraintEqualToAnchor:self.preampTitleLabel.trailingAnchor constant:8.0],

        [self.flatButton.centerYAnchor constraintEqualToAnchor:self.preampTitleLabel.centerYAnchor],
        [self.flatButton.trailingAnchor constraintEqualToAnchor:preampCard.trailingAnchor constant:-12.0],
        [self.flatButton.widthAnchor constraintGreaterThanOrEqualToConstant:84.0],
        [self.flatButton.heightAnchor constraintEqualToConstant:28.0],

        [self.preampSlider.topAnchor constraintEqualToAnchor:self.preampTitleLabel.bottomAnchor constant:8.0],
        [self.preampSlider.leadingAnchor constraintEqualToAnchor:preampCard.leadingAnchor constant:14.0],
        [self.preampSlider.trailingAnchor constraintEqualToAnchor:preampCard.trailingAnchor constant:-14.0],
        [self.preampSlider.bottomAnchor constraintEqualToAnchor:preampCard.bottomAnchor constant:-12.0],

        [rackCard.topAnchor constraintEqualToAnchor:preampCard.bottomAnchor constant:12.0],
        [rackCard.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16.0],
        [rackCard.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16.0],

        [faderScroll.topAnchor constraintEqualToAnchor:rackCard.topAnchor constant:8.0],
        [faderScroll.leadingAnchor constraintEqualToAnchor:rackCard.leadingAnchor constant:8.0],
        [faderScroll.trailingAnchor constraintEqualToAnchor:rackCard.trailingAnchor constant:-8.0],
        [faderScroll.bottomAnchor constraintEqualToAnchor:rackCard.bottomAnchor constant:-8.0],
        [faderScroll.heightAnchor constraintEqualToConstant:208.0],

        [faderStack.topAnchor constraintEqualToAnchor:faderScroll.topAnchor],
        [faderStack.leadingAnchor constraintEqualToAnchor:faderScroll.leadingAnchor],
        [faderStack.trailingAnchor constraintEqualToAnchor:faderScroll.trailingAnchor],
        [faderStack.bottomAnchor constraintEqualToAnchor:faderScroll.bottomAnchor],
        [faderStack.heightAnchor constraintEqualToAnchor:faderScroll.heightAnchor],

        [inspectorCard.topAnchor constraintEqualToAnchor:rackCard.bottomAnchor constant:12.0],
        [inspectorCard.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:16.0],
        [inspectorCard.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-16.0],
        [inspectorCard.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-24.0],

        [self.inspectorHeaderLabel.topAnchor constraintEqualToAnchor:inspectorCard.topAnchor constant:14.0],
        [self.inspectorHeaderLabel.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],

        [self.inspectorBandSwitch.centerYAnchor constraintEqualToAnchor:self.inspectorHeaderLabel.centerYAnchor],
        [self.inspectorBandSwitch.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],

        [self.inspectorBandEnableLabel.centerYAnchor constraintEqualToAnchor:self.inspectorHeaderLabel.centerYAnchor],
        [self.inspectorBandEnableLabel.trailingAnchor constraintEqualToAnchor:self.inspectorBandSwitch.leadingAnchor constant:-8.0],

        [self.inspectorFreqTitleLabel.topAnchor constraintEqualToAnchor:self.inspectorHeaderLabel.bottomAnchor constant:14.0],
        [self.inspectorFreqTitleLabel.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorFreqValueLabel.centerYAnchor constraintEqualToAnchor:self.inspectorFreqTitleLabel.centerYAnchor],
        [self.inspectorFreqValueLabel.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],
        [self.inspectorFreqSlider.topAnchor constraintEqualToAnchor:self.inspectorFreqTitleLabel.bottomAnchor constant:4.0],
        [self.inspectorFreqSlider.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorFreqSlider.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],

        [self.inspectorQTitleLabel.topAnchor constraintEqualToAnchor:self.inspectorFreqSlider.bottomAnchor constant:10.0],
        [self.inspectorQTitleLabel.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorQValueLabel.centerYAnchor constraintEqualToAnchor:self.inspectorQTitleLabel.centerYAnchor],
        [self.inspectorQValueLabel.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],
        [self.inspectorQSlider.topAnchor constraintEqualToAnchor:self.inspectorQTitleLabel.bottomAnchor constant:4.0],
        [self.inspectorQSlider.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorQSlider.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],

        [self.inspectorTypeTitleLabel.topAnchor constraintEqualToAnchor:self.inspectorQSlider.bottomAnchor constant:12.0],
        [self.inspectorTypeTitleLabel.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorTypeSegment.topAnchor constraintEqualToAnchor:self.inspectorTypeTitleLabel.bottomAnchor constant:8.0],
        [self.inspectorTypeSegment.leadingAnchor constraintEqualToAnchor:inspectorCard.leadingAnchor constant:14.0],
        [self.inspectorTypeSegment.trailingAnchor constraintEqualToAnchor:inspectorCard.trailingAnchor constant:-14.0],
        [self.inspectorTypeSegment.heightAnchor constraintEqualToConstant:32.0],
        [self.inspectorTypeSegment.bottomAnchor constraintEqualToAnchor:inspectorCard.bottomAnchor constant:-14.0]
    ]];
}

- (void)buildPresetsPage {
    self.presetsPageScrollView = [self createPageScrollView];

    self.presetsStackView = [[UIStackView alloc] init];
    self.presetsStackView.translatesAutoresizingMaskIntoConstraints = NO;
    self.presetsStackView.axis = UILayoutConstraintAxisVertical;
    self.presetsStackView.spacing = 10.0;
    [self.presetsPageScrollView addSubview:self.presetsStackView];

    [NSLayoutConstraint activateConstraints:@[
        [self.presetsStackView.topAnchor constraintEqualToAnchor:self.presetsPageScrollView.topAnchor constant:2.0],
        [self.presetsStackView.leadingAnchor constraintEqualToAnchor:self.presetsPageScrollView.leadingAnchor constant:16.0],
        [self.presetsStackView.trailingAnchor constraintEqualToAnchor:self.presetsPageScrollView.trailingAnchor constant:-16.0],
        [self.presetsStackView.bottomAnchor constraintEqualToAnchor:self.presetsPageScrollView.bottomAnchor constant:-24.0],
        [self.presetsStackView.widthAnchor constraintEqualToAnchor:self.presetsPageScrollView.widthAnchor constant:-32.0]
    ]];
}

- (void)rebuildPresetsList {
    for (UIView *sub in [self.presetsStackView.arrangedSubviews copy]) {
        [self.presetsStackView removeArrangedSubview:sub];
        [sub removeFromSuperview];
    }

    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    NSString *lang = [HBEQLocalizer currentLanguage];

    UIButton *saveBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    saveBtn.backgroundColor = [HBEQTheme accentColor];
    [saveBtn setTitleColor:[HBEQTheme backgroundColor] forState:UIControlStateNormal];
    saveBtn.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
    saveBtn.layer.cornerRadius = 12.0;
    [saveBtn setTitle:[NSString stringWithFormat:@"+ %@", HBEQStr(@"save_preset")] forState:UIControlStateNormal];
    [saveBtn.heightAnchor constraintEqualToConstant:46.0].active = YES;
    [saveBtn addTarget:self action:@selector(promptSavePreset) forControlEvents:UIControlEventTouchUpInside];
    [self.presetsStackView addArrangedSubview:saveBtn];

    // Built-in header
    UILabel *builtInHeader = [[UILabel alloc] init];
    builtInHeader.text = [HBEQStr(@"builtin_presets") uppercaseString];
    builtInHeader.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
    builtInHeader.textColor = [HBEQTheme textSecondaryColor];
    [self.presetsStackView addArrangedSubview:builtInHeader];

    for (NSUInteger i = 0; i < store.builtInPresets.count; ++i) {
        HBEQPreset *preset = store.builtInPresets[i];
        [self.presetsStackView addArrangedSubview:[self cardForPreset:preset customIndex:NSNotFound language:lang]];
    }

    // Custom header
    UILabel *customHeader = [[UILabel alloc] init];
    customHeader.text = [HBEQStr(@"custom_presets") uppercaseString];
    customHeader.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightBold];
    customHeader.textColor = [HBEQTheme textSecondaryColor];
    [self.presetsStackView addArrangedSubview:customHeader];

    if (store.customPresets.count == 0) {
        UILabel *emptyLbl = [[UILabel alloc] init];
        emptyLbl.text = HBEQStr(@"no_custom_presets");
        emptyLbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];
        emptyLbl.textColor = [HBEQTheme textSecondaryColor];
        emptyLbl.numberOfLines = 0;
        [self.presetsStackView addArrangedSubview:emptyLbl];
    } else {
        for (NSUInteger i = 0; i < store.customPresets.count; ++i) {
            [self.presetsStackView addArrangedSubview:[self cardForPreset:store.customPresets[i] customIndex:i language:lang]];
        }
    }
}

- (UIView *)cardForPreset:(HBEQPreset *)preset customIndex:(NSUInteger)customIndex language:(NSString *)lang {
    BOOL isActive = [[HBEQConfigStore sharedStore].activePresetId isEqualToString:preset.presetId];
    UIView *card = [[UIView alloc] init];
    [HBEQTheme styleCardView:card cornerRadius:12.0];
    if (isActive) {
        card.layer.borderColor = [HBEQTheme accentColor].CGColor;
        card.layer.borderWidth = 1.5;
    }

    UIButton *tapArea = [UIButton buttonWithType:UIButtonTypeSystem];
    tapArea.translatesAutoresizingMaskIntoConstraints = NO;
    tapArea.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    [tapArea setTitle:[preset localizedNameForLanguage:lang] forState:UIControlStateNormal];
    [tapArea setTitleColor:isActive ? [HBEQTheme accentColor] : [HBEQTheme textPrimaryColor] forState:UIControlStateNormal];
    tapArea.titleLabel.font = [UIFont systemFontOfSize:15.0 weight:isActive ? UIFontWeightBold : UIFontWeightSemibold];
    tapArea.accessibilityValue = preset.presetId;
    [tapArea addTarget:self action:@selector(presetCardTapped:) forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:tapArea];

    if (customIndex != NSNotFound) {
        UIButton *delBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        delBtn.translatesAutoresizingMaskIntoConstraints = NO;
        [delBtn setTitle:HBEQStr(@"delete") forState:UIControlStateNormal];
        [delBtn setTitleColor:[HBEQTheme dangerColor] forState:UIControlStateNormal];
        delBtn.titleLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold];
        delBtn.tag = (NSInteger)customIndex;
        [delBtn addTarget:self action:@selector(deleteCustomPresetTapped:) forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:delBtn];

        [NSLayoutConstraint activateConstraints:@[
            [tapArea.topAnchor constraintEqualToAnchor:card.topAnchor],
            [tapArea.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14.0],
            [tapArea.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
            [tapArea.heightAnchor constraintGreaterThanOrEqualToConstant:48.0],
            [delBtn.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
            [delBtn.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14.0],
            [tapArea.trailingAnchor constraintEqualToAnchor:delBtn.leadingAnchor constant:-8.0]
        ]];
    } else {
        [NSLayoutConstraint activateConstraints:@[
            [tapArea.topAnchor constraintEqualToAnchor:card.topAnchor],
            [tapArea.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14.0],
            [tapArea.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14.0],
            [tapArea.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
            [tapArea.heightAnchor constraintGreaterThanOrEqualToConstant:48.0]
        ]];
    }
    return card;
}

- (void)buildSettingsPage {
    self.settingsPageScrollView = [self createPageScrollView];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12.0;
    [self.settingsPageScrollView addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:self.settingsPageScrollView.topAnchor constant:2.0],
        [stack.leadingAnchor constraintEqualToAnchor:self.settingsPageScrollView.leadingAnchor constant:16.0],
        [stack.trailingAnchor constraintEqualToAnchor:self.settingsPageScrollView.trailingAnchor constant:-16.0],
        [stack.bottomAnchor constraintEqualToAnchor:self.settingsPageScrollView.bottomAnchor constant:-24.0],
        [stack.widthAnchor constraintEqualToAnchor:self.settingsPageScrollView.widthAnchor constant:-32.0]
    ]];

    // Language Card
    UIView *langCard = [[UIView alloc] init];
    [HBEQTheme styleCardView:langCard cornerRadius:14.0];
    self.langTitleLabel = [[UILabel alloc] init];
    self.langTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.langTitleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
    self.langTitleLabel.textColor = [HBEQTheme textPrimaryColor];

    self.langDescLabel = [[UILabel alloc] init];
    self.langDescLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.langDescLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    self.langDescLabel.textColor = [HBEQTheme textSecondaryColor];
    self.langDescLabel.numberOfLines = 0;

    self.langSegment = [[UISegmentedControl alloc] initWithItems:@[@"Tiếng Việt", @"English"]];
    self.langSegment.translatesAutoresizingMaskIntoConstraints = NO;
    self.langSegment.backgroundColor = [HBEQTheme elevatedColor];
    if (@available(iOS 13.0, *)) {
        self.langSegment.selectedSegmentTintColor = [HBEQTheme accentColor];
    }
    [self.langSegment setTitleTextAttributes:@{NSForegroundColorAttributeName: [HBEQTheme textSecondaryColor], NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightSemibold]} forState:UIControlStateNormal];
    [self.langSegment setTitleTextAttributes:@{NSForegroundColorAttributeName: [HBEQTheme backgroundColor], NSFontAttributeName: [UIFont systemFontOfSize:13.0 weight:UIFontWeightBold]} forState:UIControlStateSelected];
    [self.langSegment addTarget:self action:@selector(languageSegmentChanged:) forControlEvents:UIControlEventValueChanged];

    [langCard addSubview:self.langTitleLabel];
    [langCard addSubview:self.langDescLabel];
    [langCard addSubview:self.langSegment];
    [NSLayoutConstraint activateConstraints:@[
        [self.langTitleLabel.topAnchor constraintEqualToAnchor:langCard.topAnchor constant:14.0],
        [self.langTitleLabel.leadingAnchor constraintEqualToAnchor:langCard.leadingAnchor constant:14.0],
        [self.langTitleLabel.trailingAnchor constraintEqualToAnchor:langCard.trailingAnchor constant:-14.0],
        [self.langDescLabel.topAnchor constraintEqualToAnchor:self.langTitleLabel.bottomAnchor constant:4.0],
        [self.langDescLabel.leadingAnchor constraintEqualToAnchor:langCard.leadingAnchor constant:14.0],
        [self.langDescLabel.trailingAnchor constraintEqualToAnchor:langCard.trailingAnchor constant:-14.0],
        [self.langSegment.topAnchor constraintEqualToAnchor:self.langDescLabel.bottomAnchor constant:12.0],
        [self.langSegment.leadingAnchor constraintEqualToAnchor:langCard.leadingAnchor constant:14.0],
        [self.langSegment.trailingAnchor constraintEqualToAnchor:langCard.trailingAnchor constant:-14.0],
        [self.langSegment.heightAnchor constraintEqualToConstant:34.0],
        [self.langSegment.bottomAnchor constraintEqualToAnchor:langCard.bottomAnchor constant:-14.0]
    ]];
    [stack addArrangedSubview:langCard];

    // Audio Engine Card
    UIView *audioCard = [[UIView alloc] init];
    [HBEQTheme styleCardView:audioCard cornerRadius:14.0];

    self.audioSectionLabel = [[UILabel alloc] init];
    self.audioSectionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.audioSectionLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
    self.audioSectionLabel.textColor = [HBEQTheme textPrimaryColor];

    self.limiterTitleLabel = [[UILabel alloc] init];
    self.limiterTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.limiterTitleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    self.limiterTitleLabel.textColor = [HBEQTheme textPrimaryColor];

    self.limiterDescLabel = [[UILabel alloc] init];
    self.limiterDescLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.limiterDescLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightRegular];
    self.limiterDescLabel.textColor = [HBEQTheme textSecondaryColor];
    self.limiterDescLabel.numberOfLines = 0;

    self.limiterSwitch = [[UISwitch alloc] init];
    self.limiterSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.limiterSwitch.onTintColor = [HBEQTheme accentColor];
    [self.limiterSwitch addTarget:self action:@selector(limiterSwitchChanged:) forControlEvents:UIControlEventValueChanged];

    self.reloadAudioButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.reloadAudioButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.reloadAudioButton.backgroundColor = [HBEQTheme elevatedColor];
    [self.reloadAudioButton setTitleColor:[HBEQTheme secondaryAccentColor] forState:UIControlStateNormal];
    self.reloadAudioButton.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    self.reloadAudioButton.layer.cornerRadius = 10.0;
    [self.reloadAudioButton addTarget:self action:@selector(reloadAudioTapped) forControlEvents:UIControlEventTouchUpInside];

    self.restartDaemonButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.restartDaemonButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.restartDaemonButton.backgroundColor = [HBEQTheme elevatedColor];
    [self.restartDaemonButton setTitleColor:[HBEQTheme warningColor] forState:UIControlStateNormal];
    self.restartDaemonButton.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightSemibold];
    self.restartDaemonButton.layer.cornerRadius = 10.0;
    [self.restartDaemonButton addTarget:self action:@selector(restartDaemonTapped) forControlEvents:UIControlEventTouchUpInside];

    [audioCard addSubview:self.audioSectionLabel];
    [audioCard addSubview:self.limiterTitleLabel];
    [audioCard addSubview:self.limiterDescLabel];
    [audioCard addSubview:self.limiterSwitch];
    [audioCard addSubview:self.reloadAudioButton];
    [audioCard addSubview:self.restartDaemonButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.audioSectionLabel.topAnchor constraintEqualToAnchor:audioCard.topAnchor constant:14.0],
        [self.audioSectionLabel.leadingAnchor constraintEqualToAnchor:audioCard.leadingAnchor constant:14.0],

        [self.limiterTitleLabel.topAnchor constraintEqualToAnchor:self.audioSectionLabel.bottomAnchor constant:12.0],
        [self.limiterTitleLabel.leadingAnchor constraintEqualToAnchor:audioCard.leadingAnchor constant:14.0],
        [self.limiterTitleLabel.trailingAnchor constraintEqualToAnchor:self.limiterSwitch.leadingAnchor constant:-10.0],

        [self.limiterSwitch.centerYAnchor constraintEqualToAnchor:self.limiterTitleLabel.centerYAnchor],
        [self.limiterSwitch.trailingAnchor constraintEqualToAnchor:audioCard.trailingAnchor constant:-14.0],

        [self.limiterDescLabel.topAnchor constraintEqualToAnchor:self.limiterTitleLabel.bottomAnchor constant:4.0],
        [self.limiterDescLabel.leadingAnchor constraintEqualToAnchor:audioCard.leadingAnchor constant:14.0],
        [self.limiterDescLabel.trailingAnchor constraintEqualToAnchor:audioCard.trailingAnchor constant:-14.0],

        [self.reloadAudioButton.topAnchor constraintEqualToAnchor:self.limiterDescLabel.bottomAnchor constant:14.0],
        [self.reloadAudioButton.leadingAnchor constraintEqualToAnchor:audioCard.leadingAnchor constant:14.0],
        [self.reloadAudioButton.trailingAnchor constraintEqualToAnchor:audioCard.trailingAnchor constant:-14.0],
        [self.reloadAudioButton.heightAnchor constraintEqualToConstant:40.0],

        [self.restartDaemonButton.topAnchor constraintEqualToAnchor:self.reloadAudioButton.bottomAnchor constant:8.0],
        [self.restartDaemonButton.leadingAnchor constraintEqualToAnchor:audioCard.leadingAnchor constant:14.0],
        [self.restartDaemonButton.trailingAnchor constraintEqualToAnchor:audioCard.trailingAnchor constant:-14.0],
        [self.restartDaemonButton.heightAnchor constraintEqualToConstant:40.0],
        [self.restartDaemonButton.bottomAnchor constraintEqualToAnchor:audioCard.bottomAnchor constant:-14.0]
    ]];
    [stack addArrangedSubview:audioCard];

    // About Card
    UIView *aboutCard = [[UIView alloc] init];
    [HBEQTheme styleCardView:aboutCard cornerRadius:14.0];

    self.aboutSectionLabel = [[UILabel alloc] init];
    self.aboutSectionLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.aboutSectionLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightBold];
    self.aboutSectionLabel.textColor = [HBEQTheme textPrimaryColor];

    self.aboutDetailsLabel = [[UILabel alloc] init];
    self.aboutDetailsLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.aboutDetailsLabel.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];
    self.aboutDetailsLabel.textColor = [HBEQTheme textSecondaryColor];
    self.aboutDetailsLabel.numberOfLines = 0;

    [aboutCard addSubview:self.aboutSectionLabel];
    [aboutCard addSubview:self.aboutDetailsLabel];
    [NSLayoutConstraint activateConstraints:@[
        [self.aboutSectionLabel.topAnchor constraintEqualToAnchor:aboutCard.topAnchor constant:14.0],
        [self.aboutSectionLabel.leadingAnchor constraintEqualToAnchor:aboutCard.leadingAnchor constant:14.0],
        [self.aboutDetailsLabel.topAnchor constraintEqualToAnchor:self.aboutSectionLabel.bottomAnchor constant:8.0],
        [self.aboutDetailsLabel.leadingAnchor constraintEqualToAnchor:aboutCard.leadingAnchor constant:14.0],
        [self.aboutDetailsLabel.trailingAnchor constraintEqualToAnchor:aboutCard.trailingAnchor constant:-14.0],
        [self.aboutDetailsLabel.bottomAnchor constraintEqualToAnchor:aboutCard.bottomAnchor constant:-14.0]
    ]];
    [stack addArrangedSubview:aboutCard];
}

#pragma mark - Localization & Sync

- (void)applyLocalizedTexts {
    self.subtitleLabel.text = HBEQStr(@"app_subtitle");
    [self.tabSegmentedControl setTitle:HBEQStr(@"tab_eq") forSegmentAtIndex:0];
    [self.tabSegmentedControl setTitle:HBEQStr(@"tab_presets") forSegmentAtIndex:1];
    [self.tabSegmentedControl setTitle:HBEQStr(@"tab_settings") forSegmentAtIndex:2];

    self.preampTitleLabel.text = HBEQStr(@"preamp");
    [self.flatButton setTitle:HBEQStr(@"reset_flat") forState:UIControlStateNormal];

    self.inspectorBandEnableLabel.text = HBEQStr(@"band_enabled");
    self.inspectorFreqTitleLabel.text = HBEQStr(@"freq");
    self.inspectorQTitleLabel.text = HBEQStr(@"q_factor");
    self.inspectorTypeTitleLabel.text = HBEQStr(@"filter_type");
    [self.inspectorTypeSegment setTitle:HBEQStr(@"type_peaking") forSegmentAtIndex:0];
    [self.inspectorTypeSegment setTitle:HBEQStr(@"type_lowshelf") forSegmentAtIndex:1];
    [self.inspectorTypeSegment setTitle:HBEQStr(@"type_highshelf") forSegmentAtIndex:2];

    self.langTitleLabel.text = HBEQStr(@"lang_section");
    self.langDescLabel.text = HBEQStr(@"lang_desc");
    self.langSegment.selectedSegmentIndex = [[HBEQLocalizer currentLanguage] isEqualToString:@"en"] ? 1 : 0;

    self.audioSectionLabel.text = HBEQStr(@"audio_section");
    self.limiterTitleLabel.text = HBEQStr(@"limiter_title");
    self.limiterDescLabel.text = HBEQStr(@"limiter_desc");
    [self.reloadAudioButton setTitle:HBEQStr(@"reload_audio") forState:UIControlStateNormal];
    [self.restartDaemonButton setTitle:HBEQStr(@"restart_daemon") forState:UIControlStateNormal];

    self.aboutSectionLabel.text = HBEQStr(@"about_section");
    NSString *appVer = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.0.0";
    self.aboutDetailsLabel.text = [NSString stringWithFormat:
        @"%@: HoBang EQE\n%@: Hồ Lâm Bằng\n%@: %@\n%@: com.holambang.hobangeqe",
        HBEQStr(@"about_app"),
        HBEQStr(@"about_author"),
        HBEQStr(@"about_version"),
        appVer,
        HBEQStr(@"about_pkg")];

    [self syncUIFromStore];
    [self rebuildPresetsList];
}

- (NSString *)formatFrequency:(double)freq {
    if (freq >= 1000.0) {
        double khz = freq / 1000.0;
        if (fabs(khz - round(khz)) < 0.05) {
            return [NSString stringWithFormat:@"%.0fk", khz];
        }
        return [NSString stringWithFormat:@"%.1fk", khz];
    }
    return [NSString stringWithFormat:@"%.0f", freq];
}

- (void)syncUIFromStore {
    HBEQStateSpec s = [HBEQConfigStore sharedStore].state;

    // Master power pill
    if (s.enabled) {
        [self.powerButton setTitle:HBEQStr(@"status_on") forState:UIControlStateNormal];
        [self.powerButton setTitleColor:[HBEQTheme backgroundColor] forState:UIControlStateNormal];
        self.powerButton.backgroundColor = [HBEQTheme accentColor];
    } else {
        [self.powerButton setTitle:HBEQStr(@"status_off") forState:UIControlStateNormal];
        [self.powerButton setTitleColor:[HBEQTheme textSecondaryColor] forState:UIControlStateNormal];
        self.powerButton.backgroundColor = [HBEQTheme elevatedColor];
    }

    // Curve
    [self.curveView updateWithState:s selectedBand:self.selectedBandIndex];

    // Preamp
    self.preampSlider.value = (float)s.preampDb;
    self.preampValueLabel.text = [NSString stringWithFormat:@"%+.1f dB", s.preampDb];
    self.preampValueLabel.textColor = (s.preampDb > 0.0) ? [HBEQTheme warningColor] : [HBEQTheme accentColor];

    // Bands
    for (int i = 0; i < HBEQ_MAX_BANDS; ++i) {
        HBEQBandSpec b = s.bands[i];
        BOOL selected = (i == self.selectedBandIndex);
        UIView *col = self.bandColumns[i];
        col.backgroundColor = selected ? [HBEQTheme elevatedColor] : [UIColor clearColor];

        HBEQVerticalFader *fader = self.bandFaders[i];
        fader.value = b.gainDb;
        fader.bandActive = s.enabled && b.enabled;
        fader.selectedFader = selected;

        UILabel *gLbl = self.bandGainLabels[i];
        gLbl.text = [NSString stringWithFormat:@"%+.1f", b.gainDb];
        gLbl.textColor = selected ? [HBEQTheme secondaryAccentColor] : (b.enabled ? [HBEQTheme textPrimaryColor] : [HBEQTheme textSecondaryColor]);

        UILabel *fLbl = self.bandFreqLabels[i];
        fLbl.text = [self formatFrequency:b.freq];
        fLbl.textColor = selected ? [HBEQTheme secondaryAccentColor] : [HBEQTheme textSecondaryColor];
    }

    // Inspector
    if (self.selectedBandIndex >= 0 && self.selectedBandIndex < s.bandCount) {
        HBEQBandSpec b = s.bands[self.selectedBandIndex];
        self.inspectorHeaderLabel.text = [NSString stringWithFormat:@"%@ #%ld (%@ Hz)",
            HBEQStr(@"band_inspector"),
            (long)(self.selectedBandIndex + 1),
            [self formatFrequency:b.freq]];
        self.inspectorBandSwitch.on = b.enabled;
        self.inspectorFreqSlider.value = (float)log10(HBEQClamp(b.freq, 20.0, 20000.0));
        self.inspectorFreqValueLabel.text = [NSString stringWithFormat:@"%.0f Hz", b.freq];
        self.inspectorQSlider.value = (float)HBEQClamp(b.q, 0.3, 8.0);
        self.inspectorQValueLabel.text = [NSString stringWithFormat:@"%.2f", b.q];
        self.inspectorTypeSegment.selectedSegmentIndex = (NSInteger)b.type;
    }

    // Limiter
    self.limiterSwitch.on = s.limiterEnabled;
}

#pragma mark - Actions

- (void)switchToTab:(NSInteger)index {
    self.activeTabIndex = index;
    self.eqPageScrollView.hidden = (index != 0);
    self.presetsPageScrollView.hidden = (index != 1);
    self.settingsPageScrollView.hidden = (index != 2);
}

- (void)tabChanged:(UISegmentedControl *)sender {
    [self switchToTab:sender.selectedSegmentIndex];
    if (sender.selectedSegmentIndex == 1) {
        [self rebuildPresetsList];
    }
}

- (void)toggleMasterPower {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    s.enabled = !s.enabled;
    store.state = s;
    [store saveAndNotify:YES];
    [self syncUIFromStore];
}

- (void)preampSliderChanged:(UISlider *)slider {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    double val = round(slider.value * 10.0) / 10.0;
    if (fabs(val) < 0.2) val = 0.0;
    s.preampDb = val;
    store.state = s;
    store.activePresetId = nil;
    [store saveAndNotify:YES];
    [self syncUIFromStore];
}

- (void)resetFlatTapped {
    [[HBEQConfigStore sharedStore] resetToFlat];
    [self syncUIFromStore];
    [self rebuildPresetsList];
}

- (void)bandColumnTapped:(UITapGestureRecognizer *)tap {
    self.selectedBandIndex = tap.view.tag;
    [self syncUIFromStore];
}

- (void)bandFaderChanged:(HBEQVerticalFader *)fader {
    self.selectedBandIndex = fader.tag;
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    if (fader.tag >= 0 && fader.tag < s.bandCount) {
        s.bands[fader.tag].gainDb = fader.value;
        store.state = s;
        store.activePresetId = nil;
        [store saveAndNotify:YES];
        [self syncUIFromStore];
    }
}

- (void)inspectorBandSwitchChanged:(UISwitch *)sw {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    if (self.selectedBandIndex < s.bandCount) {
        s.bands[self.selectedBandIndex].enabled = sw.isOn;
        store.state = s;
        store.activePresetId = nil;
        [store saveAndNotify:YES];
        [self syncUIFromStore];
    }
}

- (void)inspectorFreqChanged:(UISlider *)slider {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    if (self.selectedBandIndex < s.bandCount) {
        double freq = round(pow(10.0, slider.value));
        s.bands[self.selectedBandIndex].freq = HBEQClamp(freq, 20.0, 20000.0);
        store.state = s;
        store.activePresetId = nil;
        [store saveAndNotify:YES];
        [self syncUIFromStore];
    }
}

- (void)inspectorQChanged:(UISlider *)slider {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    if (self.selectedBandIndex < s.bandCount) {
        s.bands[self.selectedBandIndex].q = round(slider.value * 100.0) / 100.0;
        store.state = s;
        store.activePresetId = nil;
        [store saveAndNotify:YES];
        [self syncUIFromStore];
    }
}

- (void)inspectorTypeChanged:(UISegmentedControl *)seg {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    if (self.selectedBandIndex < s.bandCount) {
        s.bands[self.selectedBandIndex].type = (HBEQFilterType)seg.selectedSegmentIndex;
        store.state = s;
        store.activePresetId = nil;
        [store saveAndNotify:YES];
        [self syncUIFromStore];
    }
}

- (void)presetCardTapped:(UIButton *)sender {
    NSString *pid = sender.accessibilityValue;
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    for (HBEQPreset *p in store.builtInPresets) {
        if ([p.presetId isEqualToString:pid]) {
            [store applyPreset:p];
            [self syncUIFromStore];
            [self rebuildPresetsList];
            return;
        }
    }
    for (HBEQPreset *p in store.customPresets) {
        if ([p.presetId isEqualToString:pid]) {
            [store applyPreset:p];
            [self syncUIFromStore];
            [self rebuildPresetsList];
            return;
        }
    }
}

- (void)promptSavePreset {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:HBEQStr(@"save_preset_title")
                                                                   message:HBEQStr(@"save_preset_msg")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = HBEQStr(@"preset_placeholder");
    }];
    [alert addAction:[UIAlertAction actionWithTitle:HBEQStr(@"cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:HBEQStr(@"save") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        NSString *name = alert.textFields.firstObject.text;
        if (name.length > 0) {
            [[HBEQConfigStore sharedStore] saveCustomPresetWithName:name];
            [weakSelf rebuildPresetsList];
        }
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)deleteCustomPresetTapped:(UIButton *)sender {
    [[HBEQConfigStore sharedStore] deleteCustomPresetAtIndex:(NSUInteger)sender.tag];
    [self rebuildPresetsList];
}

- (void)languageSegmentChanged:(UISegmentedControl *)sender {
    NSString *lang = (sender.selectedSegmentIndex == 1) ? @"en" : @"vi";
    [HBEQLocalizer setLanguage:lang];
}

- (void)limiterSwitchChanged:(UISwitch *)sender {
    HBEQConfigStore *store = [HBEQConfigStore sharedStore];
    HBEQStateSpec s = store.state;
    s.limiterEnabled = sender.isOn;
    store.state = s;
    [store saveAndNotify:YES];
    [self syncUIFromStore];
}

- (void)reloadAudioTapped {
    [[HBEQConfigStore sharedStore] saveAndNotify:YES];
    [self showSimpleAlert:HBEQStr(@"reload_ok")];
}

- (void)restartDaemonTapped {
    [[HBEQConfigStore sharedStore] restartAudioDaemons];
    [self showSimpleAlert:HBEQStr(@"restart_msg")];
}

- (void)showSimpleAlert:(NSString *)msg {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"HoBang EQE"
                                                                   message:msg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:HBEQStr(@"ok") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
