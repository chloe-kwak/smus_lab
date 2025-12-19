#!/bin/bash

# SageMaker Catalog 구독 자동화 배포 스크립트

set -e

echo "=========================================="
echo "SageMaker Catalog Subscription Mover 배포"
echo "=========================================="
echo ""

# 설정 확인
echo "배포 전 확인사항:"
echo "1. subscription_deployment.yaml 파일에서 다음 값들을 수정했는지 확인하세요:"
echo "   - Domain ID (dzd_XXXXXXXXXX)"
echo "   - Source Database (analytic_project_XXXXXXXXXX)"
echo "   - DataZone 프로젝트 역할 ARN"
echo "   - AWS 계정 ID"
echo ""
read -p "위 설정을 모두 완료했습니까? (y/n): " confirm

if [ "$confirm" != "y" ]; then
    echo "배포를 취소합니다."
    exit 1
fi

# 리전 설정
REGION=${AWS_REGION:-us-east-1}
echo ""
echo "배포 리전: $REGION"
echo ""

# CloudFormation 스택 배포
echo "CloudFormation 스택 생성 중..."
aws cloudformation create-stack \
  --stack-name catalog-subscription-mover \
  --template-body file://subscription_deployment.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --region $REGION

echo ""
echo "스택 생성 요청이 완료되었습니다."
echo "배포 상태를 확인하려면 다음 명령어를 실행하세요:"
echo ""
echo "  aws cloudformation describe-stacks --stack-name catalog-subscription-mover --region $REGION"
echo ""
echo "배포가 완료되면 README.md의 'Step 4: Lake Formation 권한 설정'을 진행하세요."
