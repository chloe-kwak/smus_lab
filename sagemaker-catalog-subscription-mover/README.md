# SageMaker Catalog 구독 시 자동 테이블 이동 매뉴얼

## 개요

SageMaker Unified Studio에서 데이터 카탈로그를 구독할 때, 구독된 테이블이 자동으로 지정된 target database로 이동되도록 하는 자동화 시스템입니다.

**동작 방식:**
1. SageMaker Catalog에서 테이블 구독 요청
2. 구독 승인 시 EventBridge가 `Subscription Grant Completed` 이벤트 감지
3. Lambda 함수가 자동으로 트리거되어 테이블을 target database로 이동
4. Target database에 동일 테이블이 있으면 삭제 후 재생성 (업데이트 지원)
5. 원본 database에서 테이블 삭제

**주요 특징:**
- ✅ 구독 업데이트 시 자동으로 최신 스키마 반영
- ✅ 테이블 충돌 방지 (기존 테이블 자동 교체)
- ✅ 메타데이터 자동 갱신

## 사전 요구사항

### 1. AWS 환경
- AWS CLI 설치 및 구성
- CloudFormation 실행 권한
- SageMaker Unified Studio 도메인 생성 완료

### 2. 필요한 정보 수집

다음 정보를 미리 확인하세요:

```bash
# 1. DataZone Domain ID 확인
# SageMaker Unified Studio URL에서: https://studio.sagemaker.aws/domain/dzd_xxxxxxxxx/...
# 또는 CLI로:
aws datazone list-domains --region us-east-1

# 2. 구독 시 생성되는 source database 이름 확인
# 예: analytic_project_XXXXXXXXXX

# 3. DataZone 프로젝트 역할 ARN 확인
# SageMaker Unified Studio > 프로젝트 설정에서 확인
# 예: arn:aws:iam::XXXXXXXXXXXX:role/datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX

# 4. AWS 계정 ID 확인
aws sts get-caller-identity --query Account --output text
```

## 설치 단계

### Step 1: 코드 다운로드

```bash
# 작업 디렉토리 생성
mkdir catalog-subscription-mover
cd catalog-subscription-mover

# subscription_deployment.yaml 파일 생성 (아래 내용 복사)
```

### Step 2: 설정 값 수정

`subscription_deployment.yaml` 파일에서 다음 값들을 수정하세요:

**1. Domain ID 설정 (125번째 줄 근처)**
```python
domain_id = "dzd_여기에실제도메인ID입력"  # 예: dzd_XXXXXXXXXX
```

**2. Source Database 설정 (150번째 줄 근처)**
```python
source_db = 'analytic_project_XXXXXXXXXX'  # 실제 구독 database 이름
```

**3. Target Database 설정 (151번째 줄 근처)**
```python
target_db = 'insurance_db'  # 이동할 target database 이름
```

**4. DataZone 프로젝트 역할 ARN (10번째 줄 근처)**
```python
RoleArn='arn:aws:iam::XXXXXXXXXXXX:role/datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX'
```

**5. IAM 정책의 역할 ARN (40번째 줄 근처)**
```yaml
Resource: 'arn:aws:iam::XXXXXXXXXXXX:role/datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX'
```

### Step 3: CloudFormation 스택 배포

```bash
# 스택 생성
aws cloudformation create-stack \
  --stack-name catalog-subscription-mover \
  --template-body file://subscription_deployment.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --region us-east-1

# 배포 상태 확인
aws cloudformation describe-stacks \
  --stack-name catalog-subscription-mover \
  --query 'Stacks[0].StackStatus'
```

배포가 완료될 때까지 대기 (약 2-3분 소요)

### Step 4: Lake Formation 권한 설정

#### 4.1 DataZone 프로젝트 역할 Trust Policy 업데이트

```bash
# Trust Policy 파일 생성(역할 이름을 실제 값으로 변경)
cat > datazone_trust_policy.json << 'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "datazone.amazonaws.com"
      },
      "Action": [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    },
    {
      "Effect": "Allow",
      "Principal": {
        "AWS": [
          "arn:aws:iam::XXXXXXXXXXXX:role/CatalogSubscriptionMoverRole",
          "arn:aws:sts::211125635935:assumed-role/AWSDataZoneConnectors-Ser-ServiceLambdaFunctionServ-tDJN6D1nsyaq/ConnectorsECRServiceLambda"
        ]
      },
      "Action": [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }
  ]
}
EOF

# Trust Policy 업데이트 (역할 이름을 실제 값으로 변경)
aws iam update-assume-role-policy \
  --role-name datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX \
  --policy-document file://datazone_trust_policy.json
```

#### 4.2 Lake Formation 권한 부여

**AWS Console에서 설정:**

1. **Lake Formation Console** 접속

2. **Data lake permissions** → **Grant**

3. **Source Database 권한 부여:**
   - **Principal**: `datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX` (프로젝트 역할)
   - **Database**: `analytic_project_XXXXXXXXXX` (source database)
   - **Tables**: `All tables`
   - **Permissions**: `Select`, `Describe`, `Alter`, `Drop`, `Delete` 체크
   - **Grant** 클릭

4. **Target Database 권한 부여:**
   - **Principal**: `datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX`
   - **Database**: `insurance_db` (target database)
   - **Permissions**: `Create table`, `Describe`, `Alter`, `Drop` 체크
   - **Grant** 클릭

5. **S3 Data Location 등록:**
   - **Data locations** → **Register location**
   - **Amazon S3 path**: `s3://amazon-sagemaker-{계정ID}-{리전}-{해시}/`
   - **IAM role**: `datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX`
   - **Register location** 클릭

6. **S3 Location 권한 부여:**
   - **Data lake permissions** → **Grant**
   - **Principal**: `datazone_usr_role_XXXXXXXXXX_XXXXXXXXXX`
   - **Data location**: 위에서 등록한 S3 경로
   - **Permissions**: `Data location access` 체크
   - **Grant** 클릭

## 테스트

### 1. Lambda 함수 수동 테스트

```bash
# Payload 파일 생성
echo '{"source":"aws.datazone","detail-type":"Subscription Grant Completed"}' > payload.json

# Lambda 실행
aws lambda invoke \
  --function-name catalog-subscription-table-mover \
  --payload file://payload.json \
  --cli-binary-format raw-in-base64-out \
  response.json && cat response.json
```

**성공 시 출력 예시:**
```json
{
  "statusCode": 200,
  "body": "{\"message\": \"Moved 2 tables\", \"moved_tables\": [\"dummy_table\", \"inventory\"], \"source_database\": \"analytic_project_XXXXXXXXXX\", \"target_database\": \"insurance_db\"}"
}
```

### 2. 실제 구독 테스트

1. **SageMaker Unified Studio** 접속
2. **Catalog** 메뉴에서 테이블 검색
3. 테이블 선택 후 **Subscribe** 클릭
4. 구독 요청 제출
5. 구독 승인 (관리자 권한 필요)
6. 약 10-30초 후 `insurance_db`에서 테이블 확인

**구독 업데이트 테스트:**
1. 기존 구독된 테이블의 스키마 변경
2. **Update subscription** 클릭
3. 업데이트 승인 후 자동으로 최신 스키마로 갱신

```bash
# Target database에 테이블이 이동되었는지 확인
aws glue get-tables --database-name insurance_db
```

### 3. CloudWatch Logs 확인

```bash
# 최근 로그 확인
aws logs filter-log-events \
  --log-group-name /aws/lambda/catalog-subscription-table-mover \
  --start-time $(date -d '10 minutes ago' +%s)000
```

## 문제 해결

### 문제 1: "Moved 0 tables" 출력

**원인:** Lake Formation 권한 부족

**해결:**
- Lake Formation Console에서 DataZone 프로젝트 역할에 source database 권한 부여
- 테이블 권한 (`All tables`) 확인

### 문제 2: "AccessDeniedException: Insufficient Lake Formation permission(s) on s3://..."

**원인:** S3 위치에 대한 Lake Formation 권한 부족

**해결:**
1. Lake Formation에서 S3 경로 등록
2. DataZone 프로젝트 역할에 Data location access 권한 부여

### 문제 3: "User is not authorized to perform: sts:AssumeRole"

**원인:** Trust Policy 미설정

**해결:**
- DataZone 프로젝트 역할의 Trust Policy에 Lambda 역할 추가
- Step 4.1 참조

### 문제 4: EventBridge 이벤트가 트리거되지 않음

**원인:** EventBridge 규칙 비활성화 또는 잘못된 이벤트 패턴

**해결:**
```bash
# EventBridge 규칙 상태 확인
aws events describe-rule --name datazone-subscription-granted

# 규칙 활성화
aws events enable-rule --name datazone-subscription-granted
```

### 문제 5: SageMaker Unified Studio에서 "Failed to fetch databases" 에러

**원인:** DataZone 프로젝트 역할의 Trust Policy에 `sts:TagSession` 권한 누락

**해결:**
- Step 4.1의 Trust Policy 업데이트 실행

## 로그 모니터링

### CloudWatch Logs 실시간 모니터링

```bash
# 실시간 로그 스트리밍
aws logs tail /aws/lambda/catalog-subscription-table-mover --follow
```

### 특정 에러 검색

```bash
# 에러 로그만 필터링
aws logs filter-log-events \
  --log-group-name /aws/lambda/catalog-subscription-table-mover \
  --filter-pattern "ERROR" \
  --start-time $(date -d '1 hour ago' +%s)000
```

## 커스터마이징

### Target Database 변경

`subscription_deployment.yaml` 파일에서:

```python
target_db = 'new_target_database'  # 원하는 database 이름으로 변경
```

### 테이블 삭제 방지 (복사만 수행)

원본 테이블을 유지하고 싶다면:

```python
# glue.delete_table(DatabaseName=source_db, Name=table_name)  # 이 줄을 주석 처리
```

### 업데이트 동작 변경

기존 테이블 교체 대신 업데이트만 하려면:

```python
# 기존 테이블 삭제 부분을 glue.update_table로 변경
glue.update_table(DatabaseName=target_db, TableInput=table_input)
```

스택 업데이트:
```bash
aws cloudformation update-stack \
  --stack-name catalog-subscription-mover \
  --template-body file://subscription_deployment.yaml \
  --capabilities CAPABILITY_NAMED_IAM
```

### 조건부 이동 규칙 추가

`get_subscription_target_database()` 함수를 수정하여 조건부 로직 추가:

```python
def get_subscription_target_database(subscription_info: Dict) -> str:
    # 프로젝트명 기반 분기
    project_name = subscription_info.get('subscribedPrincipal', {}).get('project', {}).get('name', '')
    
    if 'analytics' in project_name.lower():
        return 'analytics_db'
    elif 'ml' in project_name.lower():
        return 'ml_db'
    else:
        return 'insurance_db'
```

## 삭제

시스템을 완전히 제거하려면:

```bash
# CloudFormation 스택 삭제
aws cloudformation delete-stack --stack-name catalog-subscription-mover

# 삭제 완료 확인
aws cloudformation describe-stacks --stack-name catalog-subscription-mover
# "Stack with id catalog-subscription-mover does not exist" 메시지가 나오면 완료
```

**주의:** Lake Formation 권한은 수동으로 제거해야 합니다.

## 참고 자료

- [Amazon DataZone Events](https://docs.aws.amazon.com/eventbridge/latest/ref/events-ref-datazone.html)
- [AWS Lake Formation Permissions](https://docs.aws.amazon.com/lake-formation/latest/dg/lake-formation-permissions.html)
- [SageMaker Unified Studio Documentation](https://docs.aws.amazon.com/sagemaker-unified-studio/latest/userguide/)

## 지원

문제가 발생하면 다음을 확인하세요:
1. CloudWatch Logs에서 상세 에러 메시지 확인
2. Lake Formation 권한 설정 재확인
3. IAM Trust Policy 설정 확인
4. EventBridge 규칙 활성화 상태 확인
