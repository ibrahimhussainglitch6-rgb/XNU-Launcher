#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface QEMUBridge : NSObject
+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
                 onCompletion:(void (^)(int exitCode))completion;
+ (void)sendTerminalInput:(NSString *)command;
@end

NS_ASSUME_NONNULL_END
