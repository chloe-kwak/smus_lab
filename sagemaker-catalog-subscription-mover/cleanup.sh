#!/bin/bash

# SageMaker Catalog 구독 자동화 삭제 스크립트

set -e

echo "=========================================="
echo "SageMaker Catalog Subscription Mover 삭제"
echo "=========================================="
echo ""

# 리전 설정
REGION=${AWS_REGION:-us-east-1}
echo "삭제 리전: $REGION"
echo ""

# 확인
echo "경고: 이 작업은 다음을 삭제합니다:"
echo "- CloudFormation 스택: catalog-subscription-mover"
echo "- Lambda 함수: catalog-subscription-table-mover"
echo "- EventBridge 규칙: datazone-subscription-granted"
echo "- IAM 역할: CatalogSubscriptionMoverRole"
echo "- CloudWatch Log Group"
echo ""
echo "주의: Lake Formation 권한은 수동으로 제거해야 합니다."
echo ""
read -p "정말로 삭제하시겠습니까? (y/n): " confirm

if [ "$confirm" != "y" ]; then
    echo "삭제를 취소합니다."
    exit 1
fi

# CloudFormation 스택 삭제
echo ""
echo "CloudFormation 스택 삭제 중..."
aws cloudformation delete-stack \
  --stack-name catalog-subscription-mover \
  --region $REGION

echo ""
echo "스택 삭제 요청이 완료되었습니다."
echo "삭제 상태를 확인하려면 다음 명령어를 실행하세요:"
echo ""
echo "  aws cloudformation describe-stacks --stack-name catalog-subscription-mover --region $REGION"
echo ""
echo "완전히 삭제되면 'Stack with id catalog-subscription-mover does not exist' 메시지가 나타납니다."
echo ""
echo "추가 정리 작업:"
echo "1. Lake Formation Console에서 CatalogSubscriptionMoverRole 관련 권한 제거"
echo "2. DataZone 프로젝트 역할의 Trust Policy에서 CatalogSubscriptionMoverRole 제거 (선택사항)"
