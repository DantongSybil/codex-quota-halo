#import <Cocoa/Cocoa.h>

@protocol HaloCardControllerDelegate <NSObject>
- (void)haloCardRequestedRefresh;
- (void)haloCardRequestedQuit;
@end

@interface HaloCardController : NSObject <NSWindowDelegate>
@property(nonatomic, readonly) BOOL enabled;
@property(nonatomic, readonly) BOOL collapsed;
@property(nonatomic, weak) id<HaloCardControllerDelegate> delegate;
- (instancetype)init;
- (void)updatePrimaryRemaining:(NSInteger)primaryRemaining
            secondaryRemaining:(NSInteger)secondaryRemaining
               primaryDeadline:(NSString *)primaryDeadline
             secondaryDeadline:(NSString *)secondaryDeadline;
- (void)showUnavailable;
- (void)setEnabledAndUpdate:(BOOL)enabled;
- (void)toggleCollapsed;
- (void)resetPosition;
- (void)updateVisibility;
@end
