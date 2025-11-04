//
//  CapturedFrame.h
//  openCVRN
//
//  Model for captured frame data with metadata
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface CapturedFrame : NSObject

@property (nonatomic, strong) UIImage *image;
@property (nonatomic, assign) NSInteger index;
@property (nonatomic, assign) NSTimeInterval timestamp;
@property (nonatomic, strong) NSArray<NSNumber *> *rotation;

- (instancetype)initWithImage:(UIImage *)image
                        index:(NSInteger)index
                    timestamp:(NSTimeInterval)timestamp
                     rotation:(NSArray<NSNumber *> *)rotation;

- (NSDictionary *)toDictionary;

@end

NS_ASSUME_NONNULL_END
