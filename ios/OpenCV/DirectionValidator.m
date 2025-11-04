//
//  DirectionValidator.m
//  openCVRN
//
//  Validates camera motion is rightward-only for panorama capture
//

#import "DirectionValidator.h"

@implementation DirectionValidator

- (instancetype)initWithYawThreshold:(CGFloat)threshold {
    self = [super init];
    if (self) {
        _yawThreshold = threshold;
    }
    return self;
}

- (instancetype)init {
    return [self initWithYawThreshold:-5.0]; // Allow small leftward drift
}

#pragma mark - Direction Validation

- (BOOL)isRightwardMotion:(NSArray<NSNumber *> *)previousRotation
          currentRotation:(NSArray<NSNumber *> *)currentRotation {

    if (!previousRotation || previousRotation.count < 2) {
        // No previous rotation - allow first capture
        NSLog(@"[DirectionValidator] No previous rotation - allowing capture");
        return YES;
    }

    if (!currentRotation || currentRotation.count < 2) {
        NSLog(@"[DirectionValidator] Invalid current rotation");
        return NO;
    }

    CGFloat yawDelta = [self getYawDelta:previousRotation currentRotation:currentRotation];

    // Rightward motion: yaw increases (becomes more negative in most AR coordinate systems)
    // We allow a small negative threshold to account for hand shake
    BOOL isRightward = yawDelta >= self.yawThreshold;

    NSLog(@"[DirectionValidator] Yaw delta: %.2f° (threshold: %.2f°) - %@",
          yawDelta, self.yawThreshold,
          isRightward ? @"VALID" : @"BLOCKED");

    return isRightward;
}

- (CGFloat)getYawDelta:(NSArray<NSNumber *> *)previousRotation
       currentRotation:(NSArray<NSNumber *> *)currentRotation {

    if (!previousRotation || previousRotation.count < 2 ||
        !currentRotation || currentRotation.count < 2) {
        return 0.0;
    }

    // Yaw is typically index 1 (Y-axis rotation)
    CGFloat previousYaw = [previousRotation[1] floatValue];
    CGFloat currentYaw = [currentRotation[1] floatValue];

    // Calculate delta with wrap-around handling
    CGFloat delta = currentYaw - previousYaw;

    // Normalize to [-180, 180]
    while (delta > 180.0) delta -= 360.0;
    while (delta < -180.0) delta += 360.0;

    return delta;
}

- (NSDictionary *)getMotionDetails:(NSArray<NSNumber *> *)previousRotation
                   currentRotation:(NSArray<NSNumber *> *)currentRotation {

    if (!previousRotation || previousRotation.count < 2) {
        return @{
            @"isValid": @YES,
            @"reason": @"First capture - no previous rotation",
            @"yawDelta": @0
        };
    }

    if (!currentRotation || currentRotation.count < 2) {
        return @{
            @"isValid": @NO,
            @"reason": @"Invalid current rotation",
            @"yawDelta": @0
        };
    }

    CGFloat yawDelta = [self getYawDelta:previousRotation currentRotation:currentRotation];
    BOOL isRightward = [self isRightwardMotion:previousRotation currentRotation:currentRotation];

    // Calculate pitch delta for additional context
    CGFloat pitchDelta = [currentRotation[0] floatValue] - [previousRotation[0] floatValue];

    NSString *direction;
    if (yawDelta > 5.0) {
        direction = @"rightward";
    } else if (yawDelta < -5.0) {
        direction = @"leftward";
    } else {
        direction = @"stationary";
    }

    return @{
        @"isValid": @(isRightward),
        @"yawDelta": @(yawDelta),
        @"pitchDelta": @(pitchDelta),
        @"direction": direction,
        @"yawThreshold": @(self.yawThreshold),
        @"previousYaw": previousRotation[1],
        @"currentYaw": currentRotation[1],
        @"reason": isRightward ? @"Motion is rightward or within tolerance" : @"Motion is too far leftward"
    };
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<DirectionValidator: yawThreshold=%.1f°>",
            self.yawThreshold];
}

@end
