//
//  CapturedFrame.m
//  openCVRN
//
//  Model for captured frame data with metadata
//

#import "CapturedFrame.h"

@implementation CapturedFrame

- (instancetype)initWithImage:(UIImage *)image
                        index:(NSInteger)index
                    timestamp:(NSTimeInterval)timestamp
                     rotation:(NSArray<NSNumber *> *)rotation {
    self = [super init];
    if (self) {
        _image = image;
        _index = index;
        _timestamp = timestamp;
        _rotation = rotation;
    }
    return self;
}

- (NSDictionary *)toDictionary {
    return @{
        @"index": @(self.index),
        @"timestamp": @(self.timestamp),
        @"rotation": self.rotation ?: @[],
        @"imageSize": @{
            @"width": @(self.image.size.width),
            @"height": @(self.image.size.height)
        }
    };
}

- (NSString *)description {
    return [NSString stringWithFormat:@"<CapturedFrame: index=%ld, timestamp=%.2f, rotation=%@>",
            (long)self.index, self.timestamp, self.rotation];
}

@end
