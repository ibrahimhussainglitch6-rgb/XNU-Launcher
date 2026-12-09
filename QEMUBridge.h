#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface QEMUBridge : NSObject
+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
               onFrameUpdated:(void (^ _Nullable)(UIImage *frame))frameHandler
                 onCompletion:(void (^)(int exitCode))completion;
+ (void)sendTerminalInput:(NSString *)command;
+ (void)sendTouchAtNormalizedPoint:(CGPoint)point isPressed:(BOOL)pressed;
@end

NS_ASSUME_NONNULL_END
