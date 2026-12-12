#import "mxController.h"
#import "mxView.h"
#import "mxSocket.h"
#import "netLog.h"

static const NSTimeInterval kPollIntervalSeconds = 5.0;

@interface MXController ()

@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) MXView *floatingView;
@property (nonatomic, strong) NSTimer *pollTimer;

// MARK: - 本地状态

@property (nonatomic, assign) BOOL isConnect;
@property (nonatomic, assign) BOOL isWorking;

@property (nonatomic, copy) NSArray<NSDictionary *> *taskList;

@property (nonatomic, copy, nullable) NSString *currentTaskId;

- (void)startPollingStates;
- (void)stopPollingStates;
- (void)pollStatesFromTool;

@end

@implementation MXController

+ (instancetype)sharedInstance {
    static MXController *instance = nil;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{
        instance = [[MXController alloc] init];
    });

    return instance;
}

- (instancetype)init {
    self = [super init];

    if (self) {
        _isConnect = NO;
        _isWorking = NO;
        _taskList = @[];
        _currentTaskId = nil;
    }

    return self;
}

- (void)dealloc {
    [self stopPollingStates];
}

#pragma mark - 启动悬浮窗

- (void)start {

    if (self.window) {
        return;
    }

    NETLOG(@"Setting up floating panel");

    CGRect frame = CGRectMake(0, 0, 100, 44);

    // 获取当前活动 UIWindowScene
    UIWindowScene *activeScene = nil;

    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {

        if ([scene isKindOfClass:[UIWindowScene class]] &&
            scene.activationState == UISceneActivationStateForegroundActive) {

            activeScene = (UIWindowScene *)scene;
            break;
        }
    }

    if (!activeScene) {

        for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {

            if ([scene isKindOfClass:[UIWindowScene class]]) {
                activeScene = (UIWindowScene *)scene;
                break;
            }
        }
    }

    UIWindow *win = activeScene
        ? [[UIWindow alloc] initWithWindowScene:activeScene]
        : [[UIWindow alloc] initWithFrame:frame];

    win.frame = frame;
    win.windowLevel = UIWindowLevelAlert + 1;
    win.backgroundColor = UIColor.clearColor;

    UIViewController *rootVC = [[UIViewController alloc] init];
    rootVC.view.backgroundColor = UIColor.clearColor;

    win.rootViewController = rootVC;

    // 创建悬浮 UI
    MXView *floatingView = [[MXView alloc] init];

    floatingView.translatesAutoresizingMaskIntoConstraints = NO;

    [rootVC.view addSubview:floatingView];

    [NSLayoutConstraint activateConstraints:@[
        [floatingView.centerXAnchor constraintEqualToAnchor:rootVC.view.centerXAnchor],
        [floatingView.centerYAnchor constraintEqualToAnchor:rootVC.view.centerYAnchor],
        [floatingView.widthAnchor constraintEqualToConstant:100],
        [floatingView.heightAnchor constraintEqualToConstant:44],
    ]];

    // 播放按钮
    __weak typeof(self) weakSelf = self;

    floatingView.onPlayClick = ^{
        __strong typeof(weakSelf) strongSelf = weakSelf;
        if (!strongSelf) return;

        if (strongSelf.isWorking) {
            NSString *taskId = strongSelf.currentTaskId;
            if (taskId.length == 0) {
                NETLOG(@"currentTaskId is nil, skip shutdown");
                return;
            }
            NSString *stopCmd = [NSString stringWithFormat:@"shutdown_task%@", taskId];
            NETLOG(@"shutdown task");
            MXSendSocketCommand(stopCmd, ^(NSString * _Nullable responseText) {
                __strong typeof(weakSelf) innerSelf = weakSelf;
                if (!innerSelf) return;

                dispatch_async(dispatch_get_main_queue(), ^{
                    [innerSelf pollStatesFromTool];
                });
            });
        }
    };
    floatingView.syncState = ^{
        __strong typeof(weakSelf) innerSelf = weakSelf;
        if (!innerSelf) return;

        if ([NSThread isMainThread]) {
            [innerSelf pollStatesFromTool];
        } else {
            dispatch_async(dispatch_get_main_queue(), ^{
                __strong typeof(weakSelf) mainSelf = weakSelf;
                if (mainSelf) {
                    [mainSelf pollStatesFromTool];
                }
            });
        }
    };

    // 初始连接状态：红色
    [floatingView updateConnectStatus:NO];

    win.hidden = NO;

    self.window = win;
    self.floatingView = floatingView;

    // 启动轮询
    [self startPollingStates];
}

#pragma mark - 状态轮询

- (void)startPollingStates {

    [self stopPollingStates];

    // 立即获取一次
    [self pollStatesFromTool];

    self.pollTimer = [NSTimer timerWithTimeInterval:kPollIntervalSeconds
                                             target:self
                                           selector:@selector(pollStatesFromTool)
                                           userInfo:nil
                                            repeats:YES];

    [[NSRunLoop mainRunLoop] addTimer:self.pollTimer
                              forMode:NSRunLoopCommonModes];
}

- (void)stopPollingStates {

    if (self.pollTimer) {
        [self.pollTimer invalidate];
        self.pollTimer = nil;
    }
}

#pragma mark - 获取工具状态

- (void)pollStatesFromTool {

    __weak typeof(self) weakSelf = self;

    MXSendSocketCommand(@"get_states", ^(NSString * _Nullable responseText) {

        __strong typeof(weakSelf) strongSelf = weakSelf;

        if (!strongSelf) {
            return;
        }

        // 默认状态
        BOOL isConnect = NO;
        BOOL isWorking = NO;
        NSArray *taskList = @[];
        NSString *currentTaskId = nil;

        // 有响应时解析 JSON
        if (responseText.length > 0) {

            NSData *data = [responseText dataUsingEncoding:NSUTF8StringEncoding];
            if (data) {

                NSError *error = nil;

                id state = [NSJSONSerialization JSONObjectWithData:data
                                                           options:0
                                                             error:&error];

                if ([state isKindOfClass:[NSDictionary class]]) {

                    id connectValue = state[@"isConnect"];
                    id workingValue = state[@"isWorking"];
                    id taskListValue = state[@"TaskList"];
                    id currentTaskValue = state[@"currentTaskId"];

                    if ([connectValue respondsToSelector:@selector(boolValue)]) {
                        isConnect = [connectValue boolValue];
                    }

                    if ([workingValue respondsToSelector:@selector(boolValue)]) {
                        isWorking = [workingValue boolValue];
                    }

                    if ([taskListValue isKindOfClass:[NSArray class]]) {
                        taskList = taskListValue;
                    }

                    if ([currentTaskValue isKindOfClass:[NSString class]]) {
                        currentTaskId = currentTaskValue;
                    }
                }
            }
        }

        // 保存本地状态
        strongSelf.isConnect = isConnect;
        strongSelf.isWorking = isWorking;
        strongSelf.taskList = taskList;
        strongSelf.currentTaskId = currentTaskId;

        // 更新 UI
        dispatch_async(dispatch_get_main_queue(), ^{
            [strongSelf.floatingView updateConnectStatus:isConnect];
            [strongSelf.floatingView updateWorkingStatus:isWorking];
            [strongSelf.floatingView updateTaskList:taskList];
        });
    });
}

@end