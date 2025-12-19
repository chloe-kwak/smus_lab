#!/bin/bash

# SageMaker Catalog 구독 자동화 테스트 스크립트

set -e

echo "=========================================="
echo "Lambda 함수 테스트"
echo "=========================================="
echo ""

# Payload 파일 생성
echo '{"source":"aws.datazone","detail-type":"Subscription Grant Completed"}' > payload.json

echo "Lambda 함수를 수동으로 실행합니다..."
echo ""

# Lambda 실행
aws lambda invoke \
  --function-name catalog-subscription-table-mover \
  --payload file://payload.json \
  --cli-binary-format raw-in-base64-out \
  response.json

echo ""
echo "실행 결과:"
cat response.json
echo ""
echo ""

# 정리
rm -f payload.json response.json

echo "테스트 완료!"
echo ""
echo "결과 해석:"
echo "- statusCode: 200 = 성공"
echo "- Moved X tables = X개 테이블 이동 완료"
echo "- Moved 0 tables = 권한 문제 또는 테이블 없음"
echo ""
echo "문제가 있다면 CloudWatch Logs를 확인하세요:"
echo "  aws logs filter-log-events --log-group-name /aws/lambda/catalog-subscription-table-mover --start-time \$(date -d '10 minutes ago' +%s)000"
