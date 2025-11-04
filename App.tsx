import React, { useState, useRef, useEffect } from 'react';
import {
	Dimensions,
	StyleSheet,
	TouchableOpacity,
	View,
	StatusBar,
	Text,
	Image,
	ActivityIndicator,
	ScrollView,
	Alert
} from 'react-native';
import {
	ViroARScene,
	ViroARSceneNavigator,
	ViroSphere,
	ViroSpinner,
	ViroConstants,
	Viro360Image
} from "@reactvision/react-viro";
import ImgToBase64 from 'react-native-image-base64';
import OpenCV from "./OpenCV";

const { height, width } = Dimensions.get("window");

type PointPosition = {
	position: number[]
	rotation: number[]
}

type PictureData = {
	index: number
	imgPath: string
	timestamp?: number
	rotation?: number[]
}

type ARCameraData = {
	cameraTransform: {
		forward: number[]
		position: number[]
		rotation: number[]
		up: number[]
	},
	forward: number[]
	position: number[]
	rotation: number[]
	up: number[]
}

const PATH_POSITIONS: PointPosition[] = [
	{ position: [0, 0, -5], rotation: [0, 0, 0] },
	{ position: [1.5, 0, -5], rotation: [0, -25, 0] },
	{ position: [2.5, 0, -5], rotation: [0, -25, 0] },
	{ position: [3.5, 0, -5], rotation: [0, -43, 0] },
	{ position: [5, 0, -5], rotation: [0, -43, 0] },
	{ position: [5, 0, -3.5], rotation: [0, -60, 0] },
	{ position: [5, 0, -2.5], rotation: [0, -60, 0] },
	{ position: [5, 0, -1.5], rotation: [0, -60, 0] },
	{ position: [5, 0, 0], rotation: [30, 85, 45] },
	{ position: [5, 0, 1.5], rotation: [30, 85, 45] },
	{ position: [5, 0, 2.5], rotation: [176, -64, -170] },
	{ position: [5, 0, 3.5], rotation: [180, 0, -174] },
];

export default function App() {
	const [imgData, setImgData] = useState<PictureData[]>([]);
	const [message, setMessage] = useState('');
	const [currentPhotoIndex, setCurrentPhotoIndex] = useState<number>(0);
	const [viewMode, setViewMode] = useState<boolean>(false);
	const [panoImage, setPanoImage] = useState<string | null>(null);
	const [processing, setProcessing] = useState<boolean>(false);
	const [autoCapture, setAutoCapture] = useState<boolean>(false);
	const [sessionInitialized, setSessionInitialized] = useState<boolean>(false);
	const [frameCount, setFrameCount] = useState<number>(0);
	const [isCapturing, setIsCapturing] = useState<boolean>(false);

	const ARNavigator = useRef<any>();
	const currentPositionRef = useRef<PointPosition>(PATH_POSITIONS[0]);
	const loadingRef = useRef<boolean>(false);
	const showPointRef = useRef<boolean>(true);
	const previousRotationRef = useRef<number[] | null>(null);

	useEffect(() => {
		initializeSession();
	}, []);

	const initializeSession = async () => {
		try {
			const result = await OpenCV.initCaptureSession({
				maxFrames: 12,
				debounceTime: 0.3,
				overlapThreshold: 0.8,
				angleTolerance: 10.0,
				yawThreshold: -5.0
			});
			console.log('[App] Capture session initialized:', result);
			setSessionInitialized(true);
		} catch (error) {
			console.error('[App] Failed to initialize session:', error);
			Alert.alert('Initialization Error', 'Failed to initialize capture session');
		}
	};

	const startAutoCapture = async () => {
		if (!sessionInitialized) {
			Alert.alert('Not Ready', 'Capture session not initialized');
			return;
		}

		try {
			await OpenCV.resetCaptureSession();
			setAutoCapture(true);
			setFrameCount(0);
			setCurrentPhotoIndex(0);
			currentPositionRef.current = PATH_POSITIONS[0];
			previousRotationRef.current = null;
			setMessage('Align with white dot...');
			console.log('[App] Auto-capture started');
		} catch (error) {
			console.error('[App] Failed to start auto-capture:', error);
			Alert.alert('Error', 'Failed to start capture');
		}
	};

	const handleCameraMovement = async (data: ARCameraData) => {
		if (!autoCapture || isCapturing || processing || !sessionInitialized) return;

		try {
			// Validate direction (rightward only)
			if (previousRotationRef.current) {
				const directionResult = await OpenCV.validateMotionDirection(
					previousRotationRef.current,
					data.rotation
				);

				if (!directionResult.isValid) {
					setMessage('Move right only ➡️');
					return;
				}
			}

			// Check alignment and stability
			const captureCondition = await OpenCV.checkCaptureCondition(
				data.rotation,
				currentPositionRef.current.rotation,
				0.3 // 300ms stability
			);

			if (captureCondition.isAligned && !captureCondition.isStable) {
				setMessage('Hold steady...');
			} else if (!captureCondition.isAligned) {
				setMessage(`Frame ${frameCount + 1}/${PATH_POSITIONS.length} - Align with dot`);
			}

			if (captureCondition.shouldCapture) {
				await handleAutoCapture(data.rotation);
			}
		} catch (error) {
			console.error('[App] Camera movement error:', error);
		}
	};

	const handleAutoCapture = async (rotation: number[]) => {
		if (loadingRef.current || isCapturing) return;

		setIsCapturing(true);
		loadingRef.current = true;
		showPointRef.current = false;
		setMessage("Capturing...");

		try {
			// Take screenshot
			const imagePath = await takeScreenshot();
			if (!imagePath) {
				throw new Error('Failed to capture screenshot');
			}

			// Convert to base64
			const base64Image = await ImgToBase64.getBase64String(imagePath);

			// Add to buffer
			const timestamp = Date.now() / 1000;
			const result = await OpenCV.addImageToBuffer(
				base64Image,
				currentPhotoIndex,
				timestamp,
				rotation
			);

			console.log(`[App] Frame ${currentPhotoIndex} added to buffer:`, result);

			// Update state
			const newFrameCount = result.frameCount;
			setFrameCount(newFrameCount);
			previousRotationRef.current = rotation;

			// Move to next position
			if (currentPhotoIndex < PATH_POSITIONS.length - 1) {
				const nextIndex = currentPhotoIndex + 1;
				setCurrentPhotoIndex(nextIndex);
				currentPositionRef.current = PATH_POSITIONS[nextIndex];
				setMessage(`Frame ${newFrameCount}/${PATH_POSITIONS.length} captured! Next position...`);

				setTimeout(() => {
					showPointRef.current = true;
					setMessage(`Frame ${newFrameCount + 1}/${PATH_POSITIONS.length} - Align with dot`);
				}, 500);
			} else {
				// All frames captured
				setAutoCapture(false);
				setMessage(`${newFrameCount} frames captured! Press Finish to stitch.`);
			}

			// Check if buffer is full
			if (result.isFull) {
				setAutoCapture(false);
				setMessage(`Maximum ${newFrameCount} frames captured! Press Finish.`);
			}

		} catch (error) {
			console.error('[App] Auto-capture error:', error);
			setMessage('Capture failed. Retrying...');
		} finally {
			loadingRef.current = false;
			setIsCapturing(false);
		}
	};

	const takeScreenshot = async (): Promise<string | null> => {
		try {
			const retDict = await ARNavigator.current._takeScreenshot(
				`pano_${currentPhotoIndex}`,
				false
			);

			if (!retDict.success) {
				if (retDict.errorCode === ViroConstants.RECORD_ERROR_NO_PERMISSION) {
					Alert.alert('Permission Error', 'Camera permission required');
				}
				return null;
			}

			const imageUrl = "file://" + retDict.url;
			console.log('[App] Screenshot captured:', imageUrl);
			return imageUrl;
		} catch (error) {
			console.error('[App] Screenshot error:', error);
			return null;
		}
	};

	const handleFinish = async () => {
		if (frameCount < 3) {
			Alert.alert(
				'Insufficient Frames',
				`You need at least 3 frames to create a panorama. Currently captured: ${frameCount}`
			);
			return;
		}

		setProcessing(true);
		setAutoCapture(false);
		setMessage('Stitching panorama...');

		try {
			console.log(`[App] Starting stitch of ${frameCount} frames`);
			const result = await OpenCV.stitchBufferedImages();

			console.log('[App] Stitching completed:', {
				frameCount: result.frameCount,
				imageLength: result.image.length
			});

			setPanoImage(result.image);
			setViewMode(true);
			setMessage('');

			// Reset for next capture
			await OpenCV.resetCaptureSession();
			setFrameCount(0);
			setCurrentPhotoIndex(0);
			previousRotationRef.current = null;

		} catch (error: any) {
			console.error('[App] Stitching error:', error);
			Alert.alert(
				'Stitching Failed',
				error.message || 'Unable to stitch images. Try capturing again with better overlap.'
			);
			setMessage('Stitching failed. Try again.');
		} finally {
			setProcessing(false);
		}
	};

	const handleReset = async () => {
		try {
			await OpenCV.resetCaptureSession();
			setAutoCapture(false);
			setFrameCount(0);
			setCurrentPhotoIndex(0);
			setViewMode(false);
			setPanoImage(null);
			setMessage('');
			previousRotationRef.current = null;
			currentPositionRef.current = PATH_POSITIONS[0];
			console.log('[App] Session reset');
		} catch (error) {
			console.error('[App] Reset error:', error);
		}
	};

	const MainScene = () => {
		return (
			<ViroARScene onCameraTransformUpdate={handleCameraMovement}>
				{loadingRef.current && (
					<ViroSpinner
						visible={true}
						position={currentPositionRef.current.position}
					/>
				)}
				{!viewMode && showPointRef.current && (
					<ViroSphere
						heightSegmentCount={20}
						widthSegmentCount={20}
						radius={0.1}
						position={currentPositionRef.current.position}
						visible={true}
					/>
				)}
				{viewMode && panoImage && (
					<Viro360Image
						source={{ uri: `data:image/gif;base64,${panoImage}` }}
						rotation={[0, 45, 0]}
						format="RGBA8"
					/>
				)}
			</ViroARScene>
		);
	};

	const renderControls = () => (
		<View style={styles.controlsContainer}>
			<View style={styles.pathFinder} />

			<View style={styles.messageContainer}>
				<Text style={styles.message}>{message}</Text>
				{(isCapturing || processing) && <ActivityIndicator color='#fff' />}
			</View>

			<View style={styles.statsContainer}>
				<Text style={styles.statsText}>
					Frames: {frameCount}/{PATH_POSITIONS.length}
				</Text>
			</View>

			<View style={styles.buttonRow}>
				{!autoCapture && frameCount === 0 && !viewMode && (
					<TouchableOpacity style={styles.startButton} onPress={startAutoCapture}>
						<Text style={styles.buttonText}>Start Capture</Text>
					</TouchableOpacity>
				)}

				{frameCount >= 3 && !processing && !viewMode && (
					<TouchableOpacity style={styles.finishButton} onPress={handleFinish}>
						<Text style={styles.buttonText}>Finish ({frameCount})</Text>
					</TouchableOpacity>
				)}

				{(autoCapture || frameCount > 0) && !viewMode && (
					<TouchableOpacity style={styles.resetButton} onPress={handleReset}>
						<Text style={styles.buttonText}>Reset</Text>
					</TouchableOpacity>
				)}

				{viewMode && (
					<TouchableOpacity style={styles.resetButton} onPress={handleReset}>
						<Text style={styles.buttonText}>New Capture</Text>
					</TouchableOpacity>
				)}
			</View>
		</View>
	);

	const panoView = (
		<ScrollView horizontal>
			<Image
				source={{ uri: `data:image/png;base64,${panoImage}` }}
				style={{ height: height, width: width * 5 }}
				resizeMode="contain"
			/>
		</ScrollView>
	);

	const arView = !processing ? (
		<>
			<ViroARSceneNavigator
				initialScene={{ scene: MainScene }}
				ref={ARNavigator}
				hdrEnabled={false}
			/>
			{renderControls()}
		</>
	) : (
		<View style={styles.loadingContainer}>
			<ActivityIndicator size="large" color='#fff' />
			<Text style={styles.loadingText}>{message}</Text>
		</View>
	);

	return (
		<View style={{ flex: 1 }}>
			<StatusBar hidden={true} />
			{viewMode ? panoView : arView}
		</View>
	);
}

const styles = StyleSheet.create({
	controlsContainer: {
		...StyleSheet.absoluteFillObject,
		pointerEvents: 'box-none'
	},
	pathFinder: {
		position: 'absolute',
		height: 40,
		width: 40,
		top: height / 2 - 20,
		left: width / 2 - 20,
		borderRadius: 20,
		borderWidth: 2,
		borderColor: 'yellow'
	},
	messageContainer: {
		position: 'absolute',
		top: height / 2 + 30,
		alignSelf: 'center',
		backgroundColor: 'rgba(0,0,0,0.7)',
		paddingHorizontal: 20,
		paddingVertical: 10,
		borderRadius: 20,
		maxWidth: width - 40,
		alignItems: 'center'
	},
	message: {
		color: '#fff',
		fontSize: 16,
		fontWeight: '600',
		textAlign: 'center'
	},
	statsContainer: {
		position: 'absolute',
		top: 50,
		alignSelf: 'center',
		backgroundColor: 'rgba(0,0,0,0.7)',
		paddingHorizontal: 15,
		paddingVertical: 8,
		borderRadius: 15
	},
	statsText: {
		color: '#fff',
		fontSize: 14,
		fontWeight: '600'
	},
	buttonRow: {
		position: 'absolute',
		bottom: 40,
		width: '100%',
		flexDirection: 'row',
		justifyContent: 'center',
		alignItems: 'center',
		gap: 15,
		paddingHorizontal: 20
	},
	startButton: {
		backgroundColor: '#4CAF50',
		paddingHorizontal: 30,
		paddingVertical: 15,
		borderRadius: 30,
		minWidth: 150,
		alignItems: 'center'
	},
	finishButton: {
		backgroundColor: '#FF9800',
		paddingHorizontal: 30,
		paddingVertical: 15,
		borderRadius: 30,
		minWidth: 120,
		alignItems: 'center'
	},
	resetButton: {
		backgroundColor: '#f44336',
		paddingHorizontal: 25,
		paddingVertical: 15,
		borderRadius: 30,
		minWidth: 100,
		alignItems: 'center'
	},
	buttonText: {
		color: '#fff',
		fontSize: 16,
		fontWeight: '700'
	},
	loadingContainer: {
		flex: 1,
		backgroundColor: 'black',
		justifyContent: 'center',
		alignItems: 'center'
	},
	loadingText: {
		color: '#fff',
		fontSize: 18,
		marginTop: 20,
		fontWeight: '600'
	}
});
