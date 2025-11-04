//
//  CaptureBufferManager.m
//  openCVRN
//
//  Manages buffered captured frames with ordering and constraints
//

#import "CaptureBufferManager.h"

// Error domain
NSString *const CaptureBufferErrorDomain = @"com.opencv.capturebuffer";

// Error codes
typedef NS_ENUM(NSInteger, CaptureBufferErrorCode) {
    CaptureBufferErrorBufferFull = 1001,
    CaptureBufferErrorDebounceActive = 1002,
    CaptureBufferErrorInvalidFrame = 1003
};

@interface CaptureBufferManager()

@property (nonatomic, strong) NSMutableArray<CapturedFrame *> *frameBuffer;
@property (nonatomic, assign, readwrite) NSTimeInterval lastCaptureTime;

@end

@implementation CaptureBufferManager

- (instancetype)initWithMaxFrames:(NSInteger)maxFrames
              captureDebounceTime:(NSTimeInterval)debounceTime {
    self = [super init];
    if (self) {
        _maxFrames = maxFrames;
        _captureDebounceTime = debounceTime;
        _frameBuffer = [NSMutableArray array];
        _lastCaptureTime = 0;
    }
    return self;
}

- (instancetype)init {
    return [self initWithMaxFrames:12 captureDebounceTime:0.3]; // Defaults: 12 frames, 300ms
}

#pragma mark - Frame Management

- (BOOL)addFrame:(UIImage *)image
          index:(NSInteger)index
      timestamp:(NSTimeInterval)timestamp
       rotation:(NSArray<NSNumber *> *)rotation
          error:(NSError **)error {

    // Validate input
    if (!image) {
        if (error) {
            *error = [NSError errorWithDomain:CaptureBufferErrorDomain
                                         code:CaptureBufferErrorInvalidFrame
                                     userInfo:@{NSLocalizedDescriptionKey: @"Image cannot be nil"}];
        }
        return NO;
    }

    // Check if can add frame
    if (![self canAddFrame:timestamp error:error]) {
        return NO;
    }

    // Create and add frame
    CapturedFrame *frame = [[CapturedFrame alloc] initWithImage:image
                                                          index:index
                                                      timestamp:timestamp
                                                       rotation:rotation];

    [self.frameBuffer addObject:frame];
    self.lastCaptureTime = timestamp;

    NSLog(@"[CaptureBuffer] Added frame %ld (total: %ld/%ld)",
          (long)index, (long)self.frameBuffer.count, (long)self.maxFrames);

    return YES;
}

- (NSArray<UIImage *> *)getOrderedImages {
    // Sort by index to ensure correct order
    NSArray<CapturedFrame *> *sortedFrames = [self.frameBuffer sortedArrayUsingComparator:^NSComparisonResult(CapturedFrame *frame1, CapturedFrame *frame2) {
        if (frame1.index < frame2.index) {
            return NSOrderedAscending;
        } else if (frame1.index > frame2.index) {
            return NSOrderedDescending;
        }
        return NSOrderedSame;
    }];

    // Extract images
    NSMutableArray<UIImage *> *images = [NSMutableArray arrayWithCapacity:sortedFrames.count];
    for (CapturedFrame *frame in sortedFrames) {
        [images addObject:frame.image];
    }

    NSLog(@"[CaptureBuffer] Retrieved %ld ordered images", (long)images.count);
    return [images copy];
}

- (NSArray<CapturedFrame *> *)getAllFrames {
    return [self.frameBuffer copy];
}

- (void)clearBuffer {
    NSInteger previousCount = self.frameBuffer.count;
    [self.frameBuffer removeAllObjects];
    self.lastCaptureTime = 0;

    NSLog(@"[CaptureBuffer] Cleared %ld frames", (long)previousCount);
}

#pragma mark - Status and Validation

- (NSDictionary *)getStatus {
    return @{
        @"frameCount": @(self.frameBuffer.count),
        @"maxFrames": @(self.maxFrames),
        @"isFull": @([self isFull]),
        @"lastCaptureTime": @(self.lastCaptureTime),
        @"captureDebounceTime": @(self.captureDebounceTime),
        @"frames": [self frameMetadataArray]
    };
}

- (NSArray *)frameMetadataArray {
    NSMutableArray *metadata = [NSMutableArray arrayWithCapacity:self.frameBuffer.count];
    for (CapturedFrame *frame in self.frameBuffer) {
        [metadata addObject:[frame toDictionary]];
    }
    return metadata;
}

- (BOOL)canAddFrame:(NSTimeInterval)timestamp error:(NSError **)error {
    // Check buffer capacity
    if ([self isFull]) {
        if (error) {
            *error = [NSError errorWithDomain:CaptureBufferErrorDomain
                                         code:CaptureBufferErrorBufferFull
                                     userInfo:@{
                                         NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Buffer full: maximum %ld frames reached", (long)self.maxFrames]
                                     }];
        }
        return NO;
    }

    // Check debounce time
    NSTimeInterval timeSinceLastCapture = timestamp - self.lastCaptureTime;
    if (self.lastCaptureTime > 0 && timeSinceLastCapture < self.captureDebounceTime) {
        if (error) {
            *error = [NSError errorWithDomain:CaptureBufferErrorDomain
                                         code:CaptureBufferErrorDebounceActive
                                     userInfo:@{
                                         NSLocalizedDescriptionKey: [NSString stringWithFormat:@"Debounce active: %.0fms remaining",
                                                                    (self.captureDebounceTime - timeSinceLastCapture) * 1000]
                                     }];
        }
        return NO;
    }

    return YES;
}

- (BOOL)isFull {
    return self.frameBuffer.count >= self.maxFrames;
}

- (BOOL)hasMinimumFrames:(NSInteger)minimum {
    return self.frameBuffer.count >= minimum;
}

- (NSInteger)frameCount {
    return self.frameBuffer.count;
}

#pragma mark - Description

- (NSString *)description {
    return [NSString stringWithFormat:@"<CaptureBufferManager: frames=%ld/%ld, debounce=%.0fms>",
            (long)self.frameBuffer.count, (long)self.maxFrames, self.captureDebounceTime * 1000];
}

@end
