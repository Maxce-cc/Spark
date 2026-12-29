#import "SparkNetworkBridge.h"
#import <CommonCrypto/CommonCrypto.h>
#import <Security/Security.h>

@implementation SparkNetworkBridge

+ (instancetype)shared {
    static SparkNetworkBridge *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkNetworkBridge alloc] init];
    });
    return instance;
}

- (void)performRequest:(NSDictionary *)options completion:(void (^)(NSDictionary *response))completion {
    NSString *urlString = options[@"Url"] ?: options[@"url"];
    NSURL *url = urlString ? [NSURL URLWithString:urlString] : nil;
    if (!url) {
        completion(@{@"Success": @NO, @"StatusCode": @0, @"StatusMessage": @"Invalid URL", @"Body": @"", @"Headers": @{}});
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = [options[@"Method"] ?: @"GET" uppercaseString];
    req.timeoutInterval = 20.0;

    NSDictionary *headers = options[@"Headers"];
    if ([headers isKindOfClass:[NSDictionary class]]) {
        [headers enumerateKeysAndObjectsUsingBlock:^(id key, id obj, BOOL *stop) {
            [req setValue:[NSString stringWithFormat:@"%@", obj] forHTTPHeaderField:[NSString stringWithFormat:@"%@", key]];
        }];
    }
    if (![req valueForHTTPHeaderField:@"User-Agent"]) {
        [req setValue:@"Spark/1.0 (iOS)" forHTTPHeaderField:@"User-Agent"];
    }

    NSString *body = options[@"Body"];
    if ([body isKindOfClass:[NSString class]]) {
        req.HTTPBody = [body dataUsingEncoding:NSUTF8StringEncoding];
    }

    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        NSHTTPURLResponse *httpResp = [resp isKindOfClass:[NSHTTPURLResponse class]] ? (NSHTTPURLResponse *)resp : nil;
        NSInteger code = httpResp ? httpResp.statusCode : 0;
        NSString *bodyStr = data ? ([[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding] ?: @"") : @"";
        NSDictionary *respHeaders = httpResp.allHeaderFields ?: @{};
        BOOL ok = (err == nil && code >= 200 && code < 400);
        NSString *msg = err ? err.localizedDescription : [NSHTTPURLResponse localizedStringForStatusCode:code];

        completion(@{
            @"Success": @(ok),
            @"StatusCode": @(code),
            @"StatusMessage": msg ?: @"",
            @"Headers": respHeaders,
            @"Body": bodyStr
        });
    }] resume];
}

+ (NSString *)base64Encode:(NSData *)data {
    return [data base64EncodedStringWithOptions:0] ?: @"";
}

+ (nullable NSData *)base64Decode:(NSString *)b64 {
    return [[NSData alloc] initWithBase64EncodedString:b64 options:NSDataBase64DecodingIgnoreUnknownCharacters];
}

+ (NSString *)hashData:(NSData *)data algorithm:(NSString *)algorithm {
    NSString *alg = [algorithm lowercaseString];
    unsigned char digest[CC_SHA512_DIGEST_LENGTH];
    size_t len = 0;

    if ([alg isEqualToString:@"md5"]) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        CC_MD5(data.bytes, (CC_LONG)data.length, digest);
#pragma clang diagnostic pop
        len = CC_MD5_DIGEST_LENGTH;
    } else if ([alg isEqualToString:@"sha1"]) {
        CC_SHA1(data.bytes, (CC_LONG)data.length, digest);
        len = CC_SHA1_DIGEST_LENGTH;
    } else if ([alg isEqualToString:@"sha256"]) {
        CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
        len = CC_SHA256_DIGEST_LENGTH;
    } else if ([alg isEqualToString:@"sha384"]) {
        CC_SHA384(data.bytes, (CC_LONG)data.length, digest);
        len = CC_SHA384_DIGEST_LENGTH;
    } else {
        CC_SHA512(data.bytes, (CC_LONG)data.length, digest);
        len = CC_SHA512_DIGEST_LENGTH;
    }

    NSMutableString *hex = [NSMutableString stringWithCapacity:len * 2];
    for (size_t i = 0; i < len; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return hex;
}

+ (nullable NSData *)aesEncrypt:(NSData *)data key:(NSData *)key iv:(NSData *)iv encrypt:(BOOL)encrypt {
    if (key.length != kCCKeySizeAES128 && key.length != kCCKeySizeAES192 && key.length != kCCKeySizeAES256) {
        return nil;
    }
    size_t outLength = 0;
    NSMutableData *outData = [NSMutableData dataWithLength:data.length + kCCBlockSizeAES128];
    CCCryptorStatus status = CCCrypt(
        encrypt ? kCCEncrypt : kCCDecrypt,
        kCCAlgorithmAES,
        kCCOptionPKCS7Padding,
        key.bytes, key.length,
        iv.length >= kCCBlockSizeAES128 ? iv.bytes : NULL,
        data.bytes, data.length,
        outData.mutableBytes, outData.length,
        &outLength
    );
    if (status != kCCSuccess) return nil;
    outData.length = outLength;
    return outData;
}

+ (NSData *)randomBytes:(NSUInteger)count {
    NSMutableData *data = [NSMutableData dataWithLength:count];
    (void)SecRandomCopyBytes(kSecRandomDefault, count, data.mutableBytes);
    return data;
}

- (void)fetchScriptBlox:(NSString *)query completion:(void (^)(NSArray<NSDictionary *> *items, NSError * _Nullable error))completion {
    NSString *encoded = [query stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] ?: @"";
    NSString *endpoint = encoded.length
        ? [NSString stringWithFormat:@"https://scriptblox.com/api/script/search?q=%@&mode=free&max=20", encoded]
        : @"https://scriptblox.com/api/script/fetch?mode=free&max=20";

    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:endpoint]];
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err || !data) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], err); });
            return;
        }
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *raw = json[@"result"][@"scripts"];
        NSMutableArray *out = [NSMutableArray array];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (NSDictionary *s in raw) {
                if (![s isKindOfClass:[NSDictionary class]]) continue;
                [out addObject:@{
                    @"id": s[@"_id"] ?: [[NSUUID UUID] UUIDString],
                    @"title": s[@"title"] ?: @"Untitled Script",
                    @"source": @"ScriptBlox",
                    @"desc": s[@"game"][@"name"] ?: @"Universal",
                    @"script": s[@"script"] ?: @""
                }];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(out, nil); });
    }] resume];
}

- (void)fetchRscripts:(NSString *)query completion:(void (^)(NSArray<NSDictionary *> *items, NSError * _Nullable error))completion {
    NSString *encoded = [query stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] ?: @"";
    NSString *endpoint = encoded.length
        ? [NSString stringWithFormat:@"https://rscripts.net/api/v2/scripts?q=%@&page=1", encoded]
        : @"https://rscripts.net/api/v2/scripts?page=1";

    NSURLRequest *req = [NSURLRequest requestWithURL:[NSURL URLWithString:endpoint]];
    [[[NSURLSession sharedSession] dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        if (err || !data) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], err); });
            return;
        }
        NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
        NSArray *raw = json[@"scripts"];
        NSMutableArray *out = [NSMutableArray array];
        if ([raw isKindOfClass:[NSArray class]]) {
            for (NSDictionary *s in raw) {
                if (![s isKindOfClass:[NSDictionary class]]) continue;
                NSString *rawUrl = s[@"rawScript"] ?: @"";
                NSString *code = rawUrl.length
                    ? [NSString stringWithFormat:@"loadstring(game:HttpGet(\"%@\"))()", rawUrl]
                    : (s[@"script"] ?: @"");
                [out addObject:@{
                    @"id": s[@"_id"] ?: [[NSUUID UUID] UUIDString],
                    @"title": s[@"title"] ?: @"Untitled Script",
                    @"source": @"Rscripts",
                    @"desc": s[@"game"][@"title"] ?: @"Universal",
                    @"script": code
                }];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(out, nil); });
    }] resume];
}

@end
