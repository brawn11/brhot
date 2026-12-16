#import "BrhoBannerView.h"
#import <QuartzCore/QuartzCore.h>

@interface BrhoBannerView ()
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) CAGradientLayer *gradientLayer;
@property (nonatomic, strong) CAShapeLayer *borderLayer;
@property (nonatomic, copy, nullable) dispatch_block_t skipHandler;
@end

@implementation BrhoBannerView

+ (void)showInWindow:(UIWindow *)window onSkipTapped:(nullable dispatch_block_t)skipHandler {
    if (!window) return;

    for (UIView *sub in window.subviews) {
        if ([sub isKindOfClass:[BrhoBannerView class]]) {
            [window bringSubviewToFront:sub];
            return;
        }
    }

    BrhoBannerView *banner = [[BrhoBannerView alloc] initWithFrame:window.bounds];
    banner.skipHandler = skipHandler;
    [window addSubview:banner];
    [window bringSubviewToFront:banner];
    [banner animateIn];
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        self.userInteractionEnabled = YES;
        [self setupBackdrop];
        [self setupUI];
    }
    return self;
}

- (void)setupBackdrop {
    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleDark];
    UIVisualEffectView *blurView = [[UIVisualEffectView alloc] initWithEffect:blur];
    blurView.frame = self.bounds;
    blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self addSubview:blurView];
}

- (void)setupUI {
    CGFloat cardWidth = MIN(self.bounds.size.width - 36.0, 350.0);
    CGFloat cardHeight = 304.0;

    self.cardView = [[UIView alloc] initWithFrame:CGRectMake((self.bounds.size.width - cardWidth) / 2.0,
                                                             (self.bounds.size.height - cardHeight) / 2.0,
                                                             cardWidth,
                                                             cardHeight)];
    self.cardView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin |
                                     UIViewAutoresizingFlexibleRightMargin |
                                     UIViewAutoresizingFlexibleTopMargin |
                                     UIViewAutoresizingFlexibleBottomMargin;
    self.cardView.layer.cornerRadius = 26.0;
    self.cardView.clipsToBounds = YES;
    [self addSubview:self.cardView];

    // Luxury dark gradient background
    self.gradientLayer = [CAGradientLayer layer];
    self.gradientLayer.frame = self.cardView.bounds;
    self.gradientLayer.colors = @[
        (id)[UIColor colorWithRed:0.07 green:0.08 blue:0.13 alpha:0.98].CGColor,
        (id)[UIColor colorWithRed:0.14 green:0.10 blue:0.24 alpha:0.98].CGColor,
        (id)[UIColor colorWithRed:0.05 green:0.06 blue:0.10 alpha:0.98].CGColor
    ];
    self.gradientLayer.startPoint = CGPointMake(0.0, 0.0);
    self.gradientLayer.endPoint = CGPointMake(1.0, 1.0);
    [self.cardView.layer insertSublayer:self.gradientLayer atIndex:0];

    // Glowing gold border
    self.borderLayer = [CAShapeLayer layer];
    self.borderLayer.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.cardView.bounds, 1.5, 1.5)
                                                       cornerRadius:25.0].CGPath;
    self.borderLayer.fillColor = [UIColor clearColor].CGColor;
    self.borderLayer.strokeColor = [UIColor colorWithRed:0.96 green:0.76 blue:0.26 alpha:0.90].CGColor;
    self.borderLayer.lineWidth = 2.0;
    [self.cardView.layer addSublayer:self.borderLayer];

    CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"lineWidth"];
    pulse.fromValue = @1.5;
    pulse.toValue = @3.2;
    pulse.duration = 1.4;
    pulse.autoreverses = YES;
    pulse.repeatCount = HUGE_VALF;
    [self.borderLayer addAnimation:pulse forKey:@"borderPulse"];

    [self setupStarParticles];

    // VIP Badge: BRHO VIP
    UIView *badgePill = [[UIView alloc] initWithFrame:CGRectMake((cardWidth - 130.0) / 2.0, 22, 130.0, 30.0)];
    badgePill.backgroundColor = [UIColor colorWithRed:0.96 green:0.76 blue:0.26 alpha:0.16];
    badgePill.layer.cornerRadius = 15.0;
    badgePill.layer.borderWidth = 1.0;
    badgePill.layer.borderColor = [UIColor colorWithRed:0.96 green:0.76 blue:0.26 alpha:0.65].CGColor;
    [self.cardView addSubview:badgePill];

    UILabel *badgeLabel = [[UILabel alloc] initWithFrame:badgePill.bounds];
    badgeLabel.text = @"✦ BRHO VIP ✦";
    badgeLabel.textAlignment = NSTextAlignmentCenter;
    badgeLabel.font = [UIFont boldSystemFontOfSize:13.0];
    badgeLabel.textColor = [UIColor colorWithRed:1.0 green:0.84 blue:0.35 alpha:1.0];
    [badgePill addSubview:badgeLabel];

    // Main Welcome Title
    UILabel *welcomeLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, 62, cardWidth - 32, 54)];
    welcomeLabel.text = @"اهلا بك ( تم فتح جميع المزايا )\nBRHO VIP";
    welcomeLabel.numberOfLines = 2;
    welcomeLabel.textAlignment = NSTextAlignmentCenter;
    welcomeLabel.font = [UIFont boldSystemFontOfSize:18.5];
    welcomeLabel.textColor = [UIColor whiteColor];
    welcomeLabel.adjustsFontSizeToFitWidth = YES;
    welcomeLabel.minimumScaleFactor = 0.75;
    [self.cardView addSubview:welcomeLabel];

    // First Button: Telegram Channel Invite
    UIButton *telegramBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    telegramBtn.frame = CGRectMake(20, 130, cardWidth - 40, 64);
    telegramBtn.backgroundColor = [UIColor colorWithRed:0.13 green:0.62 blue:0.96 alpha:1.0];
    telegramBtn.layer.cornerRadius = 14.0;
    telegramBtn.titleLabel.numberOfLines = 2;
    telegramBtn.titleLabel.textAlignment = NSTextAlignmentCenter;
    telegramBtn.titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
    telegramBtn.titleLabel.font = [UIFont boldSystemFontOfSize:13.5];
    telegramBtn.titleLabel.adjustsFontSizeToFitWidth = YES;
    telegramBtn.titleLabel.minimumScaleFactor = 0.75;
    [telegramBtn setTitle:@"عند الاستفسار او حدوث مشكلة او طرح فكرة؟\n( اشترك بالقناة لكل جديد )" forState:UIControlStateNormal];
    [telegramBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    [telegramBtn setTitleColor:[[UIColor whiteColor] colorWithAlphaComponent:0.75] forState:UIControlStateHighlighted];
    [telegramBtn addTarget:self action:@selector(openTelegram) forControlEvents:UIControlEventTouchUpInside];
    [self.cardView addSubview:telegramBtn];

    // Divider line
    UIView *divider = [[UIView alloc] initWithFrame:CGRectMake(34, 210, cardWidth - 68, 1.0)];
    divider.backgroundColor = [[UIColor whiteColor] colorWithAlphaComponent:0.12];
    [self.cardView addSubview:divider];

    // Second Button: Skip (تخطي)
    UIButton *skipBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    skipBtn.frame = CGRectMake(20, 226, cardWidth - 40, 48);
    skipBtn.backgroundColor = [UIColor colorWithRed:0.44 green:0.28 blue:0.90 alpha:1.0];
    skipBtn.layer.cornerRadius = 14.0;
    [skipBtn setTitle:@"تخطي" forState:UIControlStateNormal];
    [skipBtn setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    skipBtn.titleLabel.font = [UIFont boldSystemFontOfSize:17.0];
    [skipBtn addTarget:self action:@selector(handleSkipTapped) forControlEvents:UIControlEventTouchUpInside];
    [self.cardView addSubview:skipBtn];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.cardView) {
        self.gradientLayer.frame = self.cardView.bounds;
        self.borderLayer.path = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(self.cardView.bounds, 1.5, 1.5)
                                                           cornerRadius:25.0].CGPath;
    }
}

- (void)setupStarParticles {
    CAEmitterLayer *emitter = [CAEmitterLayer layer];
    emitter.emitterPosition = CGPointMake(self.cardView.bounds.size.width / 2.0, 0);
    emitter.emitterShape = kCAEmitterLayerLine;
    emitter.emitterSize = CGSizeMake(self.cardView.bounds.size.width, 1.0);

    CAEmitterCell *cell = [CAEmitterCell emitterCell];
    cell.birthRate = 4.0;
    cell.lifetime = 4.0;
    cell.velocity = 18.0;
    cell.velocityRange = 10.0;
    cell.emissionLongitude = M_PI;
    cell.scale = 0.08;
    cell.scaleRange = 0.04;
    cell.alphaSpeed = -0.2;
    cell.color = [[UIColor colorWithRed:1.0 green:0.88 blue:0.45 alpha:0.65] CGColor];

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(12, 12), NO, 0);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetFillColorWithColor(ctx, [UIColor whiteColor].CGColor);
    CGContextFillEllipseInRect(ctx, CGRectMake(0, 0, 12, 12));
    UIImage *dotImage = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();

    cell.contents = (id)dotImage.CGImage;
    emitter.emitterCells = @[cell];
    [self.cardView.layer insertSublayer:emitter above:self.gradientLayer];
}

- (void)animateIn {
    self.alpha = 0.0;
    self.cardView.transform = CGAffineTransformMakeScale(0.86, 0.86);
    [UIView animateWithDuration:0.32
                          delay:0
         usingSpringWithDamping:0.78
          initialSpringVelocity:0.6
                        options:UIViewAnimationOptionCurveEaseOut
                     animations:^{
        self.alpha = 1.0;
        self.cardView.transform = CGAffineTransformIdentity;
    } completion:nil];
}

- (void)openTelegram {
    UIApplication *app = [UIApplication sharedApplication];
    NSURL *tgInviteURL = [NSURL URLWithString:@"tg://join?invite=9R6AdlJ26cNlZWFk"];
    NSURL *tgWebURL = [NSURL URLWithString:@"https://t.me/+9R6AdlJ26cNlZWFk"];

    [app openURL:tgInviteURL options:@{} completionHandler:^(BOOL success) {
        if (!success) {
            [app openURL:tgWebURL options:@{} completionHandler:nil];
        }
    }];
}

- (void)handleSkipTapped {
    dispatch_block_t handler = self.skipHandler;
    [UIView animateWithDuration:0.20 animations:^{
        self.alpha = 0.0;
        self.cardView.transform = CGAffineTransformMakeScale(0.92, 0.92);
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
        if (handler) {
            handler();
        }
    }];
}

@end
