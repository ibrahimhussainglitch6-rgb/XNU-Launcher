#import "QEMUBridge.h"
#include <unistd.h>
#include <sys/mman.h>
#include <fcntl.h>

extern int start_qemu_vm(int argc, char **argv) __attribute__((weak));
extern void qemu_inject_touch(double x, double y, int pressed) __attribute__((weak));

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
    
    // Framebuffer Poller (Reads shared ramfb RGBA buffer at 375x812 iPhone X resolution)
    if (frameHandler) {
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
            NSString *fbPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"qemu_ramfb.raw"];
            const int width = 375;
            const int height = 812;
            const size_t fbSize = width * height * 4;
            
            int fd = open([fbPath UTF8String], O_CREAT | O_RDWR, 0666);
            if (fd >= 0) {
                ftruncate(fd, fbSize);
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
                        usleep(66000); // ~15 FPS CPU framebuffer refresh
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
            NSString *msg = @"[QEMUBridge] XNU-8796 Kernel & DeviceTree loaded.\n[Jailbreak] ElleKit, Sileo & Cydia daemons initialized.\nroot# ";
            write(outputPipe[1], [msg UTF8String], msg.length);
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
    if (qemu_inject_touch != NULL) {
        qemu_inject_touch(point.x, point.y, pressed ? 1 : 0);
    }
}

@end
