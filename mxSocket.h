#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 发送 Unix Domain Socket 命令
/// @param command 命令内容
/// @param completion 主线程回调，失败返回 nil
void MXSendSocketCommand(
    NSString *command,
    void (^completion)(NSString * _Nullable responseText)
);

NS_ASSUME_NONNULL_END