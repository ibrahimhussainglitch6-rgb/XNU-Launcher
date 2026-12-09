#import "QEMUBridge.h"
#include <unistd.h>
#include <sys/mman.h>
#include <fcntl.h>
#include <stdlib.h>
#include <string.h>

// The QEMU engine is an optional external dependency. weak_import keeps the
// launcher buildable without that engine and lets us report its absence at runtime.
extern int start_qemu_vm(int argc, char **argv) __attribute__((weak_import));
extern void qemu_inject_touch(double x, double y, int pressed) __attribute__((weak_import));

static int inputPipe[2];
static int outputPipe[2];
static BOOL vmRunning = NO;

@implementation QEMUBridge

+ (void)launchVMWithArguments:(NSArray<NSString *> *)args
                  onLogOutput:(void (^)(NSString *logLine))logHandler
               onFrameUpdated:(void (^ _Nullable)(UIImage *frame))frameHandler
                 onCompletion:(void (^)(int exitCode))completion {
    if (pipe(inputPipe) != 0 || pipe(outputPipe) != 0) {
        if (logHandler) {
            logHandler(@"[QEMUBridge] Failed to create VM input/output pipes.\n");
        }
        if (completion) {
            completion(-1);
        }
        return;
    }
    vmRunning = YES;
    
    // Serial Console Reader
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
    
    // Framebuffer Poller (Reads shared ramfb RGBA buffer at 375x812 resolution)
    if (frameHandler) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
            NSString *fbPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"qemu_ramfb.raw"];
            const int width = 375;
            const int height = 812;
            const size_t fbSize = width * height * 4;
            
            int fd = open([fbPath UTF8String], O_CREAT | O_RDWR, 0666);
            if (fd >= 0) {
                ftruncate(fd, (off_t)fbSize);
                uint8_t *fbMem = mmap(NULL, fbSize, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
                if (fbMem != MAP_FAILED) {
                    CGColorSpaceRef colorSpace = CGColorSpaceCreateDeviceRGB();
                    while (vmRunning) {
                        CGContextRef ctx = CGBitmapContextCreate(fbMem, width, height, 8, width * 4, colorSpace, kCGImageAlphaNoneSkipLast | kCGBitmapByteOrder32Big);
                        if (ctx) {
                            CGImageRef cgImg = CGBitmapContextCreateImage(ctx);
                            if (cgImg) {
                                UIImage *uiImg = [UIImage imageWithCGImage:cgImg];
                                CGImageRelease(cgImg);
                                dispatch_async(dispatch_get_main_queue(), ^{
                                    frameHandler(uiImg);
                                });
                            }
                            CGContextRelease(ctx);
                        }
                        usleep(66000); // ~15 FPS framebuffer refresh
                    }
                    CGColorSpaceRelease(colorSpace);
                    munmap(fbMem, fbSize);
                }
                close(fd);
            }
        });
    }
    
    // QEMU Engine Thread
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (start_qemu_vm == NULL) {
            const char *message = "[QEMUBridge] QEMU engine is not linked into this app. Add a compatible iOS ARM64 QEMU library exporting start_qemu_vm before launching a VM.\n";
            write(outputPipe[1], message, strlen(message));
            vmRunning = NO;
            close(inputPipe[0]);
            close(inputPipe[1]);
            close(outputPipe[1]);
            if (completion) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    completion(-1);
                });
            }
            return;
        }

        int argc = (int)args.count;
        char **argv = calloc((size_t)argc + 1, sizeof(char *));
        if (argv == NULL) {
            const char *message = "[QEMUBridge] Failed to allocate QEMU arguments.\n";
            write(outputPipe[1], message, strlen(message));
            vmRunning = NO;
            if (completion) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    completion(-1);
                });
            }
            return;
        }
        
        for (int i = 0; i < argc; i++) {
            argv[i] = strdup([args[i] UTF8String]);
            if (argv[i] == NULL) {
                for (int j = 0; j < i; j++) free(argv[j]);
                free(argv);
                const char *message = "[QEMUBridge] Failed to copy QEMU arguments.\n";
                write(outputPipe[1], message, strlen(message));
                vmRunning = NO;
                if (completion) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        completion(-1);
                    });
                }
                return;
            }
        }
        argv[argc] = NULL;
        
        dup2(inputPipe[0], STDIN_FILENO);
        dup2(outputPipe[1], STDOUT_FILENO);
        dup2(outputPipe[1], STDERR_FILENO);
        int status = start_qemu_vm(argc, argv);
        
        vmRunning = NO;
        for (int i = 0; i < argc; i++) {
            free(argv[i]);
        }
        free(argv);
        close(inputPipe[0]);
        close(inputPipe[1]);
        close(outputPipe[1]);
        
        if (completion) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(status);
            });
        }
    });
}

+ (void)sendTerminalInput:(NSString *)command {
    if (inputPipe[1] < 0) return;
    NSString *formatted = [command stringByAppendingString:@"\n"];
    write(inputPipe[1], [formatted UTF8String], formatted.length);
}

+ (void)sendTouchAtNormalizedPoint:(CGPoint)point isPressed:(BOOL)pressed {
    if (qemu_inject_touch != NULL) {
        qemu_inject_touch(point.x, point.y, pressed ? 1 : 0);
    }
}

@end
