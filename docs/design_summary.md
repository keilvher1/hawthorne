# Hawthorne App - UI Design Summary

## Stitch AI Project
- **URL**: https://stitch.withgoogle.com/projects/2601176695579918288
- **Design Style**: SAO (Sword Art Online) HUD / Futuristic RPG
- **Color Palette**:
  - Background: Dark Navy `#1A1A2E`
  - Primary Accent: Neon Cyan `#00BFFF`
  - Secondary Accent: Neon Green `#00FFB4`
  - Glass panels with neon borders

---

## Screen 1: Login / Sign-in
- SAO "LINK START" 스타일 로그인 버튼
- HAWTHORNE 로고 (시안 글로우 효과)
- 이메일/비밀번호 입력 필드 (글래스 패널)
- Google / Apple 소셜 로그인
- 파티클 그리드 백그라운드 애니메이션

## Screen 2: Main Dashboard (홈)
- COMMANDER KIRITO 프로필 (LVL 42, ELITE SCHOLAR CLASS)
- HP 바: DAILY_STUDY_TIME (4H/6H)
- MP 바: STREAK_POWER (15 DAYS)
- CURRENT FOCUS 게이지 (88%) - 네온 시안 원형 프로그레스
- 오늘의 스탯 카드: Total Time 4h 20m, Sessions 5/8, Focus Avg 82%
- SKILL DISTRIBUTION 레이더 차트 (S-RANK)
- 하단 내비게이션: HOME, STUDY, STATUS, QUEST, SOCIAL

## Screen 3: Study Session (공부 세션)
- HAWTHORNE SYSTEM V1.0 헤더 (LIVE_LINK_ESTABLISHED)
- 카메라 프리뷰 (AI 얼굴 감지 오버레이 - FACE DETECTED, SENS_04)
- 대형 타이머: 01:23:45 (시안 글로우 링)
- FOCUS_MODE_ACTIVE 상태 표시
- FOCUS SCORE 87% + XP GAINED +245
- 과목 선택: Math, English, Coding, Physics
- DISTRACTION_WARNING 알림 영역
- PAUSE / END SESSION 버튼

## Screen 4: Status & Leveling (스테이터스/레벨)
- ELITE SCHOLAR CLASS 타이틀
- CURRENT PROGRESS: 7,250 / 10,000 XP (+450 XP TODAY)
- 6각형 스킬 레이더 차트 (Language, Math, Programming, Science, Arts, Social Studies)
- 개별 스킬 카드 (레벨, 프로그레스 바, 뱃지)
- Achievement showcase 섹션
- Weekly study time 바 차트

## Screen 5: Quest & Store (퀘스트/스토어)
- DAILY QUESTS 섹션 (새로고침 타이머)
  - Study 2 hours today (1.5/2h, +200 XP)
  - Complete 3 focus sessions (+150 XP)
  - Maintain 80% focus for 30 min (+300 XP, RARE badge)
- WEEKLY CHALLENGES 섹션 (상위 보상)
- ITEM STORE (The Armory)
  - 아바타 스킨, HUD 테마 (Crimson Knight, Ocean Blue, Forest)
  - 타이머 이펙트, 프로필 뱃지
  - 코인 가격 카드 그리드

## Screen 6: Social & Guild (소셜/길드)
- GUILD HALL - KNIGHTS OF STUDY (길드 문장)
- 길드 레벨 바 + 멤버 수 (24/30)
- TOP PERFORMERS 리더보드 (Gold/Silver/Bronze 메달)
- GUILD STATS: 주간 통합 공부 시간, 활성 멤버, 길드 XP
- Live Operations Feed (퀘스트 완료, 레벨업, 업적 타임라인)
- Guild Chat / Challenge Other Guild / Invite Members 버튼

## Screen 7: Live Study Stream (라이브 스트림)
- Tactical Video Feed (92% 포커스 오버레이, XP 멀티플라이어)
- LIVE 뱃지 + 시청자 수 (47 watching)
- Synchronized Chat (레벨 뱃지 포함 채팅)
- STUDY ROOMS 그리드 (활성 스트림 썸네일, Join 버튼)
- GO LIVE 버튼 (시안 네온 그라디언트)
- Broadcast Control 설정

---

## Technical Stack
- **Framework**: Flutter (SDK ^3.5.4)
- **State Management**: Riverpod
- **Backend**: Firebase (Auth, Firestore, Storage)
- **AI**: ML Kit Face Detection (on-device) + Gemini 2.0 Flash (cloud)
- **Firebase Project**: hawthorn-973e3

## Next Steps
1. Stitch AI에서 Export하여 디자인 에셋 추출
2. Flutter 위젯으로 각 화면 구현
3. Firebase 백엔드 연동 (인증, 데이터 저장)
4. ML Kit + Gemini AI 모니터링 통합
5. 게이미피케이션 로직 구현 (XP, 레벨, 퀘스트)
