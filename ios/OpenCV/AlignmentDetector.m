//
//  AlignmentDetector.m
//  openCVRN
//
//  Detects alignment between current camera rotation and target position
//

#import "AlignmentDetector.h"

@implementation AlignmentDetector

- (instancetype)initWithOverlapThreshold:(CGFloat)threshold
                          angleTolerance:(CGFloat)tolerance {
    self = [super init];
    if (self) {
        _overlapThreshold = threshold;
        _angleTolerance = tolerance;
    }
    return self;
}

- (instancetype)init {
    return [self initWithOverlapThreshold:0.8 angleTolerance:10.0];
}

#pragma mark - Alignment Detection

- (BOOL)isAligned:(NSArray<NSNumber *> *)currentRotation
   targetRotation:(NSArray<NSNumber *> *)targetRotation {

    if (!currentRotation || currentRotation.count < 2 ||
        !targetRotation || targetRotation.count < 2) {
        NSLog(@"[AlignmentDetector] Invalid rotation arrays");
        return NO;
    }

    // Calculate angular differences for pitch (X) and yaw (Y)
    CGFloat pitchDiff = [self angleDifference:[currentRotation[0] floatValue]
                                       angle2:[targetRotation[0] floatValue]];
    CGFloat yawDiff = [self angleDifference:[currentRotation[1] floatValue]
                                     angle2:[targetRotation[1] floatValue]];

    // Check if both angles are within tolerance
    BOOL pitchAligned = fabsf(pitchDiff) < self.angleTolerance;
    BOOL yawAligned = fabsf(yawDiff) < self.angleTolerance;

    BOOL isAligned = pitchAligned && yawAligned;

    NSLog(@"[AlignmentDetector] Pitch: %.1f° (diff: %.1f°), Yaw: %.1f° (diff: %.1f°) - %@",
          [currentRotation[0] floatValue], pitchDiff,
          [currentRotation[1] floatValue], yawDiff,
          isAligned ? @"ALIGNED" : @"not aligned");

    return isAligned;
}

- (CGFloat)calculateOverlap:(NSArray<NSNumber *> *)rotation1
                  rotation2:(NSArray<NSNumber *> *)rotation2 {

    if (!rotation1 || rotation1.count < 2 ||
        !rotation2 || rotation2.count < 2) {
        return 0.0;
    }

    // Calculate angular differences
    CGFloat pitchDiff = [self angleDifference:[rotation1[0] floatValue]
                                       angle2:[rotation2[0] floatValue]];
    CGFloat yawDiff = [self angleDifference:[rotation1[1] floatValue]
                                     angle2:[rotation2[1] floatValue]];

    // Convert angular difference to overlap percentage
    // Smaller difference = higher overlap
    // Maximum expected difference is 180 degrees
    CGFloat maxDiff = 180.0;
    CGFloat pitchOverlap = 1.0 - (fabsf(pitchDiff) / maxDiff);
    CGFloat yawOverlap = 1.0 - (fabsf(yawDiff) / maxDiff);

    // Average overlap (could also use minimum for stricter matching)
    CGFloat totalOverlap = (pitchOverlap + yawOverlap) / 2.0;

    // Clamp to [0, 1]
    totalOverlap = fmaxf(0.0, fminf(1.0, totalOverlap));

    return totalOverlap;
}

- (NSDictionary *)getAlignmentDetails:(NSArray<NSNumber *> *)currentRotation
                       targetRotation:(NSArray<NSNumber *> *)targetRotation {

    if (!currentRotation || currentRotation.count < 2 ||
        !targetRotation || targetRotation.count < 2) {
        return @{
            @"isAligned": @NO,
            @"error": @"Invalid rotation arrays"
        };
    }

    CGFloat pitchDiff = [self angleDifference:[currentRotation[0] floatValue]
                                       angle2:[targetRotation[0] floatValue]];
    CGFloat yawDiff = [self angleDifference:[currentRotation[1] floatValue]
                                     angle2:[targetRotation[1] floatValue]];

    CGFloat overlap = [self calculateOverlap:currentRotation rotation2:targetRotation];
    BOOL isAligned = [self isAligned:currentRotation targetRotation:targetRotation];

    return @{
        @"isAligned": @(isAligned),
        @"overlap": @(overlap),
        @"overlapPercentage": @(overlap * 100),
        @"pitchDiff": @(pitchDiff),
        @"yawDiff": @(yawDiff),
        @"angleTolerance": @(self.angleTolerance),
        @"overlapThreshold": @(self.overlapThreshold),
        @"currentRotation": currentRotation,
        @"targetRotation": targetRotation
    };
}

#pragma mark - Helper Methods

- (CGFloat)angleDifference:(CGFloat)angle1 angle2:(CGFloat)angle2 {
    // Calculate shortest angular difference (handling wrap-around)
    CGFloat diff = angle1 - angle2;

    // Normalize to [-180, 180]
    while (diff > 180.0) diff -= 360.0;
    while (diff < -180.0) diff += 360.0;

    return diff;
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<AlignmentDetector: threshold=%.0f%%, tolerance=%.1f°>",
            self.overlapThreshold * 100, self.angleTolerance];
}

@end
