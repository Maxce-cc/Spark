#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface SparkNetworkBridge : NSObject

+ (instancetype)shared;

// Synchronous & Async HTTP (sUNC request / http_request)
- (void)performRequest:(NSDictionary *)options completion:(void (^)(NSDictionary *response))completion;

// CommonCrypto helpers (sUNC crypt.*)
+ (NSString *)base64Encode:(NSData *)data;
+ (nullable NSData *)base64Decode:(NSString *)b64;
+ (NSString *)hashData:(NSData *)data algorithm:(NSString *)algorithm;
+ (nullable NSData *)aesEncrypt:(NSData *)data key:(NSData *)key iv:(NSData *)iv encrypt:(BOOL)encrypt;
+ (NSData *)randomBytes:(NSUInteger)count;

// Online Script Hub fetchers
- (void)fetchScriptBlox:(NSString *)query completion:(void (^)(NSArray<NSDictionary *> *items, NSError * _Nullable error))completion;
- (void)fetchRscripts:(NSString *)query completion:(void (^)(NSArray<NSDictionary *> *items, NSError * _Nullable error))completion;

@end

NS_ASSUME_NONNULL_END
