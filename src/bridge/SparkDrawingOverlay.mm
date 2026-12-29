#import "SparkDrawingOverlay.h"

@interface SparkPassthroughWindow : UIWindow
@end

@implementation SparkPassthroughWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return nil; // Always pass touches through to Roblox
}
@end

@implementation SparkDrawingObject
- (instancetype)init {
    self = [super init];
    if (self) {
        _visible = NO;
        _zIndex = 0;
        _transparency = 1.0;
        _color = [UIColor whiteColor];
        _thickness = 1.5;
        _filled = NO;
        _numSides = 32;
        _text = @"";
        _textSize = 13.0;
    }
    return self;
}
@end

@interface SparkDrawingOverlay ()
@property (nonatomic, strong) SparkPassthroughWindow *overlayWindow;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, SparkDrawingObject *> *objects;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, CALayer *> *layers;
@property (nonatomic, assign) NSUInteger nextId;
@end

@implementation SparkDrawingOverlay

+ (instancetype)shared {
    static SparkDrawingOverlay *instance;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[SparkDrawingOverlay alloc] init];
    });
    return instance;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _objects = [NSMutableDictionary dictionary];
        _layers = [NSMutableDictionary dictionary];
        _nextId = 1;
    }
    return self;
}

- (void)attachToSceneIfNeeded {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.overlayWindow) return;
        UIWindowScene *activeScene = nil;
        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
            if ([scene isKindOfClass:[UIWindowScene class]] && scene.activationState == UISceneActivationStateForegroundActive) {
                activeScene = (UIWindowScene *)scene;
                break;
            }
        }
        if (activeScene) {
            self.overlayWindow = [[SparkPassthroughWindow alloc] initWithWindowScene:activeScene];
        } else {
            self.overlayWindow = [[SparkPassthroughWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
        }
        self.overlayWindow.windowLevel = UIWindowLevelAlert - 10;
        self.overlayWindow.backgroundColor = [UIColor clearColor];
        self.overlayWindow.userInteractionEnabled = NO;
        self.overlayWindow.rootViewController = [UIViewController new];
        self.overlayWindow.rootViewController.view.backgroundColor = [UIColor clearColor];
        self.overlayWindow.hidden = NO;
    });
}

- (NSUInteger)createObjectOfType:(SparkDrawingType)type {
    @synchronized (self) {
        NSUInteger oid = self.nextId++;
        SparkDrawingObject *obj = [SparkDrawingObject new];
        obj.objectId = oid;
        obj.type = type;
        self.objects[@(oid)] = obj;
        return oid;
    }
}

- (nullable SparkDrawingObject *)objectForId:(NSUInteger)objectId {
    @synchronized (self) {
        return self.objects[@(objectId)];
    }
}

- (void)commitUpdateForId:(NSUInteger)objectId {
    SparkDrawingObject *obj = [self objectForId:objectId];
    if (!obj) return;

    dispatch_async(dispatch_get_main_queue(), ^{
        [self attachToSceneIfNeeded];
        UIView *host = self.overlayWindow.rootViewController.view;
        if (!host) return;

        CALayer *layer = self.layers[@(objectId)];
        if (!layer) {
            if (obj.type == SparkDrawingTypeText) {
                CATextLayer *tl = [CATextLayer layer];
                tl.contentsScale = [UIScreen mainScreen].scale;
                layer = tl;
            } else {
                layer = [CAShapeLayer layer];
            }
            self.layers[@(objectId)] = layer;
            [host.layer addSublayer:layer];
        }

        [CATransaction begin];
        [CATransaction setDisableActions:YES];
        layer.hidden = !obj.visible;
        layer.opacity = (float)obj.transparency;
        layer.zPosition = (CGFloat)obj.zIndex;

        if (obj.type == SparkDrawingTypeText && [layer isKindOfClass:[CATextLayer class]]) {
            CATextLayer *tl = (CATextLayer *)layer;
            tl.string = obj.text;
            tl.fontSize = obj.textSize;
            tl.foregroundColor = obj.color.CGColor;
            tl.alignmentMode = obj.centerText ? kCAAlignmentCenter : kCAAlignmentLeft;
            CGSize measured = [obj.text sizeWithAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:obj.textSize]}];
            CGFloat x = obj.centerText ? (obj.position.x - measured.width * 0.5) : obj.position.x;
            tl.frame = CGRectMake(x, obj.position.y, measured.width + 8, measured.height + 4);
        } else if ([layer isKindOfClass:[CAShapeLayer class]]) {
            CAShapeLayer *sl = (CAShapeLayer *)layer;
            UIBezierPath *path = [UIBezierPath bezierPath];
            switch (obj.type) {
                case SparkDrawingTypeLine:
                    [path moveToPoint:obj.fromPoint];
                    [path addLineToPoint:obj.toPoint];
                    break;
                case SparkDrawingTypeSquare:
                    path = [UIBezierPath bezierPathWithRect:CGRectMake(obj.position.x, obj.position.y, obj.size.width, obj.size.height)];
                    break;
                case SparkDrawingTypeCircle:
                    path = [UIBezierPath bezierPathWithArcCenter:obj.position radius:obj.radius startAngle:0 endAngle:M_PI * 2 clockwise:YES];
                    break;
                case SparkDrawingTypeTriangle:
                    [path moveToPoint:obj.pointA];
                    [path addLineToPoint:obj.pointB];
                    [path addLineToPoint:obj.pointC];
                    [path closePath];
                    break;
                case SparkDrawingTypeQuad:
                    [path moveToPoint:obj.pointA];
                    [path addLineToPoint:obj.pointB];
                    [path addLineToPoint:obj.pointC];
                    [path addLineToPoint:obj.pointD];
                    [path closePath];
                    break;
                default:
                    break;
            }
            sl.path = path.CGPath;
            sl.lineWidth = obj.thickness;
            sl.strokeColor = obj.color.CGColor;
            sl.fillColor = obj.filled ? obj.color.CGColor : [UIColor clearColor].CGColor;
        }
        [CATransaction commit];
    });
}

- (void)removeObjectId:(NSUInteger)objectId {
    @synchronized (self) {
        [self.objects removeObjectForKey:@(objectId)];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        CALayer *layer = self.layers[@(objectId)];
        [layer removeFromSuperlayer];
        [self.layers removeObjectForKey:@(objectId)];
    });
}

- (void)clearAll {
    @synchronized (self) {
        [self.objects removeAllObjects];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        for (CALayer *layer in self.layers.allValues) {
            [layer removeFromSuperlayer];
        }
        [self.layers removeAllObjects];
    });
}

@end
