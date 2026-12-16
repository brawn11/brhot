#import "BrhoVisitorTracker.h"
#import <UIKit/UIKit.h>
#import <sys/utsname.h>

static NSString * const kSupabaseURL = @"https://kgshrqcaeiafqljhggvy.supabase.co";
static NSString * const kSupabaseAnonKey = @"sb_publishable_CmnyYl9EZE21dDZynTj33g_HQ15z_6B";
static NSTimeInterval const kVisitCooldownSeconds = 300.0; // 5 minutes deduplication
static NSTimeInterval const kGeoCacheSeconds = 21600.0;    // 6 hours geolocation cache

@interface BrhoVisitorTracker ()
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, assign) BOOL isRequestInFlight;
@end

@implementation BrhoVisitorTracker

+ (instancetype)sharedTracker {
    static BrhoVisitorTracker *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[BrhoVisitorTracker alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *config = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        config.timeoutIntervalForRequest = 8.0;
        config.timeoutIntervalForResource = 12.0;
        _session = [NSURLSession sessionWithConfiguration:config];
    }
    return self;
}

- (void)setFlightState:(BOOL)inFlight {
    @synchronized (self) {
        self.isRequestInFlight = inFlight;
    }
}

- (BOOL)beginFlightIfIdle {
    @synchronized (self) {
        if (self.isRequestInFlight) {
            return NO;
        }
        self.isRequestInFlight = YES;
        return YES;
    }
}

- (NSString *)persistentDeviceSessionID {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *key = @"brho_vip_analytics_sid";
    NSString *existing = [defaults stringForKey:key];
    if (existing.length > 0) {
        return existing;
    }

    NSString *vendorID = [[[UIDevice currentDevice] identifierForVendor] UUIDString];
    NSString *newSID = (vendorID.length > 0) ? vendorID : [[NSUUID UUID] UUIDString];
    [defaults setObject:newSID forKey:key];
    [defaults synchronize];
    return newSID;
}

- (NSString *)hardwareModelIdentifier {
    struct utsname systemInfo;
    uname(&systemInfo);
    return [NSString stringWithCString:systemInfo.machine encoding:NSUTF8StringEncoding] ?: @"iOS Device";
}

- (NSString *)humanReadableDeviceModel {
    NSString *code = [self hardwareModelIdentifier];
    NSDictionary<NSString *, NSString *> *map = @{
        @"iPhone10,1": @"iPhone 8",
        @"iPhone10,4": @"iPhone 8",
        @"iPhone10,2": @"iPhone 8 Plus",
        @"iPhone10,5": @"iPhone 8 Plus",
        @"iPhone10,3": @"iPhone X",
        @"iPhone10,6": @"iPhone X",
        @"iPhone11,2": @"iPhone XS",
        @"iPhone11,4": @"iPhone XS Max",
        @"iPhone11,6": @"iPhone XS Max",
        @"iPhone11,8": @"iPhone XR",
        @"iPhone12,1": @"iPhone 11",
        @"iPhone12,3": @"iPhone 11 Pro",
        @"iPhone12,5": @"iPhone 11 Pro Max",
        @"iPhone12,8": @"iPhone SE (2nd)",
        @"iPhone13,1": @"iPhone 12 mini",
        @"iPhone13,2": @"iPhone 12",
        @"iPhone13,3": @"iPhone 12 Pro",
        @"iPhone13,4": @"iPhone 12 Pro Max",
        @"iPhone14,2": @"iPhone 13 Pro",
        @"iPhone14,3": @"iPhone 13 Pro Max",
        @"iPhone14,4": @"iPhone 13 mini",
        @"iPhone14,5": @"iPhone 13",
        @"iPhone14,6": @"iPhone SE (3rd)",
        @"iPhone14,7": @"iPhone 14",
        @"iPhone14,8": @"iPhone 14 Plus",
        @"iPhone15,2": @"iPhone 14 Pro",
        @"iPhone15,3": @"iPhone 14 Pro Max",
        @"iPhone15,4": @"iPhone 15",
        @"iPhone15,5": @"iPhone 15 Plus",
        @"iPhone16,1": @"iPhone 15 Pro",
        @"iPhone16,2": @"iPhone 15 Pro Max",
        @"iPhone17,1": @"iPhone 16 Pro",
        @"iPhone17,2": @"iPhone 16 Pro Max",
        @"iPhone17,3": @"iPhone 16",
        @"iPhone17,4": @"iPhone 16 Plus",
        @"iPhone17,5": @"iPhone 16e"
    };
    return map[code] ?: code;
}

- (NSString *)deviceTypeArabic {
    if ([[UIDevice currentDevice] userInterfaceIdiom] == UIUserInterfaceIdiomPad) {
        return @"آيباد";
    }
    return @"آيفون";
}

- (NSString *)formattedPagePath {
    NSBundle *mainBundle = [NSBundle mainBundle];
    NSString *bundleID = mainBundle.bundleIdentifier ?: @"unknown.bundle";
    NSString *appName = [mainBundle objectForInfoDictionaryKey:@"CFBundleDisplayName"];
    if (appName.length == 0) {
        appName = [mainBundle objectForInfoDictionaryKey:@"CFBundleName"] ?: bundleID;
    }
    return [NSString stringWithFormat:@"/app/%@ (%@)", appName, bundleID];
}

- (NSString *)formattedClientDetails {
    NSBundle *mainBundle = [NSBundle mainBundle];
    NSString *appVersion = [mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"1.0";
    NSString *model = [self humanReadableDeviceModel];
    NSString *iosVer = [[UIDevice currentDevice] systemVersion] ?: @"";
    return [NSString stringWithFormat:@"%@ • iOS %@ • v%@", model, iosVer, appVersion];
}

- (void)trackAppVisitIfNeeded {
    NSString *bundleID = [[NSBundle mainBundle] bundleIdentifier] ?: @"unknown.bundle";
    NSString *cooldownKey = [NSString stringWithFormat:@"brho_vip_last_visit_%@", bundleID];
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];

    NSTimeInterval lastVisit = [defaults doubleForKey:cooldownKey];
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (lastVisit > 0 && (now - lastVisit) < kVisitCooldownSeconds) {
        return;
    }

    if (![self beginFlightIfIdle]) {
        return;
    }

    [self resolveGeoLocationWithCompletion:^(NSString *country, NSString *city) {
        [self sendVisitPayloadWithCountry:country city:city cooldownKey:cooldownKey];
    }];
}

- (void)resolveGeoLocationWithCompletion:(void (^)(NSString *country, NSString *city))completion {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSTimeInterval cachedAt = [defaults doubleForKey:@"brho_vip_geo_ts"];
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];

    NSString *cachedCountry = [defaults stringForKey:@"brho_vip_geo_country"];
    NSString *cachedCity = [defaults stringForKey:@"brho_vip_geo_city"];

    if (cachedCountry.length > 0 && cachedCity.length > 0 && (now - cachedAt) < kGeoCacheSeconds) {
        completion(cachedCountry, cachedCity);
        return;
    }

    NSURL *primaryURL = [NSURL URLWithString:@"https://ipapi.co/json/"];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:primaryURL];
    [req setValue:@"BrhoTweak-iOS/2.2.1" forHTTPHeaderField:@"User-Agent"];
    [req setValue:@"application/json" forHTTPHeaderField:@"Accept"];

    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *httpRes = (NSHTTPURLResponse *)response;
        if (!error && httpRes.statusCode == 200 && data.length > 0) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]] && !json[@"error"]) {
                NSString *country = [json[@"country_name"] isKindOfClass:[NSString class]] ? json[@"country_name"] : @"غير معروف";
                NSString *city = [json[@"city"] isKindOfClass:[NSString class]] ? json[@"city"] : @"غير معروف";
                [self cacheGeoCountry:country city:city];
                completion(country, city);
                return;
            }
        }

        NSURL *fallbackURL = [NSURL URLWithString:@"https://ipwho.is/"];
        NSMutableURLRequest *fallbackReq = [NSMutableURLRequest requestWithURL:fallbackURL];
        [fallbackReq setValue:@"BrhoTweak-iOS/2.2.1" forHTTPHeaderField:@"User-Agent"];

        [[self.session dataTaskWithRequest:fallbackReq completionHandler:^(NSData *fbData, NSURLResponse *fbResp, NSError *fbErr) {
            NSHTTPURLResponse *fbHttp = (NSHTTPURLResponse *)fbResp;
            if (!fbErr && fbHttp.statusCode == 200 && fbData.length > 0) {
                NSDictionary *fbJson = [NSJSONSerialization JSONObjectWithData:fbData options:0 error:nil];
                if ([fbJson isKindOfClass:[NSDictionary class]] && [fbJson[@"success"] boolValue]) {
                    NSString *country = [fbJson[@"country"] isKindOfClass:[NSString class]] ? fbJson[@"country"] : @"غير معروف";
                    NSString *city = [fbJson[@"city"] isKindOfClass:[NSString class]] ? fbJson[@"city"] : @"غير معروف";
                    [self cacheGeoCountry:country city:city];
                    completion(country, city);
                    return;
                }
            }
            completion(@"غير معروف", @"غير معروف");
        }] resume];
    }] resume];
}

- (void)cacheGeoCountry:(NSString *)country city:(NSString *)city {
    if ([country isEqualToString:@"غير معروف"]) return;
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    [defaults setObject:country forKey:@"brho_vip_geo_country"];
    [defaults setObject:city forKey:@"brho_vip_geo_city"];
    [defaults setDouble:[[NSDate date] timeIntervalSince1970] forKey:@"brho_vip_geo_ts"];
    [defaults synchronize];
}

- (void)sendVisitPayloadWithCountry:(NSString *)country
                               city:(NSString *)city
                        cooldownKey:(NSString *)cooldownKey {
    NSString *endpoint = [NSString stringWithFormat:@"%@/rest/v1/page_views", kSupabaseURL];
    NSURL *url = [NSURL URLWithString:endpoint];
    if (!url) {
        [self setFlightState:NO];
        return;
    }

    NSDictionary *payload = @{
        @"page_path": [self formattedPagePath],
        @"referrer": @"BrhoTweak iOS (BRHO VIP)",
        @"country": country ?: @"غير معروف",
        @"city": city ?: @"غير معروف",
        @"device_type": [self deviceTypeArabic],
        @"browser": [self formattedClientDetails],
        @"session_id": [self persistentDeviceSessionID]
    };

    NSError *jsonError = nil;
    NSData *bodyData = [NSJSONSerialization dataWithJSONObject:payload options:0 error:&jsonError];
    if (jsonError || !bodyData) {
        [self setFlightState:NO];
        return;
    }

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"POST";
    request.HTTPBody = bodyData;
    [request setValue:kSupabaseAnonKey forHTTPHeaderField:@"apikey"];
    [request setValue:[NSString stringWithFormat:@"Bearer %@", kSupabaseAnonKey] forHTTPHeaderField:@"Authorization"];
    [request setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [request setValue:@"return=minimal" forHTTPHeaderField:@"Prefer"];

    [[self.session dataTaskWithRequest:request completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        [self setFlightState:NO];
        NSHTTPURLResponse *httpResponse = (NSHTTPURLResponse *)response;
        if (!error && httpResponse.statusCode >= 200 && httpResponse.statusCode < 300) {
            NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
            [defaults setDouble:[[NSDate date] timeIntervalSince1970] forKey:cooldownKey];
            [defaults synchronize];
        }
    }] resume];
}

@end
