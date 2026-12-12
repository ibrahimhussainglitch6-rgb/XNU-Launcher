#import "QEMUBridge.h"
#include <errno.h>

@implementation QEMUBridge

+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
               onFrameUpdated:(void (^ _Nullable)(UIImage *frame))frameHandler
                 onCompletion:(void (^)(int exitCode))completion {
    (void)args;
    (void)frameHandler;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (logHandler) {
            logHandler(
                @"[XNU Launcher] No XNU-compatible virtualization engine is bundled. "
                 "The configured Kernarium runtime supports Linux/Android guests, "
                 "not iOS/XNU.\n"
            );
        }
        if (completion) {
            completion(ENOTSUP);
        }
    });
}

+ (void)sendTerminalInput:(NSString *)command {
    (void)command;
}

+ (void)sendTouchAtNormalizedPoint:(CGPoint)point isPressed:(BOOL)pressed {
    (void)point;
    (void)pressed;
}

@end
