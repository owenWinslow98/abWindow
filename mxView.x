#import "mxView.h"
#import "netLog.h"
#import "mxSocket.h"
@implementation MXView {
    UIButton *_playBtn;
    UIButton *_optionsBtn;
    UIVisualEffectView *_blurView;
    UIWindow *_alertWindow;
    NSArray<NSDictionary *> *_taskList;
    NSString *_currentTaskId;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        [self setupUI];
    }
    return self;
}

- (void)setupUI {
    self.backgroundColor = UIColor.clearColor;

    // 毛玻璃背景
    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemMaterialDark];
    _blurView = [[UIVisualEffectView alloc] initWithEffect:blur];

    _blurView.translatesAutoresizingMaskIntoConstraints = NO;
    _blurView.layer.cornerRadius = 22;
    _blurView.clipsToBounds = YES;

    [self addSubview:_blurView];

    [NSLayoutConstraint activateConstraints:@[
        [_blurView.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_blurView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_blurView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_blurView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
    ]];

    // 播放按钮
    _playBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_playBtn setImage:[UIImage systemImageNamed:@"play.fill"]
              forState:UIControlStateNormal];
    _playBtn.tintColor = UIColor.whiteColor;
    [_playBtn addTarget:self
                 action:@selector(playClicked)
       forControlEvents:UIControlEventTouchUpInside];

    // 设置按钮：点击弹出居中 Alert 列表
    _optionsBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    [_optionsBtn setImage:[UIImage systemImageNamed:@"ellipsis"]
                 forState:UIControlStateNormal];
    _optionsBtn.tintColor = UIColor.whiteColor;
    [_optionsBtn addTarget:self
                    action:@selector(optionsClicked)
          forControlEvents:UIControlEventTouchUpInside];

    // 分割线
    UIView *divider = [[UIView alloc] init];
    divider.backgroundColor = [UIColor.whiteColor colorWithAlphaComponent:0.3];
    divider.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        _playBtn, divider, _optionsBtn
    ]];

    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.distribution = UIStackViewDistributionEqualSpacing;
    stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    [_blurView.contentView addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:_blurView.contentView.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:_blurView.contentView.centerYAnchor],

        [_playBtn.widthAnchor constraintEqualToConstant:28],
        [_playBtn.heightAnchor constraintEqualToConstant:32],

        [_optionsBtn.widthAnchor constraintEqualToConstant:28],
        [_optionsBtn.heightAnchor constraintEqualToConstant:32],

        [divider.widthAnchor constraintEqualToConstant:1],
        [divider.heightAnchor constraintEqualToConstant:20],
    ]];
}

#pragma mark - 更新连接状态

- (void)updateConnectStatus:(BOOL)isConnect {
    self.layer.cornerRadius = 22.0;
    self.layer.borderWidth = 1.5;

    self.layer.borderColor = isConnect
        ? [UIColor greenColor].CGColor
        : [UIColor redColor].CGColor;
}

- (void)updateWorkingStatus:(BOOL)isWorking {
    void (^applyIcon)(void) = ^{
        NSString *symbolName = isWorking ? @"pause.fill" : @"play.fill";
        [_playBtn setImage:[UIImage systemImageNamed:symbolName]
                  forState:UIControlStateNormal];
    };

    if ([NSThread isMainThread]) {
        applyIcon();
    } else {
        dispatch_async(dispatch_get_main_queue(), applyIcon);
    }
}

- (void)updateTaskList:(NSArray<NSDictionary *> *)taskList {
    void (^applyList)(void) = ^{
        self->_taskList = [taskList copy] ?: @[];
    };

    if ([NSThread isMainThread]) {
        applyList();
    } else {
        dispatch_async(dispatch_get_main_queue(), applyList);
    }
}
- (BOOL)isCurrentlyWorking {
    UIImage *currentImg = [_playBtn imageForState:UIControlStateNormal];
    UIImage *pauseImg = [UIImage systemImageNamed:@"pause.fill"];
    if (!currentImg || !pauseImg) {
        return NO;
    }
    // iOS 13+ 系统图标支持 isEqual: 判断是否为同一 SF Symbol
    return [currentImg isEqual:pauseImg];
}


#pragma mark - 点击事件

- (void)playClicked {
    if (self.onPlayClick) {
        self.onPlayClick();
    }
}

- (void)dismissAlertWindow {
    if (_alertWindow) {
        _alertWindow.hidden = YES;
        _alertWindow = nil;
    }
}

- (void)optionsClicked {
    if (![NSThread isMainThread]) {
        __weak typeof(self) weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf optionsClicked];
        });
        return;
    }
    if ([self isCurrentlyWorking]) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [self dismissAlertWindow];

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

        CGRect bounds = activeScene
            ? activeScene.coordinateSpace.bounds
            : [UIScreen mainScreen].bounds;

        UIWindow *alertWin = activeScene
            ? [[UIWindow alloc] initWithWindowScene:activeScene]
            : [[UIWindow alloc] initWithFrame:bounds];

        alertWin.frame = bounds;
        alertWin.windowLevel = UIWindowLevelAlert + 2;
        alertWin.backgroundColor = UIColor.clearColor;

        UIViewController *hostVC = [[UIViewController alloc] init];
        hostVC.view.backgroundColor = UIColor.clearColor;
        alertWin.rootViewController = hostVC;

        alertWin.hidden = NO;
        [alertWin makeKeyAndVisible];
        self->_alertWindow = alertWin;

        NSArray *rawList = [self->_taskList isKindOfClass:[NSArray class]] ? self->_taskList : @[];
        id rawCurrentId = self->_currentTaskId;
        NSString *currentIdStr = ([rawCurrentId isKindOfClass:[NSString class]])
            ? rawCurrentId
            : ([rawCurrentId respondsToSelector:@selector(stringValue)] ? [rawCurrentId stringValue] : nil);

        NSString *message = (rawList.count > 0) ? nil : @"当前没有可用任务";
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"任务列表"
                                                                      message:message
                                                           preferredStyle:UIAlertControllerStyleAlert];

        __weak typeof(self) weakSelf = self;
        NSUInteger validCount = 0;

        for (NSUInteger idx = 0; idx < rawList.count; idx++) {
            id obj = rawList[idx];
            if (![obj isKindOfClass:[NSDictionary class]]) {
                continue;
            }
            NSDictionary *task = (NSDictionary *)obj;
            validCount++;

            id rawId = task[@"id"];
            NSString *taskIdStr = ([rawId isKindOfClass:[NSString class]])
                ? rawId
                : ([rawId respondsToSelector:@selector(stringValue)] ? [rawId stringValue] : @"");

            NSString *taskName = ([task[@"taskName"] isKindOfClass:[NSString class]] && [task[@"taskName"] length] > 0)
                ? task[@"taskName"]
                : [NSString stringWithFormat:@"Task %@", taskIdStr];

            BOOL isCurrent = (currentIdStr.length > 0 && [taskIdStr isEqualToString:currentIdStr]);
            NSString *buttonTitle = isCurrent
                ? [NSString stringWithFormat:@"✓ %@", taskName]
                : taskName;

            UIAlertAction *action = [UIAlertAction actionWithTitle:buttonTitle
                                                           style:UIAlertActionStyleDefault
                                                         handler:^(UIAlertAction * _Nonnull act) {
                __strong typeof(weakSelf) strongSelf = weakSelf;
                if (!strongSelf) {
                    return;
                }

                [strongSelf dismissAlertWindow];

                if (taskIdStr.length == 0) {
                    NETLOG(@"任务 id 为空，取消发送 call_task: %@", task);
                    return;
                }

                NSString *callCmd = [NSString stringWithFormat:@"call_task%@", taskIdStr];
                NETLOG(@"发送命令: %@ (taskName: %@)", callCmd, taskName);

                MXSendSocketCommand(callCmd, ^(NSString * _Nullable responseText) {
                    if(self.syncState) {
                        self.syncState();
                    }
                });

                if (strongSelf.onTaskSelected) {
                    strongSelf.onTaskSelected(task, (NSInteger)idx);
                }
            }];
            [alert addAction:action];
        }

        if (validCount == 1) {
            UIAlertAction *spacerAction = [UIAlertAction actionWithTitle:@" "
                                                                 style:UIAlertActionStyleDefault
                                                               handler:nil];
            spacerAction.enabled = NO;
            [alert addAction:spacerAction];
        }

        [alert addAction:[UIAlertAction actionWithTitle:@"取消"
                                                 style:UIAlertActionStyleCancel
                                               handler:^(UIAlertAction * _Nonnull act) {
            [weakSelf dismissAlertWindow];
        }]];

        [hostVC presentViewController:alert animated:YES completion:nil];
    });
}

@end