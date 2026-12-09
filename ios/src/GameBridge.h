#import <Foundation/Foundation.h>
#import <QuartzCore/CAMetalLayer.h>

NS_ASSUME_NONNULL_BEGIN
@interface NFSGameBridge : NSObject
+ (BOOL)startGameAtURL:(NSURL*)url documentsURL:(NSURL*)documents layer:(CAMetalLayer*)layer error:(NSError**)error NS_SWIFT_NAME(start(game:documents:layer:));
+ (void)resizeWidth:(uint32_t)width height:(uint32_t)height;
+ (void)setActive:(BOOL)active;
+ (void)setTouchButtons:(uint32_t)buttons leftX:(float)lx leftY:(float)ly rightX:(float)rx rightY:(float)ry brake:(float)brake throttle:(float)throttle;
+ (NSString*)logPath;
@end
NS_ASSUME_NONNULL_END
