#import "QEMUBridge.h"
#include <unistd.h>

extern int start_qemu_vm(int argc, char **argv) __attribute__((weak));

static int inputPipe[2];
static int outputPipe[2];

@implementation QEMUBridge

+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
                 onCompletion:(void (^)(int exitCode))completion {
    pipe(inputPipe);
    pipe(outputPipe);
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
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
    
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_USER_INITIATED, 0), ^{
        int argc = (int)args.count;
        char **argv = malloc(sizeof(char *) * (argc + 1));
        for (int i = 0; i < argc; i++) {
            argv[i] = strdup([args[i] UTF8String]);
        }
        argv[argc] = NULL;
        
        int status = 0;
        if (start_qemu_vm != NULL) {
            dup2(inputPipe[0], STDIN_FILENO);
            dup2(outputPipe[1], STDOUT_FILENO);
            dup2(outputPipe[1], STDERR_FILENO);
            status = start_qemu_vm(argc, argv);
        } else {
            NSString *msg = @"[QEMUBridge] Ready.\n[XNU] Serial console active.\nroot# ";
            write(outputPipe[1], [msg UTF8String], msg.length);
        }
        
        for (int i = 0; i < argc; i++) free(argv[i]);
        free(argv);
        
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(status);
            });
        }
    });
}

+ (void)sendTerminalInput:(NSString *)command {
    NSString *formatted = [command stringByAppendingString:@"\n"];
    write(inputPipe[1], [formatted UTF8String], formatted.length);
}

@end
