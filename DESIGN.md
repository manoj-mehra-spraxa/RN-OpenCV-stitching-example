# iOS Auto-Stitch Enhancement Design

## Overview
Implement auto-capture panorama system with white-dot alignment detection, rightward-only motion enforcement, multi-image stitching, and manual finish control.

## Architecture

### Component Flow
```
AR Camera (ViroAR)
    ↓ (rotation data)
JS Controller
    ↓ (native bridge)
RNOpenCvLibrary (iOS)
    ↓ (capture queue)
ImageStitcher (OpenCV)
    ↓ (panorama)
JS Preview
```

### Data Flow

#### 1. Auto-Capture Pipeline
```
Camera Rotation Event → White-Dot Overlap Check → Stability Timer (300ms) → Capture Trigger → Image Buffer
```

#### 2. Direction Enforcement
```
Previous Rotation → Current Rotation → Delta Calculation → Rightward Validation → Allow/Reject Capture
```

#### 3. Stitching Pipeline
```
Image Buffer (ordered) → OpenCV Stitcher → Sequential/Batch Processing → Final Panorama → Base64 Result
```

## Native iOS Module Design

### New Methods (RNOpenCvLibrary.h/mm)

#### Auto-Capture Detection
```objc
// Initialize capture session with config
RCT_EXPORT_METHOD(initCaptureSession:(NSDictionary *)config
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)

// Check if current rotation triggers capture
RCT_EXPORT_METHOD(checkCaptureCondition:(NSArray *)currentRotation
                  targetRotation:(NSArray *)targetRotation
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)

// Add captured image to buffer
RCT_EXPORT_METHOD(addImageToBuffer:(NSString *)imageBase64
                  index:(NSInteger)index
                  timestamp:(NSNumber *)timestamp
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
```

#### Direction Validation
```objc
// Validate motion is rightward only
RCT_EXPORT_METHOD(validateMotionDirection:(NSArray *)previousRotation
                  currentRotation:(NSArray *)currentRotation
                  resolver:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
```

#### Multi-Image Stitching
```objc
// Stitch buffered images (enhanced from existing)
RCT_EXPORT_METHOD(stitchBufferedImages:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)

// Get current buffer status
RCT_EXPORT_METHOD(getBufferStatus:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)

// Clear buffer and reset session
RCT_EXPORT_METHOD(resetCaptureSession:(RCTPromiseResolveBlock)resolve
                  rejecter:(RCTPromiseRejectBlock)reject)
```

### Internal Classes

#### CaptureBuffer Manager
```objc
@interface CaptureBufferManager : NSObject

@property (nonatomic, strong) NSMutableArray<CapturedFrame *> *frameBuffer;
@property (nonatomic, assign) NSInteger maxFrames; // Default: 12
@property (nonatomic, assign) NSTimeInterval captureDebounceTime; // Default: 300ms

- (BOOL)addFrame:(UIImage *)image
          index:(NSInteger)index
      timestamp:(NSTimeInterval)timestamp;
- (NSArray<UIImage *> *)getOrderedImages;
- (void)clearBuffer;
- (NSDictionary *)getStatus;

@end
```

#### CapturedFrame Model
```objc
@interface CapturedFrame : NSObject

@property (nonatomic, strong) UIImage *image;
@property (nonatomic, assign) NSInteger index;
@property (nonatomic, assign) NSTimeInterval timestamp;
@property (nonatomic, strong) NSArray *rotation;

@end
```

#### AlignmentDetector
```objc
@interface AlignmentDetector : NSObject

@property (nonatomic, assign) CGFloat overlapThreshold; // Default: 0.8 (80%)
@property (nonatomic, assign) CGFloat angleTolerance; // Default: 10.0 degrees

- (BOOL)isAligned:(NSArray *)currentRotation
    targetRotation:(NSArray *)targetRotation;
- (CGFloat)calculateOverlap:(NSArray *)rotation1
                  rotation2:(NSArray *)rotation2;

@end
```

#### DirectionValidator
```objc
@interface DirectionValidator : NSObject

// Returns YES if motion is rightward, NO otherwise
- (BOOL)isRightwardMotion:(NSArray *)previousRotation
          currentRotation:(NSArray *)currentRotation;

// Get yaw delta (horizontal rotation)
- (CGFloat)getYawDelta:(NSArray *)previousRotation
       currentRotation:(NSArray *)currentRotation;

@end
```

## JavaScript Bridge Design

### New State Management
```typescript
interface CaptureState {
  isCapturing: boolean;
  autoCapture: boolean;
  frameBuffer: CapturedFrame[];
  currentIndex: number;
  maxFrames: number;
  lastCaptureTime: number;
  previousRotation: number[] | null;
}

interface CapturedFrame {
  index: number;
  imgPath: string;
  timestamp: number;
  rotation: number[];
}
```

### Enhanced App.tsx Methods

#### Auto-Capture Handler
```typescript
const handleCameraMovement = async (data: ARCameraData) => {
  if (!autoCapture || isProcessing) return;

  // Check direction validity
  const isValidDirection = await OpenCV.validateMotionDirection(
    previousRotation,
    data.rotation
  );

  if (!isValidDirection) {
    setMessage("Move right only");
    return;
  }

  // Check alignment with debounce
  const shouldCapture = await OpenCV.checkCaptureCondition(
    data.rotation,
    currentPosition.rotation
  );

  if (shouldCapture && !captureDebounceActive) {
    await triggerAutoCapture(data.rotation);
  }
};
```

#### Finish Button Handler
```typescript
const handleFinish = async () => {
  if (frameBuffer.length < 3) {
    alert("Capture at least 3 frames");
    return;
  }

  setProcessing(true);
  setMessage("Stitching panorama...");

  try {
    const result = await OpenCV.stitchBufferedImages();
    setPanoImage(result);
    setViewMode(true);
  } catch (error) {
    alert("Stitching failed: " + error.message);
  } finally {
    setProcessing(false);
  }
};
```

## Acceptance Criteria

### 1. Auto-Capture Trigger
- **Condition**: White-dot overlap ≥ 80% AND stable for 300ms
- **Test**: Rotate camera to align with white dot, verify auto-capture after 300ms
- **Validation**: Check timestamp delta between detection and capture

### 2. Rightward-Only Motion
- **Condition**: Yaw delta > 0 (rightward) or within tolerance
- **Test**: Move camera left, verify capture blocked with message
- **Validation**: Log direction deltas, ensure negative deltas reject capture

### 3. Multi-Image Stitching
- **Condition**: Support ≥ 3 frames with proper ordering
- **Test**: Capture 5+ frames in sequence, verify seamless panorama
- **Validation**: Check frame order in buffer before stitching

### 4. Finish Button
- **Condition**: Manual trigger available at any time with ≥ 3 frames
- **Test**: Press finish button after 4 captures, verify final stitch
- **Validation**: Ensure button is always visible during capture

### 5. Performance & Safety
- **Frame Limit**: Max 12 frames, warn at 10
- **Memory**: Clear buffer on reset, compress images if needed
- **Disk Space**: Check available space before capture
- **Debounce**: 300ms minimum between captures
- **Error Handling**: Graceful failure with user feedback

## File Changes

### New Files
- `ios/OpenCV/CaptureBufferManager.h`
- `ios/OpenCV/CaptureBufferManager.m`
- `ios/OpenCV/AlignmentDetector.h`
- `ios/OpenCV/AlignmentDetector.m`
- `ios/OpenCV/DirectionValidator.h`
- `ios/OpenCV/DirectionValidator.m`

### Modified Files
- `ios/OpenCV/RNOpenCvLibrary.h` - Add new method signatures
- `ios/OpenCV/RNOpenCvLibrary.mm` - Implement new methods
- `App.tsx` - Add auto-capture logic and finish button
- `OpenCV.js` - Add TypeScript method declarations

## Implementation Phases

### Phase 1: Native Foundation (Commit: "feat: add capture buffer management")
- Implement `CaptureBufferManager` class
- Implement `CapturedFrame` model
- Add buffer management methods to RNOpenCvLibrary
- Test buffer operations in isolation

### Phase 2: Alignment Detection (Commit: "feat: add white-dot alignment detection")
- Implement `AlignmentDetector` class
- Add rotation comparison logic
- Expose alignment check method to JS
- Test threshold accuracy

### Phase 3: Direction Validation (Commit: "feat: add rightward motion validation")
- Implement `DirectionValidator` class
- Add yaw delta calculation
- Expose validation method to JS
- Test direction detection

### Phase 4: JS Integration (Commit: "feat: integrate auto-capture in UI")
- Update App.tsx with auto-capture handler
- Add state management for buffer
- Implement debouncing
- Add user feedback messages

### Phase 5: Finish Button (Commit: "feat: add finish button and final stitch")
- Add finish button UI component
- Implement finish handler
- Connect to native stitch method
- Add frame count validation

### Phase 6: Optimization (Commit: "perf: add safety checks and optimizations")
- Add frame limit enforcement
- Implement memory management
- Add error handling
- Add logging for debugging

## Success Metrics

1. **Auto-Capture Accuracy**: ≥ 95% correct trigger rate when aligned
2. **Direction Detection**: ≥ 98% accuracy in blocking leftward motion
3. **Stitching Quality**: Seamless blending for 3-12 frames
4. **Performance**: < 3s stitch time for 6 frames on iPhone 11
5. **Memory**: < 150MB peak usage for 12 frames
6. **User Experience**: Clear feedback at every step

## Error Handling

### Native Layer
```objc
// Insufficient frames
@"ERR_INSUFFICIENT_FRAMES" - "Need at least 3 frames to stitch"

// Buffer full
@"ERR_BUFFER_FULL" - "Maximum 12 frames reached"

// Stitching failure
@"ERR_STITCH_FAILED" - "OpenCV stitching failed: [reason]"

// Invalid direction
@"ERR_INVALID_DIRECTION" - "Motion must be rightward only"
```

### JS Layer
- Show toast/alert for all errors
- Maintain capture state consistency
- Allow retry without full reset

## Testing Strategy

1. **Unit Tests** (Native)
   - AlignmentDetector threshold calculations
   - DirectionValidator delta calculations
   - CaptureBufferManager ordering

2. **Integration Tests** (Native)
   - Full capture flow with mock images
   - Stitching with various frame counts

3. **Manual Tests** (iOS Device)
   - Real AR capture with alignment
   - Direction rejection scenarios
   - Finish button at various frame counts
   - Memory usage monitoring

## Next Steps

1. Create native classes (Phase 1)
2. Implement detection logic (Phases 2-3)
3. Bridge to JS (Phase 4)
4. Add UI controls (Phase 5)
5. Optimize & test (Phase 6)
