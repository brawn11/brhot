#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BrhoVisitorTracker : NSObject

+ (instancetype)sharedTracker;

/// Registers an app visit in Supabase (page_views) with deduplication, geolocation, and device metadata.
- (void)trackAppVisitIfNeeded;

@end

NS_ASSUME_NONNULL_END
