#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SparkDrawingType) {
    SparkDrawingTypeLine = 0,
    SparkDrawingTypeText = 1,
    SparkDrawingTypeSquare = 2,
    SparkDrawingTypeCircle = 3,
    SparkDrawingTypeTriangle = 4,
    SparkDrawingTypeQuad = 5,
};

@interface SparkDrawingObject : NSObject
@property (nonatomic, assign) NSUInteger objectId;
@property (nonatomic, assign) SparkDrawingType type;
@property (nonatomic, assign) BOOL visible;
@property (nonatomic, assign) NSInteger zIndex;
@property (nonatomic, assign) CGFloat transparency;
@property (nonatomic, strong) UIColor *color;
@property (nonatomic, assign) CGFloat thickness;
@property (nonatomic, assign) BOOL filled;

// Geometry
@property (nonatomic, assign) CGPoint fromPoint;
@property (nonatomic, assign) CGPoint toPoint;
@property (nonatomic, assign) CGPoint position;
@property (nonatomic, assign) CGSize size;
@property (nonatomic, assign) CGFloat radius;
@property (nonatomic, assign) NSInteger numSides;
@property (nonatomic, assign) CGPoint pointA;
@property (nonatomic, assign) CGPoint pointB;
@property (nonatomic, assign) CGPoint pointC;
@property (nonatomic, assign) CGPoint pointD;

// Text
@property (nonatomic, copy) NSString *text;
@property (nonatomic, assign) CGFloat textSize;
@property (nonatomic, assign) BOOL centerText;
@property (nonatomic, assign) BOOL outlineText;
@end

@interface SparkDrawingOverlay : NSObject

+ (instancetype)shared;

- (void)attachToSceneIfNeeded;
- (NSUInteger)createObjectOfType:(SparkDrawingType)type;
- (nullable SparkDrawingObject *)objectForId:(NSUInteger)objectId;
- (void)commitUpdateForId:(NSUInteger)objectId;
- (void)removeObjectId:(NSUInteger)objectId;
- (void)clearAll;

@end

NS_ASSUME_NONNULL_END
