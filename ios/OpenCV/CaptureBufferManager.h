//
//  CaptureBufferManager.h
//  openCVRN
//
//  Manages buffered captured frames with ordering and constraints
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import "CapturedFrame.h"

NS_ASSUME_NONNULL_BEGIN

@interface CaptureBufferManager : NSObject

@property (nonatomic, assign) NSInteger maxFrames;
@property (nonatomic, assign) NSTimeInterval captureDebounceTime;
@property (nonatomic, assign, readonly) NSInteger frameCount;
@property (nonatomic, assign, readonly) NSTimeInterval lastCaptureTime;

- (instancetype)initWithMaxFrames:(NSInteger)maxFrames
              captureDebounceTime:(NSTimeInterval)debounceTime;

// Frame management
- (BOOL)addFrame:(UIImage *)image
          index:(NSInteger)index
      timestamp:(NSTimeInterval)timestamp
       rotation:(NSArray<NSNumber *> *)rotation
          error:(NSError **)error;

- (NSArray<UIImage *> *)getOrderedImages;
- (NSArray<CapturedFrame *> *)getAllFrames;
- (void)clearBuffer;

// Status and validation
- (NSDictionary *)getStatus;
- (BOOL)canAddFrame:(NSTimeInterval)timestamp error:(NSError **)error;
- (BOOL)isFull;
- (BOOL)hasMinimumFrames:(NSInteger)minimum;

@end

NS_ASSUME_NONNULL_END
