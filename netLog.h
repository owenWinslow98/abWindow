#import <Foundation/Foundation.h>

void NetLog(NSString *message);

#define NETLOG(fmt, ...) \
    NetLog([NSString stringWithFormat:@"[%s:%d] " fmt, \
    __FILE__, __LINE__, ##__VA_ARGS__])