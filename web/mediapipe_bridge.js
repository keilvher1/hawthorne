/**
 * MediaPipe Face Landmarker JS Bridge
 *
 * Dart ↔ JS interop bridge for MediaPipe Face Landmarker.
 * Provides face detection with blendshapes (eye blink) and
 * transformation matrix (head pose) for study monitoring.
 */

let faceLandmarker = null;
let lastVideoTime = -1;

/**
 * Initialize the MediaPipe Face Landmarker.
 * @returns {Promise<boolean>} true if initialization succeeded
 */
async function initMediaPipeFaceLandmarker() {
  try {
    const { FaceLandmarker, FilesetResolver } = await import(
      "https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.18/vision_bundle.mjs"
    );

    const filesetResolver = await FilesetResolver.forVisionTasks(
      "https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.18/wasm"
    );

    faceLandmarker = await FaceLandmarker.createFromOptions(filesetResolver, {
      baseOptions: {
        modelAssetPath:
          "https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task",
        delegate: "GPU",
      },
      runningMode: "VIDEO",
      numFaces: 1,
      outputFaceBlendshapes: true,
      outputFacialTransformationMatrixes: true,
    });

    console.log("[Hawthorne] MediaPipe Face Landmarker initialized");
    return true;
  } catch (e) {
    console.error("[Hawthorne] Failed to init MediaPipe:", e);
    return false;
  }
}

/**
 * Detect face from a video element.
 * @param {HTMLVideoElement} videoElement
 * @returns {Object|null} Detection result with eye/head/smile data
 */
function detectFaceFromVideo(videoElement) {
  if (!faceLandmarker || !videoElement) return null;
  if (videoElement.readyState < 2) return null; // HAVE_CURRENT_DATA

  const currentTime = videoElement.currentTime;
  // Avoid processing the same frame twice
  if (currentTime === lastVideoTime) return null;
  lastVideoTime = currentTime;

  try {
    const results = faceLandmarker.detectForVideo(videoElement, performance.now());

    if (!results || !results.faceLandmarks || results.faceLandmarks.length === 0) {
      return { faceDetected: false };
    }

    // ── Blendshapes → Eye open probability ──
    let leftEyeOpen = 1.0;
    let rightEyeOpen = 1.0;
    let smileProb = 0.0;

    if (results.faceBlendshapes && results.faceBlendshapes.length > 0) {
      const bs = results.faceBlendshapes[0].categories;

      for (const cat of bs) {
        switch (cat.categoryName) {
          case "eyeBlinkLeft":
            leftEyeOpen = 1.0 - cat.score;
            break;
          case "eyeBlinkRight":
            rightEyeOpen = 1.0 - cat.score;
            break;
          case "mouthSmileLeft":
          case "mouthSmileRight":
            smileProb = Math.max(smileProb, cat.score);
            break;
        }
      }
    }

    // ── Transformation matrix → Euler angles ──
    let headYaw = 0.0; // Y axis rotation (left-right)
    let headRoll = 0.0; // Z axis rotation (tilt)

    if (
      results.facialTransformationMatrixes &&
      results.facialTransformationMatrixes.length > 0
    ) {
      const matrix = results.facialTransformationMatrixes[0].data;
      // 4x4 column-major matrix
      // Extract Euler angles from rotation matrix (first 3x3 block)
      // matrix layout (column-major): [m00, m10, m20, m30, m01, m11, m21, m31, m02, m12, m22, m32, ...]
      const m00 = matrix[0],
        m10 = matrix[1],
        m20 = matrix[2];
      const m01 = matrix[4],
        m11 = matrix[5],
        m21 = matrix[6];
      const m02 = matrix[8],
        m12 = matrix[9],
        m22 = matrix[10];

      // Yaw (Y rotation) — atan2(m20, m00)
      headYaw = Math.atan2(m20, m00) * (180 / Math.PI);
      // Roll (Z rotation) — atan2(m10, m11)
      headRoll = Math.atan2(m10, m11) * (180 / Math.PI);
    }

    return {
      faceDetected: true,
      leftEyeOpenProbability: leftEyeOpen,
      rightEyeOpenProbability: rightEyeOpen,
      headEulerAngleY: headYaw,
      headEulerAngleZ: headRoll,
      smilingProbability: smileProb,
    };
  } catch (e) {
    console.error("[Hawthorne] Detection error:", e);
    return null;
  }
}

// Expose to global scope for Dart JS interop
window.initMediaPipeFaceLandmarker = initMediaPipeFaceLandmarker;
window.detectFaceFromVideo = detectFaceFromVideo;
