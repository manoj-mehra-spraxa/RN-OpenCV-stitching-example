//
//  DirectionValidator.h
//  openCVRN
//
//  Validates camera motion is rightward-only for panorama capture
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface DirectionValidator : NSObject

@property (nonatomic, assign) CGFloat yawThreshold; // Minimum rightward yaw change to consider valid (default: -5.0°)

- (instancetype)initWithYawThreshold:(CGFloat)threshold;

// Check if motion from previous to current rotation is rightward
- (BOOL)isRightwardMotion:(NSArray<NSNumber *> *)previousRotation
          currentRotation:(NSArray<NSNumber *> *)currentRotation;

// Get yaw delta (positive = rightward, negative = leftward)
- (CGFloat)getYawDelta:(NSArray<NSNumber *> *)previousRotation
       currentRotation:(NSArray<NSNumber *> *)currentRotation;

// Get detailed motion analysis
- (NSDictionary *)getMotionDetails:(NSArray<NSNumber *> *)previousRotation
                   currentRotation:(NSArray<NSNumber *> *)currentRotation;

@end

NS_ASSUME_NONNULL_END
