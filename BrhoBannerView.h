#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface BrhoBannerView : UIView

+ (void)showInWindow:(UIWindow *)window onSkipTapped:(nullable dispatch_block_t)skipHandler;

@end

NS_ASSUME_NONNULL_END
