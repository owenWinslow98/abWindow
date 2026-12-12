#import "mxSocket.h"
#import "netLog.h"

#include <sys/socket.h>
#include <sys/un.h>
#include <sys/time.h>
#include <unistd.h>
#include <string.h>
#include <errno.h>

static const char *kMXSocketPath = "/tmp/.sys_card_ctl.sock";

// MARK: - Socket 发送

void MXSendSocketCommand(
    NSString *command,
    void (^completion)(NSString * _Nullable responseText)
) {

    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        // 1. 创建 Socket
        int fd = socket(AF_UNIX, SOCK_STREAM, 0);

        if (fd < 0) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil);
            });
            return;
        }

        // 2. 设置超时时间
        struct timeval tv;
        tv.tv_sec = 1;
        tv.tv_usec = 500000;

        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));

        // 3. 配置 Unix Socket 地址
        struct sockaddr_un addr;
        memset(&addr, 0, sizeof(addr));

        addr.sun_family = AF_UNIX;

        strncpy(
            addr.sun_path,
            kMXSocketPath,
            sizeof(addr.sun_path) - 1
        );

        // 4. 连接 Socket
        if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
            close(fd);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (completion) completion(nil);
            });

            return;
        }
        // 5. 发送命令
        NSString *payload = [command hasSuffix:@"\n"]
            ? command
            : [command stringByAppendingString:@"\n"];

        const char *req = [payload UTF8String];
        size_t reqLen = strlen(req);
        size_t totalWritten = 0;

        while (totalWritten < reqLen) {

            ssize_t written = write(
                fd,
                req + totalWritten,
                reqLen - totalWritten
            );

            if (written < 0) {
                if (errno == EINTR) continue;
                close(fd);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (completion) completion(nil);
                });
                return;
            }

            if (written == 0) {
                close(fd);

                dispatch_async(dispatch_get_main_queue(), ^{
                    if (completion) completion(nil);
                });

                return;
            }

            totalWritten += (size_t)written;
        }
        // 6. 接收响应
        char buf[4096] = {0};

        ssize_t n = read(fd, buf, sizeof(buf) - 1);

        close(fd);

        // 7. 转换响应
        NSString *result = nil;

        if (n > 0) {

            result = [[NSString alloc]
                initWithBytes:buf
                       length:(NSUInteger)n
                     encoding:NSUTF8StringEncoding];

            if (result) {
                result = [result stringByTrimmingCharactersInSet:
                    [NSCharacterSet newlineCharacterSet]];
            }
        }
        // 8. 主线程回调
        dispatch_async(dispatch_get_main_queue(), ^{
            if (completion) {
                completion(result);
            }
        });

    });
}