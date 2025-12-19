# SageMaker Catalog Subscription Mover

## 프로젝트 개요

SageMaker Unified Studio에서 데이터 카탈로그 구독 시 테이블을 자동으로 지정된 database로 이동시키는 자동화 솔루션입니다.

## 아키텍처

```
SageMaker Catalog 구독 승인
           ↓
    EventBridge 이벤트 감지
           ↓
      Lambda 함수 실행
           ↓
   DataZone 프로젝트 역할 Assume
           ↓
    Source DB에서 테이블 조회
           ↓
    Target DB로 테이블 복사
           ↓
      Source DB에서 테이블 삭제
```

## 주요 구성 요소

### 1. AWS 리소스
- **Lambda 함수**: `catalog-subscription-table-mover`
- **EventBridge 규칙**: `datazone-subscription-granted`
- **IAM 역할**: `CatalogSubscriptionMoverRole`
- **CloudWatch Log Group**: `/aws/lambda/catalog-subscription-table-mover`

### 2. 이벤트 트리거
- **이벤트 소스**: `aws.datazone`
- **이벤트 타입**: `Subscription Grant Completed`
- **트리거 조건**: 구독 승인 완료 시

### 3. 권한 구조
- **Lambda 역할** (`CatalogSubscriptionMoverRole`)이 **DataZone 프로젝트 역할**을 assume
- **DataZone 프로젝트 역할** (`datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX`)이 실제 Glue 테이블 작업 수행
- **Lake Formation**을 통한 세밀한 권한 제어

**권한 흐름:**
```
Lambda 실행 → DataZone 프로젝트 역할 Assume → Glue 테이블 조회/생성/삭제
```
- Lake Formation을 통한 세밀한 권한 제어

## 파일 구조

```
sagemaker-catalog-subscription-mover/
├── README.md                      # 상세 설치 및 사용 매뉴얼
├── PROJECT_INFO.md                # 프로젝트 개요 (이 파일)
├── subscription_deployment.yaml   # CloudFormation 템플릿
├── datazone_trust_policy.json    # DataZone 역할 Trust Policy 템플릿
├── deploy.sh                     # 배포 스크립트
├── test.sh                       # 테스트 스크립트
└── cleanup.sh                    # 삭제 스크립트
```

## 빠른 시작

1. **설정 수정**
   ```bash
   # subscription_deployment.yaml에서 다음 값들 수정:
   # - Domain ID
   # - Source Database 이름
   # - DataZone 프로젝트 역할 ARN
   # - AWS 계정 ID
   ```

2. **배포**
   ```bash
   ./deploy.sh
   ```

3. **Lake Formation 권한 설정**
   ```bash
   # README.md의 Step 4 참조
   ```

4. **테스트**
   ```bash
   ./test.sh
   ```

## 지원되는 AWS 리전

- us-east-1 (기본)
- 기타 SageMaker Unified Studio 지원 리전

## 제한사항

- DataZone 도메인당 하나의 솔루션 인스턴스
- Lake Formation 권한 수동 설정 필요
- 현재는 단일 target database만 지원

## 문제 해결

자세한 문제 해결 가이드는 `README.md`의 "문제 해결" 섹션을 참조하세요.

## 라이선스

MIT License

## 기여

이슈나 개선 사항이 있으면 GitHub Issues를 통해 제보해주세요.
