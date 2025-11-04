# Xcode Project Setup Instructions

## Adding New Native Files to Xcode

The following files need to be added to the Xcode project manually:

### New Files to Add
```
ios/OpenCV/CapturedFrame.h
ios/OpenCV/CapturedFrame.m
ios/OpenCV/CaptureBufferManager.h
ios/OpenCV/CaptureBufferManager.m
ios/OpenCV/AlignmentDetector.h
ios/OpenCV/AlignmentDetector.m
ios/OpenCV/DirectionValidator.h
ios/OpenCV/DirectionValidator.m
```

### Step-by-Step Instructions

#### Option 1: Automatic (Using Xcode)

1. **Open Xcode Project**
   ```bash
   cd ios
   open openCVRN.xcworkspace
   ```

2. **Add Files to Project**
   - Right-click on the `OpenCV` folder in the Project Navigator
   - Select "Add Files to 'openCVRN'..."
   - Navigate to `ios/OpenCV/`
   - Select all 8 new files (the ones listed above)
   - **Important Options:**
     - ✅ Check "Copy items if needed"
     - ✅ Check "Create groups"
     - ✅ Ensure "openCVRN" target is selected
   - Click "Add"

3. **Verify Files Added**
   - Expand the `OpenCV` folder in Project Navigator
   - All 8 files should be visible
   - Each .m file should have a target membership checkbox checked

4. **Build Project**
   ```bash
   cd ios
   pod install  # If needed
   xcodebuild -workspace openCVRN.xcworkspace -scheme openCVRN clean build
   ```

#### Option 2: Manual (Editing project.pbxproj)

If you prefer to manually edit the Xcode project file:

1. **Close Xcode** (important!)

2. **Run the automated script** (if available):
   ```bash
   cd ios
   # This script would add files to project.pbxproj
   # Note: You may need to create this script or use a tool like xcodeproj gem
   ```

3. **Or manually edit** `ios/openCVRN.xcodeproj/project.pbxproj`:
   - Add file references in the `PBXFileReference` section
   - Add to the `PBXGroup` for OpenCV folder
   - Add to `PBXBuildFile` section
   - Add to `PBXSourcesBuildPhase` for compilation

   (This is error-prone and not recommended unless you're experienced with Xcode project files)

### Verification

After adding files, verify they compile:

```bash
cd ios
xcodebuild -workspace openCVRN.xcworkspace \
  -scheme openCVRN \
  -configuration Debug \
  -sdk iphonesimulator \
  clean build
```

Expected output: `BUILD SUCCEEDED`

If you see compilation errors:
- Check that all .h files are in the "Headers" section
- Check that all .m files are in "Compile Sources"
- Verify import statements in RNOpenCvLibrary.mm

## Build and Run

### Using React Native CLI

```bash
# Clean and rebuild
cd ios
rm -rf ~/Library/Developer/Xcode/DerivedData/openCVRN-*
cd ..

# Run on iOS simulator
npm run ios
# or
yarn ios

# Run on specific device
npx react-native run-ios --device "Your iPhone Name"
```

### Using Xcode Directly

1. Open `ios/openCVRN.xcworkspace` in Xcode
2. Select your device or simulator
3. Press Cmd+R to build and run

## Troubleshooting

### Error: "Use of undeclared identifier 'CaptureBufferManager'"

**Solution:** File not added to project or not in compile sources
```bash
# In Xcode:
1. Select openCVRN project in Navigator
2. Select openCVRN target
3. Go to "Build Phases" > "Compile Sources"
4. Click "+" and add missing .m files
```

### Error: "Cannot find interface declaration for 'RNOpenCvLibrary'"

**Solution:** Check imports in RNOpenCvLibrary.mm:
```objc
#import "CaptureBufferManager.h"
#import "AlignmentDetector.h"
#import "DirectionValidator.h"
#import "CapturedFrame.h"
```

### Error: "Linker command failed"

**Solution:** Clean build folder
```bash
cd ios
xcodebuild -workspace openCVRN.xcworkspace \
  -scheme openCVRN \
  clean

# Then rebuild
xcodebuild -workspace openCVRN.xcworkspace \
  -scheme openCVRN \
  build
```

### Error: "Module 'OpenCV' not found"

**Solution:** Reinstall pods
```bash
cd ios
rm -rf Pods Podfile.lock
pod install
```

## Testing the Implementation

### 1. Check Native Methods Available

Add this to your JS code temporarily:
```javascript
useEffect(() => {
  console.log('OpenCV methods:', Object.keys(OpenCV));
}, []);
```

You should see:
- `initCaptureSession`
- `checkCaptureCondition`
- `validateMotionDirection`
- `addImageToBuffer`
- `getBufferStatus`
- `stitchBufferedImages`
- `resetCaptureSession`

### 2. Test Capture Session Init

```javascript
const testInit = async () => {
  try {
    const result = await OpenCV.initCaptureSession({
      maxFrames: 12,
      debounceTime: 0.3
    });
    console.log('Init result:', result);
  } catch (error) {
    console.error('Init error:', error);
  }
};
```

Expected output:
```json
{
  "success": true,
  "config": {
    "maxFrames": 12,
    "debounceTime": 0.3,
    "overlapThreshold": 0.8,
    "angleTolerance": 10,
    "yawThreshold": -5
  }
}
```

### 3. Check Native Logs

In Xcode console, you should see:
```
[RNOpenCv] Capture session initialized: maxFrames=12, debounce=300ms
[CaptureBuffer] ...
[AlignmentDetector] ...
[DirectionValidator] ...
```

## Performance Tuning

### Adjust Capture Parameters

In `App.tsx`, modify the config:

```typescript
await OpenCV.initCaptureSession({
  maxFrames: 8,              // Reduce for faster stitching
  debounceTime: 0.2,         // Faster captures (less stable)
  overlapThreshold: 0.75,    // Lower threshold (less strict)
  angleTolerance: 12.0,      // Larger tolerance (easier align)
  yawThreshold: -3.0         // Allow more leftward drift
});
```

### Memory Management

The buffer automatically manages memory by:
- Limiting to `maxFrames` (default 12)
- Clearing on reset
- Enforcing debounce to prevent rapid captures

To reduce memory usage:
- Lower `maxFrames` to 6-8
- Compress images before adding to buffer (future enhancement)

## Next Steps

1. **Test on Device:**
   ```bash
   npx react-native run-ios --device
   ```

2. **Capture Test Panorama:**
   - Press "Start Capture"
   - Align with white dots (move rightward)
   - Wait for auto-capture on each position
   - Press "Finish" after 3+ frames
   - Verify panorama quality

3. **Optimize Parameters:**
   - Adjust alignment tolerance based on device shake
   - Tune debounce time for your use case
   - Test with different frame counts (3-12)

## Additional Resources

- [React Native iOS Integration](https://reactnative.dev/docs/native-modules-ios)
- [OpenCV iOS Documentation](https://docs.opencv.org/4.x/d5/da5/tutorial_ios_introduction.html)
- [Xcode Build Settings](https://developer.apple.com/documentation/xcode/build-settings-reference)
