#import "RNOpenCvLibrary.h"
#import <React/RCTLog.h>
#import <opencv2/imgcodecs.hpp>
#import <opencv2/opencv.hpp>
#import "UIImage+OpenCV.h"
#import "stitching.hpp"
#import "UIImage+Rotate.h"
#import "CaptureBufferManager.h"
#import "AlignmentDetector.h"
#import "DirectionValidator.h"
#import "CapturedFrame.h"

////openCV 3.x
//#include "opencv2/stitching.hpp"


using namespace std;
using namespace cv;

@interface RNOpenCvLibrary()

@property (nonatomic, strong) CaptureBufferManager *captureBuffer;
@property (nonatomic, strong) AlignmentDetector *alignmentDetector;
@property (nonatomic, strong) DirectionValidator *directionValidator;
@property (nonatomic, strong) NSArray<NSNumber *> *lastRotation;
@property (nonatomic, assign) NSTimeInterval alignmentStartTime;
@property (nonatomic, assign) BOOL isAlignmentStable;

@end

@implementation RNOpenCvLibrary

- (dispatch_queue_t)methodQueue
{
  return dispatch_get_main_queue();
}
RCT_EXPORT_MODULE()

RCT_EXPORT_METHOD(addEvent:(NSString *)name location:(NSString *)location)
{
  RCTLogInfo(@"Pretending to create an event %@ at %@", name, location);
}

#pragma mark - Capture Session Management

RCT_EXPORT_METHOD(initCaptureSession:(NSDictionary *)config
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    NSInteger maxFrames = config[@"maxFrames"] ? [config[@"maxFrames"] integerValue] : 12;
    NSTimeInterval debounceTime = config[@"debounceTime"] ? [config[@"debounceTime"] doubleValue] : 0.3;
    CGFloat overlapThreshold = config[@"overlapThreshold"] ? [config[@"overlapThreshold"] floatValue] : 0.8;
    CGFloat angleTolerance = config[@"angleTolerance"] ? [config[@"angleTolerance"] floatValue] : 10.0;
    CGFloat yawThreshold = config[@"yawThreshold"] ? [config[@"yawThreshold"] floatValue] : -5.0;

    self.captureBuffer = [[CaptureBufferManager alloc] initWithMaxFrames:maxFrames
                                                      captureDebounceTime:debounceTime];

    self.alignmentDetector = [[AlignmentDetector alloc] initWithOverlapThreshold:overlapThreshold
                                                                  angleTolerance:angleTolerance];

    self.directionValidator = [[DirectionValidator alloc] initWithYawThreshold:yawThreshold];

    self.lastRotation = nil;
    self.alignmentStartTime = 0;
    self.isAlignmentStable = NO;

    NSLog(@"[RNOpenCv] Capture session initialized: maxFrames=%ld, debounce=%.0fms",
          (long)maxFrames, debounceTime * 1000);

    resolve(@{
      @"success": @YES,
      @"config": @{
        @"maxFrames": @(maxFrames),
        @"debounceTime": @(debounceTime),
        @"overlapThreshold": @(overlapThreshold),
        @"angleTolerance": @(angleTolerance),
        @"yawThreshold": @(yawThreshold)
      }
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_INIT_FAILED", exception.reason, nil);
  }
}

RCT_EXPORT_METHOD(resetCaptureSession:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    NSInteger previousCount = self.captureBuffer ? self.captureBuffer.frameCount : 0;
    [self.captureBuffer clearBuffer];
    self.lastRotation = nil;
    self.alignmentStartTime = 0;
    self.isAlignmentStable = NO;

    NSLog(@"[RNOpenCv] Capture session reset (cleared %ld frames)", (long)previousCount);

    resolve(@{
      @"success": @YES,
      @"clearedFrames": @(previousCount)
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_RESET_FAILED", exception.reason, nil);
  }
}

#pragma mark - Alignment and Direction Detection

RCT_EXPORT_METHOD(checkCaptureCondition:(NSArray *)currentRotation
                  targetRotation:(NSArray *)targetRotation
                  stabilityTime:(NSNumber *)stabilityTime
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    if (!self.alignmentDetector) {
      reject(@"ERR_NOT_INITIALIZED", @"Capture session not initialized. Call initCaptureSession first.", nil);
      return;
    }

    BOOL isAligned = [self.alignmentDetector isAligned:currentRotation
                                        targetRotation:targetRotation];

    NSTimeInterval requiredStability = stabilityTime ? [stabilityTime doubleValue] : 0.3;
    NSTimeInterval currentTime = [[NSDate date] timeIntervalSince1970];

    BOOL shouldCapture = NO;

    if (isAligned) {
      if (!self.isAlignmentStable) {
        // Just became aligned
        self.alignmentStartTime = currentTime;
        self.isAlignmentStable = YES;
        NSLog(@"[RNOpenCv] Alignment detected - starting stability timer");
      } else {
        // Check if stable long enough
        NSTimeInterval stableTime = currentTime - self.alignmentStartTime;
        if (stableTime >= requiredStability) {
          shouldCapture = YES;
          NSLog(@"[RNOpenCv] Alignment stable for %.0fms - triggering capture", stableTime * 1000);
          // Reset for next capture
          self.isAlignmentStable = NO;
        }
      }
    } else {
      // Not aligned - reset stability
      if (self.isAlignmentStable) {
        NSLog(@"[RNOpenCv] Alignment lost - resetting stability timer");
      }
      self.isAlignmentStable = NO;
    }

    NSDictionary *details = [self.alignmentDetector getAlignmentDetails:currentRotation
                                                         targetRotation:targetRotation];

    resolve(@{
      @"shouldCapture": @(shouldCapture),
      @"isAligned": @(isAligned),
      @"isStable": @(self.isAlignmentStable),
      @"details": details
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_CHECK_FAILED", exception.reason, nil);
  }
}

RCT_EXPORT_METHOD(validateMotionDirection:(NSArray *)previousRotation
                  currentRotation:(NSArray *)currentRotation
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    if (!self.directionValidator) {
      reject(@"ERR_NOT_INITIALIZED", @"Capture session not initialized. Call initCaptureSession first.", nil);
      return;
    }

    BOOL isValid = [self.directionValidator isRightwardMotion:previousRotation
                                               currentRotation:currentRotation];

    NSDictionary *details = [self.directionValidator getMotionDetails:previousRotation
                                                      currentRotation:currentRotation];

    resolve(@{
      @"isValid": @(isValid),
      @"details": details
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_VALIDATION_FAILED", exception.reason, nil);
  }
}

#pragma mark - Buffer Management

RCT_EXPORT_METHOD(addImageToBuffer:(NSString *)imageBase64
                  index:(NSInteger)index
                  timestamp:(NSNumber *)timestamp
                  rotation:(NSArray *)rotation
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    if (!self.captureBuffer) {
      reject(@"ERR_NOT_INITIALIZED", @"Capture session not initialized. Call initCaptureSession first.", nil);
      return;
    }

    UIImage *image = [self decodeBase64ToImage:imageBase64];
    if (!image) {
      reject(@"ERR_INVALID_IMAGE", @"Failed to decode base64 image", nil);
      return;
    }

    NSTimeInterval ts = timestamp ? [timestamp doubleValue] : [[NSDate date] timeIntervalSince1970];

    NSError *error = nil;
    BOOL success = [self.captureBuffer addFrame:image
                                          index:index
                                      timestamp:ts
                                       rotation:rotation
                                          error:&error];

    if (!success) {
      reject(@"ERR_ADD_FRAME_FAILED", error.localizedDescription, error);
      return;
    }

    // Update last rotation for direction validation
    self.lastRotation = rotation;

    NSDictionary *status = [self.captureBuffer getStatus];

    resolve(@{
      @"success": @YES,
      @"frameCount": status[@"frameCount"],
      @"isFull": status[@"isFull"]
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_ADD_FRAME_EXCEPTION", exception.reason, nil);
  }
}

RCT_EXPORT_METHOD(getBufferStatus:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    if (!self.captureBuffer) {
      resolve(@{
        @"initialized": @NO,
        @"frameCount": @0
      });
      return;
    }

    NSDictionary *status = [self.captureBuffer getStatus];
    resolve(status);
  }
  @catch (NSException *exception) {
    reject(@"ERR_STATUS_FAILED", exception.reason, nil);
  }
}

#pragma mark - Stitching

RCT_EXPORT_METHOD(stitchBufferedImages:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try {
    if (!self.captureBuffer) {
      reject(@"ERR_NOT_INITIALIZED", @"Capture session not initialized", nil);
      return;
    }

    if (![self.captureBuffer hasMinimumFrames:3]) {
      reject(@"ERR_INSUFFICIENT_FRAMES",
             [NSString stringWithFormat:@"Need at least 3 frames to stitch (current: %ld)",
              (long)self.captureBuffer.frameCount],
             nil);
      return;
    }

    NSLog(@"[RNOpenCv] Starting stitch of %ld buffered images", (long)self.captureBuffer.frameCount);

    NSArray<UIImage *> *images = [self.captureBuffer getOrderedImages];

    // Convert to Mat array
    std::vector<cv::Mat> matImages;
    for (UIImage *image in images) {
      UIImage *rotatedImage = [image rotateToImageOrientation];
      cv::Mat matImage = [rotatedImage CVMat3];
      matImages.push_back(matImage);
    }

    // Stitch
    cv::Mat stitchedMat = stitch(matImages);

    if (stitchedMat.empty()) {
      reject(@"ERR_STITCH_FAILED", @"OpenCV stitching returned empty result", nil);
      return;
    }

    UIImage *resultImage = [UIImage imageWithCVMat:stitchedMat];
    NSString *result64Based = [self encodeToBase64String:resultImage];

    NSLog(@"[RNOpenCv] Stitching completed successfully");

    resolve(@{
      @"success": @YES,
      @"image": result64Based,
      @"frameCount": @(images.count)
    });
  }
  @catch (NSException *exception) {
    reject(@"ERR_STITCH_EXCEPTION", exception.reason, nil);
  }
}


RCT_EXPORT_METHOD(checkForBlurryImage:(NSString *)imageAsBase64 callback:(RCTResponseSenderBlock)callback) {
  UIImage* image = [self decodeBase64ToImage:imageAsBase64];
  BOOL isImageBlurryResult = [self isImageBlurry:image];
  
  id objects[] = { isImageBlurryResult ? @YES : @NO };
  NSUInteger count = sizeof(objects) / sizeof(id);
  NSArray *dataArray = [NSArray arrayWithObjects:objects
                                           count:count];
  
  callback(@[[NSNull null], dataArray]);
}

RCT_EXPORT_METHOD(stitchImages:(NSArray *)imagesAsBase64 resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject) {
  @try{
    NSMutableArray * imagesArray = [self getUIImagesArray:imagesAsBase64 ];
    
    UIImage * resultImage = [self processWithArray:imagesArray];
    
    if (resultImage)
    {
      NSString * result64Based = [self encodeToBase64String: resultImage];
      resolve(@[result64Based]);
      
    }else{
      reject(@"Stitching operation failed",nil,nil);
    }}
  @catch (NSException *exception) {
    NSLog(@"%@", exception.reason);
    
  }
  
}

-(NSMutableArray*) getUIImagesArray:(NSArray *)imagesAsBase64Array {
  UIImage* image;
  NSMutableArray *imagesArray = [[NSMutableArray alloc] init];
  for (int i = 0; i< [imagesAsBase64Array count]; i++) {
    image = [self decodeBase64ToImage:imagesAsBase64Array[i]];
    [imagesArray insertObject:image atIndex:i ];
  }
  NSLog(@"%@",imagesArray);
  return imagesArray;
}


+ (UIImage*) processImageWithOpenCV: (UIImage*) inputImage
{
  NSArray* imageArray = [NSArray arrayWithObject:inputImage];
  UIImage* result = [[self class] processWithArray:imageArray];
  return result;
}

+ (UIImage*) processWithOpenCVImage1:(UIImage*)inputImage1 image2:(UIImage*)inputImage2;
{
  NSArray* imageArray = [NSArray arrayWithObjects:inputImage1,inputImage2,nil];
  UIImage* result = [[self class] processWithArray:imageArray];
  return result;
}

- (UIImage*) processWithArray:(NSArray*)imageArray
{
  @try {
    if ([imageArray count]==0){
      NSLog (@"imageArray is empty");
      return 0;
    }
    std::vector<cv::Mat> matImages;
    for (id image in imageArray) {
      if ([image isKindOfClass: [UIImage class]]) {
        /*
         All images taken with the iPhone/iPa cameras are LANDSCAPE LEFT orientation. The  UIImage imageOrientation flag is an instruction to the OS to transform the image during display only. When we feed images into openCV, they need to be the actual orientation that we expect them to be for stitching. So we rotate the actual pixel matrix here if required.
         */
        UIImage* rotatedImage = [image rotateToImageOrientation];
        cv::Mat matImage = [rotatedImage CVMat3];
        matImages.push_back(matImage);
      }
    }
    NSLog (@"stitching n1$$$$$$$$$$$$$");
    cv::Mat stitchedMat = stitch (matImages);
    NSLog (@"all stitching passed 0000000000++++++++++++****************");
    UIImage* result =  [UIImage imageWithCVMat:stitchedMat];
    return result;
  }
  @catch (NSException *exception) {
    NSLog(@"%@", exception.reason);
    
  }
  
}





- (cv::Mat)convertUIImageToCVMat:(UIImage *)image {
  CGColorSpaceRef colorSpace = CGImageGetColorSpace(image.CGImage);
  CGFloat cols = image.size.width;
  CGFloat rows = image.size.height;
  
  cv::Mat cvMat(rows, cols, CV_8UC4); // 8 bits per component, 4 channels (color channels + alpha)
  
  CGContextRef contextRef = CGBitmapContextCreate(cvMat.data,                 // Pointer to  data
                                                  cols,                       // Width of bitmap
                                                  rows,                       // Height of bitmap
                                                  8,                          // Bits per component
                                                  cvMat.step[0],              // Bytes per row
                                                  colorSpace,                 // Colorspace
                                                  kCGImageAlphaNoneSkipLast |
                                                  kCGBitmapByteOrderDefault); // Bitmap info flags

  CGContextDrawImage(contextRef, CGRectMake(0, 0, cols, rows), image.CGImage);
  CGContextRelease(contextRef);
  
  return cvMat;
}
-(UIImage *)UIImageFromCVMat:(cv::Mat)cvMat
{
  NSData *data = [NSData dataWithBytes:cvMat.data length:cvMat.elemSize()*cvMat.total()];
  CGColorSpaceRef colorSpace;
  if (cvMat.elemSize() == 1) {
    colorSpace = CGColorSpaceCreateDeviceGray();
  } else {
    colorSpace = CGColorSpaceCreateDeviceRGB();
  }
  CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
  // Creating CGImage from cv::Mat
  CGImageRef imageRef = CGImageCreate(cvMat.cols,                                 //width
                                      cvMat.rows,                                 //height
                                      8,                                          //bits per component
                                      8 * cvMat.elemSize(),                       //bits per pixel
                                      cvMat.step[0],                            //bytesPerRow
                                      colorSpace,                                 //colorspace
                                      kCGImageAlphaNone|kCGBitmapByteOrderDefault,// bitmap info
                                      provider,                                   //CGDataProviderRef
                                      NULL,                                       //decode
                                      false,                                      //should interpolate
                                      kCGRenderingIntentDefault                   //intent
                                      );
  // Getting UIImage from CGImage
  UIImage *finalImage = [UIImage imageWithCGImage:imageRef];
  CGImageRelease(imageRef);
  CGDataProviderRelease(provider);
  CGColorSpaceRelease(colorSpace);
  return finalImage;
}



- (UIImage *)decodeBase64ToImage:(NSString *)strEncodeData {
  NSData *data = [[NSData alloc]initWithBase64EncodedString:strEncodeData options:NSDataBase64DecodingIgnoreUnknownCharacters];
  return [UIImage imageWithData:data];
}

- (NSString *)encodeToBase64String:(UIImage *)image {
  return [UIImagePNGRepresentation(image) base64EncodedStringWithOptions:NSDataBase64Encoding64CharacterLineLength];
}

- (BOOL) isImageBlurry:(UIImage *) image {
  
  // converting UIImage to OpenCV format - Mat
  cv::Mat matImage = [self convertUIImageToCVMat:image];
  cv::Mat matImageGrey;
  // converting image's color space (RGB) to grayscale
//  cv::cvtColor(matImage, matImageGrey, CV_BGR2GRAY);
  cv::Mat dst2 = [self convertUIImageToCVMat:image];
  cv::Mat laplacianImage;
  dst2.convertTo(laplacianImage, CV_8UC1);
  
  // applying Laplacian operator to the image
  cv::Laplacian(matImageGrey, laplacianImage, CV_8U);
  cv::Mat laplacianImage8bit;
  laplacianImage.convertTo(laplacianImage8bit, CV_8UC1);
  
  unsigned char *pixels = laplacianImage8bit.data;
  
  // 16777216 = 256*256*256
  int maxLap = -16777216;
  for (int i = 0; i < ( laplacianImage8bit.elemSize()*laplacianImage8bit.total()); i++) {
    if (pixels[i] > maxLap) {
      maxLap = pixels[i];
    }
  }
  // one of the main parameters here: threshold sets the sensitivity for the blur check
  // smaller number = less sensitive; default = 180
  int threshold = 180;
  
  return (maxLap <= threshold);
}

@end
