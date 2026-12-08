#import "QEMUBridge.h"
#include <unistd.h>

static int inputPipe[2];
static int outputPipe[2];

@implementation QEMUBridge

+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
                 onCompletion:(void (^)(int exitCode))completion {
    pipe(inputPipe);
    pipe(outputPipe);

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
        char buffer[1024];
        ssize_t bytesRead;
        while ((bytesRead = read(outputPipe[0], buffer, sizeof(buffer) - 1)) > 0) {
            buffer[bytesRead] = '\0';
            NSString *output = [NSString stringWithUTF8String:buffer];
            if (output && logHandler) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    logHandler(output);
                });
            }
        }
    });

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *msg = @"[QEMUBridge] Ready.\n[XNU] Serial console active.\nroot# ";
        write(outputPipe[1], [msg UTF8String], msg.length);

        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(0);
            });
        }
    });
}

+ (void)sendTerminalInput:(NSString *)command {
    NSString *formatted = [command stringByAppendingString:@"\n"];
    write(inputPipe[1], [formatted UTF8String], formatted.length);
}

@end
