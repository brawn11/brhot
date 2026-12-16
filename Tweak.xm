#import <UIKit/UIKit.h>
#import "BrhoBannerView.h"
#import "BrhoVisitorTracker.h"

static BOOL gBannerShownThisLaunch = NO;

static BOOL BrhoIsEligibleUserApp(void) {
    NSBundle *mainBundle = [NSBundle mainBundle];
    NSString *bundlePath = mainBundle.bundlePath ?: @"";
    if (![bundlePath hasSuffix:@".app"]) {
        return NO;
    }

    NSString *bundleID = mainBundle.bundleIdentifier ?: @"";
    if (bundleID.length == 0) {
        return NO;
    }

    NSArray<NSString *> *excludedPrefixes = @[
        @"com.apple.springboard",
        @"com.apple.backboardd",
        @"com.apple.Sharing",
        @"com.apple.Spotlight",
        @"com.apple.InCallService",
        @"com.apple.ScreenshotServicesService",
        @"com.apple.CoreAuthUI",
        @"com.apple.SafariViewService"
    ];

    for (NSString *prefix in excludedPrefixes) {
        if ([bundleID hasPrefix:prefix]) {
            return NO;
        }
    }

    return YES;
}

static UIWindow *BrhoActiveKeyWindow(void) {
    UIApplication *app = [UIApplication sharedApplication];
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in app.connectedScenes) {
            if (scene.activationState == UISceneActivationStateForegroundActive &&
                [scene isKindOfClass:[UIWindowScene class]]) {
                UIWindowScene *windowScene = (UIWindowScene *)scene;
                for (UIWindow *window in windowScene.windows) {
                    if (window.isKeyWindow && !window.hidden) {
                        return window;
                    }
                }
                for (UIWindow *window in windowScene.windows) {
                    if (!window.hidden && window.windowLevel == UIWindowLevelNormal) {
                        return window;
                    }
                }
                if (windowScene.windows.firstObject) {
                    return windowScene.windows.firstObject;
                }
            }
        }
    }

#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    UIWindow *legacyKey = app.keyWindow;
    if (legacyKey) return legacyKey;
    return app.windows.firstObject;
#pragma clang diagnostic pop
}

static void BrhoPresentWelcomeBannerWithRetry(NSInteger attempt) {
    if (gBannerShownThisLaunch) return;

    UIWindow *window = BrhoActiveKeyWindow();
    if (window) {
        gBannerShownThisLaunch = YES;
        [BrhoBannerView showInWindow:window onSkipTapped:nil];
    } else if (attempt < 4) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BrhoPresentWelcomeBannerWithRetry(attempt + 1);
        });
    }
}

static void BrhoHandleAppBecameActive(void) {
    if (!BrhoIsEligibleUserApp()) return;

    // 1. Silently register visit in Supabase (with 5-minute cooldown)
    [[BrhoVisitorTracker sharedTracker] trackAppVisitIfNeeded];

    // 2. Show welcome banner once per cold app launch
    if (!gBannerShownThisLaunch) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BrhoPresentWelcomeBannerWithRetry(0);
        });
    }
}

%ctor {
    @autoreleasepool {
        if (!BrhoIsEligibleUserApp()) return;

        [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                          object:nil
                                                           queue:[NSOperationQueue mainQueue]
                                                      usingBlock:^(NSNotification * _Nonnull note) {
            BrhoHandleAppBecameActive();
        }];
    }
}
