#import <UIKit/UIKit.h>

@interface MXView : UIView

@property (nonatomic, copy) void (^ _Nullable onPlayClick)(void);
@property (nonatomic, copy) void (^ _Nullable onOptionsClick)(void);
@property (nonatomic, copy) void (^ _Nullable syncState)(void);
@property (nonatomic, copy) void (^ _Nullable onTaskSelected)(NSDictionary * _Nullable task, NSInteger index);

- (void)updateConnectStatus:(BOOL)isConnect;
- (void)updateWorkingStatus:(BOOL)isWorking;
- (void)updateTaskList:(nullable NSArray<NSDictionary *> *)taskList;

@end