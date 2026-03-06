/// 패턴 기반 분석 결과 (히스토리 버퍼에서 도출)
class PatternAnalysis {
  final double blinkRate; // 분당 깜빡임 횟수
  final double avgEyeOpenness; // 평균 눈 뜸 정도
  final double headMovementFreq; // 고개 움직임 빈도
  final double avgHeadDeviation; // 평균 고개 돌림 각도
  final bool isDrowsy; // 졸음 패턴 감지
  final bool isFidgeting; // 안절부절 패턴 감지
  final double patternFocusScore; // 패턴 기반 집중도

  PatternAnalysis({
    required this.blinkRate,
    required this.avgEyeOpenness,
    required this.headMovementFreq,
    required this.avgHeadDeviation,
    required this.isDrowsy,
    required this.isFidgeting,
    required this.patternFocusScore,
  });
}
