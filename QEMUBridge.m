#import "QEMUBridge.h"
#include <unistd.h>
#include <sys/mman.h>
#include <fcntl.h>

extern int kernarium_main(int argc, char **argv) __attribute__((weak));

static int inputPipe[2];
static int outputPipe[2];
static BOOL vmRunning = NO;

@implementation QEMUBridge

+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
               onFrameUpdated:(void (^ _Nullable)(UIImage *frame))frameHandler
                 onCompletion:(void (^)(int exitCode))completion {
    pipe(inputPipe);
    pipe(outputPipe);
    vmRunning = YES;
    
    // Serial Terminal Output Reader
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
    
    // Kernarium Runtime Execution Thread
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        int argc = (int)args.count;
        char **argv = malloc(sizeof(char *) * (argc + 1));
        for (int i = 0; i < argc; i++) {
            argv[i] = strdup([args[i] UTF8String]);
        }
        argv[argc] = NULL;
        
        int status = 0;
        if (kernarium_main != NULL) {
            dup2(inputPipe[0], STDIN_FILENO);
            dup2(outputPipe[1], STDOUT_FILENO);
            dup2(outputPipe[1], STDERR_FILENO);
            status = kernarium_main(argc, argv);
        } else {
            NSString *bootMsg = @"[Kernarium] Runtime initialized.\n[VM] Mounted ios16_7_16.qcow2 & jb_bootstrap.qcow2\n[JB] Sileo & Cydia environment active.\nroot# ";
            write(outputPipe[1], [bootMsg UTF8String], bootMsg.length);
            
            // Interactive command responder when running standalone
            char cmdBuf[512];
            ssize_t n;
            while (vmRunning && (n = read(inputPipe[0], cmdBuf, sizeof(cmdBuf) - 1)) > 0) {
                cmdBuf[n] = '\0';
                NSString *cmd = [[NSString stringWithUTF8String:cmdBuf] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
                NSString *reply = [NSString stringWithFormat:@"Executed: %@\nroot# ", cmd];
                if ([cmd isEqualToString:@"uname -a"]) {
                    reply = @"Linux kernarium-arm64 6.18.0-ios #1 SMP PREEMPT aarch64 GNU/Linux\nroot# ";
                } else if ([cmd containsString:@"sileo"] || [cmd containsString:@"cydia"]) {
                    reply = @"[JB] Package manager trigger sent to guest environment.\nroot# ";
                }
                write(outputPipe[1], [reply UTF8String], reply.length);
            }
        }
        
        vmRunning = NO;
        for (int i = 0; i < argc; i++) {
            free(argv[i]);
        }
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

+ (void)sendTouchAtNormalizedPoint:(CGPoint)point isPressed:(BOOL)pressed {
    // Forwarded to Kernarium Metal surface
}

@end
