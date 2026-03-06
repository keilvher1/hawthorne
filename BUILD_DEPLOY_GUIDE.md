# Hawthorne 빌드 & 배포 가이드

## 빠른 배포 (3단계)

```bash
# 1. 프로젝트 폴더로 이동
cd hawthorne

# 2. Flutter 웹 빌드
flutter build web --release

# 3. Firebase 배포
firebase deploy --only hosting
```

배포 완료 후 접속: **https://hawthorn-973e3.web.app**

---

## 상세 안내

### 사전 요구사항

- Flutter SDK (3.x 이상)
- Firebase CLI (`npm install -g firebase-tools`)
- Firebase 로그인 완료 (`firebase login`)

### 빌드 전 점검

```bash
# 의존성 설치
flutter pub get

# 코드 분석 (에러 확인)
flutter analyze

# 포맷 정리
dart format lib/
```

### 빌드 옵션

```bash
# 기본 릴리스 빌드 (CanvasKit 렌더러)
flutter build web --release

# HTML 렌더러 (파일 크기 작음, 호환성 높음)
flutter build web --release --web-renderer html

# CanvasKit 렌더러 (품질 높음, 기본값)
flutter build web --release --web-renderer canvaskit
```

### Firebase 배포

```bash
# 호스팅만 배포
firebase deploy --only hosting

# 전체 배포 (Firestore 규칙 + Storage 규칙 + 호스팅)
firebase deploy
```

---

## 이번 업데이트에서 추가/수정된 기능

### 새로 구현된 기능
1. **비밀번호 재설정** — 로그인 화면에서 "비밀번호를 잊으셨나요?" 클릭 → 이메일 입력 → 재설정 메일 발송
2. **알림 딥링크** — 알림 클릭 시 해당 화면으로 자동 이동 (퀘스트, 길드, 소셜 등)
3. **동적 알림 배지** — 읽지 않은 알림 수 실시간 표시
4. **길드 XP 누적** — 공부 세션 종료 시 길드에도 XP 자동 적립
5. **도전 자동정산** — 만료된 위클리 챌린지 자동 완료/실패 처리
6. **알림 설정 적용** — 사용자 알림 환경설정에 따라 알림 필터링
7. **프로필 사진 업로드** — 웹/모바일 호환 프로필 사진 업로드 (Firebase Storage)
8. **라이브룸 인테리어** — 스터디룸 입장 시 실시간 멤버 목록, 채팅, 스트림 영역 표시

### 수정된 파일 목록
| 파일 | 변경 내용 |
|------|----------|
| `lib/pages/login_page.dart` | 비밀번호 재설정 다이얼로그 |
| `lib/pages/dashboard_page.dart` | 동적 알림 배지 (StreamBuilder) |
| `lib/pages/notifications_page.dart` | 알림 딥링크 네비게이션 |
| `lib/pages/settings_page.dart` | 프로필 사진 업로드 (웹 호환) |
| `lib/pages/live_stream_page.dart` | 룸 인테리어 페이지, 멤버칩, 채팅 개선 |
| `lib/services/firestore_service.dart` | 길드 XP, 도전 정산, 알림 설정 |

---

## 테스트 계정

| 항목 | 값 |
|------|---|
| 이메일 | testuser@hawthorne.app |
| 비밀번호 | Test1234! |
| UID | cjyPWYs5MbPaYiwHORQ4pQUC96g1 |

---

## 배포 후 테스트 체크리스트

- [ ] 로그인/로그아웃 정상 작동
- [ ] "비밀번호를 잊으셨나요?" → 재설정 이메일 발송
- [ ] HOME 탭: 대시보드 HUD, HP/MP 바, 포커스 게이지
- [ ] STUDY 탭: 카메라, 타이머, 과목 선택, START/END
- [ ] STATUS 탭: 레벨, XP 진행도, 스킬 레이더
- [ ] QUEST 탭: 일일 퀘스트, 주간 도전, 스토어
- [ ] SOCIAL 탭: 소셜 피드, 라이브룸 목록
- [ ] 라이브룸 입장 → 멤버 목록, 채팅, 나가기
- [ ] 알림 아이콘 배지 카운트 표시
- [ ] 알림 클릭 → 해당 화면 이동
- [ ] 설정 → 프로필 사진 변경
- [ ] 공부 세션 종료 → 길드 XP 적립 확인

---

## Firebase 프로젝트 정보

| 항목 | 값 |
|------|---|
| Project ID | hawthorn-973e3 |
| Web App URL | https://hawthorn-973e3.web.app |
| Android App ID | 1:234530370627:android:38c006829c7c3e663e50f6 |
| iOS App ID | 1:234530370627:ios:8e202d5164cabe073e50f6 |
| Web App ID | 1:234530370627:web:a2bd98cb2fd677ea3e50f6 |
