import { NativeModules } from 'react-native';

const { RNOpenCvLibrary } = NativeModules;

export interface CaptureConfig {
  maxFrames?: number;
  debounceTime?: number;
  overlapThreshold?: number;
  angleTolerance?: number;
  yawThreshold?: number;
}

export interface CaptureConditionResult {
  shouldCapture: boolean;
  isAligned: boolean;
  isStable: boolean;
  details: any;
}

export interface DirectionValidationResult {
  isValid: boolean;
  details: any;
}

export interface BufferStatus {
  frameCount: number;
  maxFrames: number;
  isFull: boolean;
  lastCaptureTime: number;
  captureDebounceTime: number;
  frames: any[];
}

export interface OpenCVModule {
  // Legacy methods
  checkForBlurryImage(imageAsBase64: string, callback: (error: any, result: any) => void): void;
  stitchImages(imagesAsBase64: string[]): Promise<string[]>;

  // Capture session management
  initCaptureSession(config: CaptureConfig): Promise<{success: boolean; config: CaptureConfig}>;
  resetCaptureSession(): Promise<{success: boolean; clearedFrames: number}>;

  // Detection and validation
  checkCaptureCondition(
    currentRotation: number[],
    targetRotation: number[],
    stabilityTime: number
  ): Promise<CaptureConditionResult>;

  validateMotionDirection(
    previousRotation: number[] | null,
    currentRotation: number[]
  ): Promise<DirectionValidationResult>;

  // Buffer management
  addImageToBuffer(
    imageBase64: string,
    index: number,
    timestamp: number,
    rotation: number[]
  ): Promise<{success: boolean; frameCount: number; isFull: boolean}>;

  getBufferStatus(): Promise<BufferStatus>;

  // Stitching
  stitchBufferedImages(): Promise<{success: boolean; image: string; frameCount: number}>;
}

export default RNOpenCvLibrary as OpenCVModule;
