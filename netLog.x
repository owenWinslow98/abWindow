#import <Foundation/Foundation.h>

static NSString * const kNetLogURL = @"http://192.168.1.111:9981/log";

static dispatch_queue_t NetLogQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{
        queue = dispatch_queue_create("com.mxtweak.netlog", DISPATCH_QUEUE_SERIAL);
    });

    return queue;
}

// 发送日志到 HTTP Server
void NetLog(NSString *message) {
    if (!message || message.length == 0) return;

    // 本地也保留一份日志
    NSLog(@"[MyTweak] %@", message);

    dispatch_async(NetLogQueue(), ^{
        NSURL *url = [NSURL URLWithString:kNetLogURL];

        NSMutableURLRequest *request =
            [NSMutableURLRequest requestWithURL:url
                                    cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                timeoutInterval:5.0];

        request.HTTPMethod = @"POST";
        [request setValue:@"text/plain; charset=utf-8"
       forHTTPHeaderField:@"Content-Type"];

        NSData *body = [message dataUsingEncoding:NSUTF8StringEncoding];
        request.HTTPBody = body;

        NSURLSessionDataTask *task =
        [[NSURLSession sharedSession]
            dataTaskWithRequest:request
            completionHandler:^(NSData *data,
                                NSURLResponse *response,
                                NSError *error) {
                if (error) {
                    NSLog(@"[MyTweak] NetLog failed: %@", error);
                }
            }];

        [task resume];
    });
}