# Google 로그인 웹 버전 설정 가이드

프로젝트 ID: `hawthorn-973e3`
Auth Domain: `hawthorn-973e3.firebaseapp.com`

---

## 1. Firebase Console 설정

### 1-1. Google 로그인 Provider 활성화

1. [Firebase Console](https://console.firebase.google.com) 접속
2. `hawthorn-973e3` 프로젝트 선택
3. 왼쪽 메뉴 → **Build** → **Authentication**
4. **Sign-in method** 탭 클릭
5. **Google** 항목 클릭 → **사용 설정 (Enable)** 토글 ON
6. **프로젝트 지원 이메일** 선택 (본인 이메일)
7. **저장** 클릭

### 1-2. 승인된 도메인 추가

1. Authentication → **Settings** 탭
2. **승인된 도메인 (Authorized domains)** 섹션 확인
3. 기본적으로 아래 도메인이 등록되어 있어야 합니다:
   - `localhost`
   - `hawthorn-973e3.firebaseapp.com`
   - `hawthorn-973e3.web.app`
4. 커스텀 도메인을 사용한다면 해당 도메인도 추가

### 1-3. 웹 앱 등록 확인

1. Firebase Console → 프로젝트 설정 (⚙️)
2. **일반** 탭 → **내 앱** 섹션
3. 웹 앱 (`</>` 아이콘)이 등록되어 있는지 확인
4. 없다면 **앱 추가** → **웹** 선택하여 추가
5. 등록 시 나오는 `firebaseConfig` 값이 `firebase_options.dart`의 `web` 설정과 일치하는지 확인

---

## 2. Google Cloud Console 설정

### 2-1. OAuth 동의 화면 구성

1. [Google Cloud Console](https://console.cloud.google.com) 접속
2. 프로젝트 선택: `hawthorn-973e3`
3. 왼쪽 메뉴 → **API 및 서비스** → **OAuth 동의 화면**
4. **User Type**: 외부 (External) 선택
5. 필수 정보 입력:
   - **앱 이름**: Hawthorne
   - **사용자 지원 이메일**: 본인 이메일
   - **개발자 연락처 정보**: 본인 이메일
6. **범위 (Scopes)** 추가:
   - `email`
   - `profile`
   - `openid`
7. **저장 및 계속**

### 2-2. OAuth 2.0 클라이언트 ID 확인

1. **API 및 서비스** → **사용자 인증 정보 (Credentials)**
2. **OAuth 2.0 클라이언트 ID** 목록에서 **웹 클라이언트** 확인
   - Firebase가 자동 생성한 "Web client (auto created by Google Service)" 항목이 있어야 합니다
3. 해당 클라이언트 ID를 클릭하여 편집
4. **승인된 JavaScript 원본 (Authorized JavaScript origins)** 에 추가:
   - `http://localhost` (개발용)
   - `http://localhost:5000` (Firebase Hosting 로컬)
   - `http://localhost:8080` (Flutter 웹 기본 포트)
   - `http://localhost:PORT` (flutter run -d chrome 시 사용되는 포트)
   - `https://hawthorn-973e3.firebaseapp.com`
   - `https://hawthorn-973e3.web.app`
5. **승인된 리디렉션 URI (Authorized redirect URIs)** 에 추가:
   - `https://hawthorn-973e3.firebaseapp.com/__/auth/handler`
6. **저장**

### 2-3. 테스트 사용자 추가 (게시 전)

OAuth 동의 화면이 "테스트" 상태인 경우:
1. **OAuth 동의 화면** → **테스트 사용자** 섹션
2. 테스트할 Google 계정 이메일 추가
3. **저장**

> 앱을 프로덕션으로 전환하면 모든 Google 계정에서 로그인 가능

---

## 3. Flutter 웹 빌드 및 테스트

### 3-1. 로컬 개발 테스트

```bash
cd hawthorne

# 웹으로 실행 (특정 포트 지정)
flutter run -d chrome --web-port=5000
```

> `--web-port`를 지정하면 Google Cloud Console의 승인된 JavaScript 원본에 해당 포트를 추가하기 쉽습니다.

### 3-2. Firebase Hosting 배포

```bash
# Firebase CLI 설치 (없는 경우)
npm install -g firebase-tools

# Firebase 로그인
firebase login

# 웹 빌드
flutter build web --release

# Firebase Hosting 배포
firebase deploy --only hosting
```

배포 후 `https://hawthorn-973e3.web.app`에서 Google 로그인이 작동합니다.

---

## 4. 코드 변경 요약

### `lib/services/auth_service.dart`
- `kIsWeb` import 추가
- `signInWithGoogle()`: 웹에서는 `signInWithPopup(GoogleAuthProvider())` 사용, 모바일에서는 기존 `GoogleSignIn().signIn()` 유지
- `signOut()`: 웹에서는 `_googleSignIn.signOut()` 스킵 (Firebase Auth signOut만 수행)

### `lib/pages/login_page.dart`
- `kIsWeb` import 추가
- Apple 로그인 버튼: 웹 환경에서 숨김 처리 (`if (!kIsWeb)`)

---

## 5. 트러블슈팅

### "popup_closed_by_user" 에러
→ 사용자가 팝업을 닫은 경우. 정상 동작.

### "auth/unauthorized-domain" 에러
→ Firebase Console의 승인된 도메인에 현재 도메인이 없음. 추가 필요.

### "auth/operation-not-allowed" 에러
→ Firebase Console에서 Google 로그인 Provider가 비활성화. 활성화 필요.

### 팝업이 차단되는 경우
→ 브라우저 팝업 차단 해제 필요. `signInWithPopup` 대신 `signInWithRedirect` 사용 고려.

### CORS 에러
→ Google Cloud Console의 승인된 JavaScript 원본에 현재 URL이 등록되지 않음.
