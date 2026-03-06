import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import '../config/env_config.dart';

/// 공부 상태 판별 결과
enum StudyStatus {
  studying,    // 공부 중
  distracted,  // 딴짓 중
  sleeping,    // 졸고 있음
  absent,      // 자리비움
  unknown,     // 판별 불가
}

/// Gemini Vision API 에러 유형
enum GeminiErrorType {
  none,
  noApiKey,
  noNetwork,
  timeout,
  rateLimited,
  authError,
  serverError,
  parseError,
  unknown,
}

/// Gemini Vision API를 사용한 공부 상태 판별 결과 모델
class StudyAnalysisResult {
  final StudyStatus status;
  final double confidence;
  final String description;
  final DateTime analyzedAt;
  final GeminiErrorType errorType;

  StudyAnalysisResult({
    required this.status,
    required this.confidence,
    required this.description,
    DateTime? analyzedAt,
    this.errorType = GeminiErrorType.none,
  }) : analyzedAt = analyzedAt ?? DateTime.now();

  bool get isError => errorType != GeminiErrorType.none;

  Map<String, dynamic> toMap() {
    return {
      'status': status.name,
      'confidence': confidence,
      'description': description,
      'analyzedAt': analyzedAt.toIso8601String(),
    };
  }

  factory StudyAnalysisResult.fromMap(Map<String, dynamic> map) {
    return StudyAnalysisResult(
      status: StudyStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => StudyStatus.unknown,
      ),
      confidence: (map['confidence'] as num).toDouble(),
      description: map['description'] ?? '',
      analyzedAt: DateTime.parse(map['analyzedAt']),
    );
  }

  factory StudyAnalysisResult.unknown() {
    return StudyAnalysisResult(
      status: StudyStatus.unknown,
      confidence: 0.0,
      description: '분석할 수 없습니다.',
    );
  }

  factory StudyAnalysisResult.error(GeminiErrorType type, String message) {
    return StudyAnalysisResult(
      status: StudyStatus.unknown,
      confidence: 0.0,
      description: message,
      errorType: type,
    );
  }
}

/// Gemini 2.0 Flash Vision API를 통한 공부 상태 판별 서비스
///
/// 특징:
/// - 지수 백오프 재시도 (최대 3회)
/// - HTTP 타임아웃 (15초)
/// - 네트워크 연결 확인
/// - 이전 상태 컨텍스트 기반 적응형 프롬프트
/// - 에러 유형별 분류 및 리포팅
/// - 연속 에러 추적
class GeminiVisionService {
  static const String _baseUrl =
      'https://generativelanguage.googleapis.com/v1beta';
  static const Duration _httpTimeout = Duration(seconds: 15);
  static const int _maxRetries = 3;

  final String _apiKey;
  final String _model;

  // ── 에러 추적 ──
  int _consecutiveErrors = 0;
  GeminiErrorType _lastErrorType = GeminiErrorType.none;
  DateTime? _lastSuccessfulAnalysis;
  DateTime? _lastRateLimitedAt;

  int get consecutiveErrors => _consecutiveErrors;
  GeminiErrorType get lastErrorType => _lastErrorType;
  DateTime? get lastSuccessfulAnalysis => _lastSuccessfulAnalysis;
  bool get isAvailable =>
      _apiKey.isNotEmpty &&
      _consecutiveErrors < 5 &&
      !_isRateLimited;

  bool get _isRateLimited {
    if (_lastRateLimitedAt == null) return false;
    return DateTime.now().difference(_lastRateLimitedAt!).inMinutes < 5;
  }

  GeminiVisionService({String? apiKey, String? model})
      : _apiKey = apiKey ?? EnvConfig.geminiApiKey,
        _model = model ?? EnvConfig.geminiModel;

  /// 네트워크 연결 확인
  Future<bool> _checkConnectivity() async {
    try {
      final result = await Connectivity().checkConnectivity();
      return !result.contains(ConnectivityResult.none);
    } catch (_) {
      return true; // 확인 실패 시 시도는 해봄
    }
  }

  /// 카메라 이미지를 분석하여 공부 상태를 판별합니다.
  /// [imageBytes] - 카메라에서 캡처한 이미지 (JPEG)
  /// [previousStatus] - 이전 상태 (컨텍스트 제공)
  /// [mimeType] - 이미지 MIME 타입
  Future<StudyAnalysisResult> analyzeStudyStatus(
    Uint8List imageBytes, {
    StudyStatus? previousStatus,
    String mimeType = 'image/jpeg',
  }) async {
    // API 키 확인
    if (_apiKey.isEmpty) {
      return StudyAnalysisResult.error(
        GeminiErrorType.noApiKey,
        'Gemini API 키가 설정되지 않았습니다.',
      );
    }

    // 레이트 리밋 체크
    if (_isRateLimited) {
      return StudyAnalysisResult.error(
        GeminiErrorType.rateLimited,
        'API 요청 제한 중입니다. 잠시 후 재시도합니다.',
      );
    }

    // 네트워크 확인
    final connected = await _checkConnectivity();
    if (!connected) {
      return StudyAnalysisResult.error(
        GeminiErrorType.noNetwork,
        '네트워크 연결이 없습니다. ML Kit 모드로 전환합니다.',
      );
    }

    // 지수 백오프 재시도
    for (int attempt = 0; attempt < _maxRetries; attempt++) {
      if (attempt > 0) {
        // 지수 백오프: 1초, 2초, 4초
        await Future.delayed(Duration(milliseconds: 1000 * (1 << attempt)));
      }

      try {
        final result = await _performAnalysis(
          imageBytes,
          previousStatus: previousStatus,
          mimeType: mimeType,
        );

        if (!result.isError) {
          _consecutiveErrors = 0;
          _lastErrorType = GeminiErrorType.none;
          _lastSuccessfulAnalysis = DateTime.now();
          return result;
        }

        // 재시도 불가능한 에러면 바로 반환
        if (result.errorType == GeminiErrorType.authError ||
            result.errorType == GeminiErrorType.noApiKey) {
          _lastErrorType = result.errorType;
          _consecutiveErrors++;
          return result;
        }

        // 레이트 리밋이면 쿨다운 설정
        if (result.errorType == GeminiErrorType.rateLimited) {
          _lastRateLimitedAt = DateTime.now();
          _lastErrorType = result.errorType;
          _consecutiveErrors++;
          return result;
        }

        // 마지막 시도면 에러 반환
        if (attempt == _maxRetries - 1) {
          _lastErrorType = result.errorType;
          _consecutiveErrors++;
          return result;
        }
      } catch (e) {
        if (attempt == _maxRetries - 1) {
          _consecutiveErrors++;
          _lastErrorType = GeminiErrorType.unknown;
          return StudyAnalysisResult.error(
            GeminiErrorType.unknown,
            '분석 중 오류: $e',
          );
        }
      }
    }

    return StudyAnalysisResult.unknown();
  }

  /// 실제 API 호출 수행
  Future<StudyAnalysisResult> _performAnalysis(
    Uint8List imageBytes, {
    StudyStatus? previousStatus,
    String mimeType = 'image/jpeg',
  }) async {
    final base64Image = base64Encode(imageBytes);

    final requestBody = {
      'contents': [
        {
          'parts': [
            {
              'text': _buildPrompt(previousStatus: previousStatus),
            },
            {
              'inline_data': {
                'mime_type': mimeType,
                'data': base64Image,
              },
            },
          ],
        },
      ],
      'generationConfig': {
        'temperature': 0.1,
        'topK': 1,
        'topP': 0.95,
        'maxOutputTokens': 256,
        'responseMimeType': 'application/json',
      },
      'safetySettings': [
        {
          'category': 'HARM_CATEGORY_HARASSMENT',
          'threshold': 'BLOCK_NONE',
        },
        {
          'category': 'HARM_CATEGORY_HATE_SPEECH',
          'threshold': 'BLOCK_NONE',
        },
        {
          'category': 'HARM_CATEGORY_SEXUALLY_EXPLICIT',
          'threshold': 'BLOCK_NONE',
        },
        {
          'category': 'HARM_CATEGORY_DANGEROUS_CONTENT',
          'threshold': 'BLOCK_NONE',
        },
      ],
    };

    final http.Response response;
    try {
      response = await http
          .post(
            Uri.parse(
              '$_baseUrl/models/$_model:generateContent?key=$_apiKey',
            ),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(requestBody),
          )
          .timeout(_httpTimeout);
    } on TimeoutException {
      return StudyAnalysisResult.error(
        GeminiErrorType.timeout,
        'API 응답 시간 초과 (${_httpTimeout.inSeconds}초)',
      );
    } catch (e) {
      return StudyAnalysisResult.error(
        GeminiErrorType.noNetwork,
        '네트워크 오류: $e',
      );
    }

    switch (response.statusCode) {
      case 200:
        return _parseResponse(response.body);
      case 401:
      case 403:
        return StudyAnalysisResult.error(
          GeminiErrorType.authError,
          'API 인증 실패. API 키를 확인하세요.',
        );
      case 429:
        return StudyAnalysisResult.error(
          GeminiErrorType.rateLimited,
          'API 요청 한도 초과. 잠시 후 재시도합니다.',
        );
      case 500:
      case 502:
      case 503:
        return StudyAnalysisResult.error(
          GeminiErrorType.serverError,
          'Gemini 서버 오류 (${response.statusCode})',
        );
      default:
        return StudyAnalysisResult.error(
          GeminiErrorType.unknown,
          'API 오류: ${response.statusCode}',
        );
    }
  }

  /// 공부 상태 판별을 위한 적응형 프롬프트
  String _buildPrompt({StudyStatus? previousStatus}) {
    final contextLine = previousStatus != null
        ? '\n\n이전 감지 상태: "${previousStatus.name}". 상태 변화가 있다면 더 높은 confidence를 부여하세요.'
        : '';

    return '''당신은 공부 감시 AI입니다. 이미지를 분석하여 사용자의 현재 상태를 정확히 판별하세요.

다음 4가지 상태 중 하나로 분류하세요:
1. "studying" - 책/노트북/태블릿을 보며 공부하고 있음. 바른 자세로 앉아 학습 자료에 집중. 펜을 들고 필기 중이거나 화면을 주시하고 있음.
2. "distracted" - 자리에 있지만 공부하지 않음. 스마트폰 사용, 멍하니 다른 곳을 보고 있음, 잡담 중, 음식 섭취 중.
3. "sleeping" - 엎드려 자고 있음, 눈을 감고 있음, 고개를 떨구고 졸고 있는 상태, 눈이 반쯤 감긴 상태.
4. "absent" - 자리에 아무도 없음. 사람이 보이지 않음. 빈 의자/책상만 보임.$contextLine

반드시 아래 JSON 형식으로만 응답하세요:
{"status": "studying | distracted | sleeping | absent", "confidence": 0.0~1.0, "description": "판별 근거를 한국어로 간단히 설명"}''';
  }

  /// Gemini API 응답을 파싱합니다.
  StudyAnalysisResult _parseResponse(String responseBody) {
    try {
      final jsonResponse = jsonDecode(responseBody);
      final candidates = jsonResponse['candidates'] as List?;

      if (candidates == null || candidates.isEmpty) {
        // Safety filter로 차단된 경우
        final promptFeedback = jsonResponse['promptFeedback'];
        if (promptFeedback != null) {
          final blockReason = promptFeedback['blockReason'] as String?;
          if (blockReason != null) {
            return StudyAnalysisResult.error(
              GeminiErrorType.parseError,
              'Safety filter 차단: $blockReason',
            );
          }
        }
        return StudyAnalysisResult.unknown();
      }

      final content = candidates[0]['content'];
      if (content == null) return StudyAnalysisResult.unknown();

      final parts = content['parts'] as List?;
      if (parts == null || parts.isEmpty) return StudyAnalysisResult.unknown();

      final text = parts[0]['text'] as String;

      // JSON 파싱 (markdown 코드블록 제거)
      String cleanJson = text.trim();
      if (cleanJson.startsWith('```')) {
        cleanJson = cleanJson.replaceAll(RegExp(r'^```\w*\n?'), '');
        cleanJson = cleanJson.replaceAll(RegExp(r'\n?```$'), '');
        cleanJson = cleanJson.trim();
      }

      final resultJson = jsonDecode(cleanJson) as Map<String, dynamic>;

      final statusStr = resultJson['status'] as String? ?? 'unknown';
      final confidence = (resultJson['confidence'] as num?)?.toDouble() ?? 0.0;
      final description = resultJson['description'] as String? ?? '';

      return StudyAnalysisResult(
        status: _parseStatus(statusStr),
        confidence: confidence.clamp(0.0, 1.0),
        description: description,
      );
    } catch (e) {
      return StudyAnalysisResult.error(
        GeminiErrorType.parseError,
        '응답 파싱 실패: $e',
      );
    }
  }

  StudyStatus _parseStatus(String status) {
    switch (status.toLowerCase().trim()) {
      case 'studying':
        return StudyStatus.studying;
      case 'distracted':
        return StudyStatus.distracted;
      case 'sleeping':
        return StudyStatus.sleeping;
      case 'absent':
        return StudyStatus.absent;
      default:
        return StudyStatus.unknown;
    }
  }

  /// 에러 카운터 리셋
  void resetErrors() {
    _consecutiveErrors = 0;
    _lastErrorType = GeminiErrorType.none;
    _lastRateLimitedAt = null;
  }
}
