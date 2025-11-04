//
//  AlignmentDetector.h
//  openCVRN
//
//  Detects alignment between current camera rotation and target position
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface AlignmentDetector : NSObject

@property (nonatomic, assign) CGFloat overlapThreshold;   // Default: 0.8 (80%)
@property (nonatomic, assign) CGFloat angleTolerance;     // Default: 10.0 degrees

- (instancetype)initWithOverlapThreshold:(CGFloat)threshold
                          angleTolerance:(CGFloat)tolerance;

// Check if current rotation is aligned with target
- (BOOL)isAligned:(NSArray<NSNumber *> *)currentRotation
   targetRotation:(NSArray<NSNumber *> *)targetRotation;

// Calculate overlap percentage between two rotations (0.0 - 1.0)
- (CGFloat)calculateOverlap:(NSArray<NSNumber *> *)rotation1
                  rotation2:(NSArray<NSNumber *> *)rotation2;

// Get alignment details for debugging
- (NSDictionary *)getAlignmentDetails:(NSArray<NSNumber *> *)currentRotation
                       targetRotation:(NSArray<NSNumber *> *)targetRotation;

@end

NS_ASSUME_NONNULL_END
