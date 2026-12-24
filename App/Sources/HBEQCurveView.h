#import <UIKit/UIKit.h>
#import "HBEQTypes.h"

NS_ASSUME_NONNULL_BEGIN

@interface HBEQCurveView : UIView

@property (nonatomic, copy, nullable) void (^onSelectBand)(NSInteger bandIndex);

- (void)updateWithState:(HBEQStateSpec)state selectedBand:(NSInteger)selectedBand;

@end

NS_ASSUME_NONNULL_END
