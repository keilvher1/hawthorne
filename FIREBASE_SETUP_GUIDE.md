# Hawthorne Firebase 설정 가이드

프로젝트 ID: `hawthorn-973e3`

---

## 1. Authentication 설정

Firebase Console → Authentication → Sign-in method 탭

### 이메일/비밀번호 활성화
1. "이메일/비밀번호" 클릭
2. "사용 설정" 토글 ON
3. 저장

### Google 로그인 활성화
1. "Google" 클릭
2. "사용 설정" 토글 ON
3. 프로젝트 공개용 이름: `Hawthorne`
4. 프로젝트 지원 이메일: 본인 이메일 입력
5. 저장

### (선택) Apple 로그인 활성화 — iOS 배포 시
1. "Apple" 클릭
2. "사용 설정" 토글 ON
3. Apple Developer 계정 필요

---

## 2. Cloud Firestore 설정

Firebase Console → Firestore Database

1. "데이터베이스 만들기" 클릭
2. 위치 선택: `asia-northeast3` (서울) 권장
3. 보안 규칙: "테스트 모드에서 시작" 선택 (나중에 규칙 배포)
4. "만들기" 클릭

### 보안 규칙 배포
프로젝트 루트에서 실행:
```bash
firebase deploy --only firestore:rules
```

### 인덱스 배포
```bash
firebase deploy --only firestore:indexes
```

---

## 3. Firebase Storage 설정

Firebase Console → Storage

1. "시작하기" 클릭
2. 보안 규칙: "테스트 모드에서 시작" 선택
3. 위치: Firestore와 동일한 위치 (asia-northeast3)
4. "완료" 클릭

### Storage 보안 규칙 배포
```bash
firebase deploy --only storage
```

---

## 4. 전체 규칙 한번에 배포

```bash
firebase deploy --only firestore:rules,firestore:indexes,storage
```

---

## 5. Android 추가 설정

### google-services.json
flutterfire configure 실행 시 자동으로 `android/app/google-services.json`이 생성됩니다.
이미 생성되어 있는지 확인하세요.

### SHA-1 인증서 등록 (Google 로그인 필수)
```bash
# Debug SHA-1
keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```
출력된 SHA-1 값을 Firebase Console → 프로젝트 설정 → Android 앱 → SHA 인증서 지문에 추가

---

## 6. iOS 추가 설정

### GoogleService-Info.plist
flutterfire configure 실행 시 자동으로 `ios/Runner/GoogleService-Info.plist`이 생성됩니다.

### Google 로그인을 위한 URL Scheme 추가
Xcode에서 `ios/Runner.xcworkspace` 열기 → Runner → Info → URL Types에 추가:
- URL Schemes: `GoogleService-Info.plist`의 `REVERSED_CLIENT_ID` 값 입력

---

## 7. 빌드 및 실행

```bash
cd hawthorne
flutter pub get
flutter run
```
