#!/bin/bash

# 设置参数
API_TOKEN="API_TOKEN"           # 替换为你的 Cloudflare API Token
ZONE_ID="ZONE_ID"               # 替换为你的 Cloudflare Zone ID
RECORD_NAME="DOMAIN" # 你的域名
CLOUDFLARE_API="https://api.cloudflare.com/client/v4"

# 获取 ppp0 网卡的 IPv6 地址
IPv6_ADDRESS=$(ip -6 addr show ppp0 | grep inet6 | grep -v "fe80" | awk '{print $2}' | cut -d '/' -f1)

# 检查是否获取到 IPv6 地址
if [ -z "$IPv6_ADDRESS" ]; then
  echo "没有获取到 IPv6 地址，退出脚本"
  exit 1
fi

# 获取当前的 Cloudflare AAAA 记录 ID 和现有的 IPv6 地址
CURRENT_IPV6=$(curl -s -X GET "$CLOUDFLARE_API/zones/$ZONE_ID/dns_records?type=AAAA&name=$RECORD_NAME" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" | jq -r '.result[0].content')
RECORD_ID=$(curl -s -X GET "$CLOUDFLARE_API/zones/$ZONE_ID/dns_records?type=AAAA&name=$RECORD_NAME" \
  -H "Authorization: Bearer $API_TOKEN" \
  -H "Content-Type: application/json" | jq -r '.result[0].id')

# 检查是否获取到现有的 AAAA 记录
if [ -z "$CURRENT_IPV6" ]; then
  echo "未找到当前的 AAAA 记录，正在创建新的记录..."
  # 如果没有找到记录，创建新的 AAAA 记录
  RESPONSE=$(curl -s -X POST "$CLOUDFLARE_API/zones/$ZONE_ID/dns_records" \
    -H "Authorization: Bearer $API_TOKEN" \
    -H "Content-Type: application/json" \
    --data '{
      "type": "AAAA",
      "name": "'"$RECORD_NAME"'",
      "content": "'"$IPv6_ADDRESS"'",
      "ttl": 120
    }')

  # 检查是否创建成功
  if echo "$RESPONSE" | jq -e '.success' > /dev/null; then
    echo "AAAA 记录已成功创建：$IPv6_ADDRESS"
  else
    echo "创建 AAAA 记录失败：$RESPONSE"
  fi
else
  # 如果现有的 IPv6 地址和当前获取的地址不相同，则更新
  if [ "$CURRENT_IPV6" != "$IPv6_ADDRESS" ]; then
    echo "现有的 IPv6 地址 ($CURRENT_IPV6) 与当前 IPv6 地址 ($IPv6_ADDRESS) 不同，正在更新..."
    # 更新现有的 AAAA 记录
    RESPONSE=$(curl -s -X PUT "$CLOUDFLARE_API/zones/$ZONE_ID/dns_records/$RECORD_ID" \
      -H "Authorization: Bearer $API_TOKEN" \
      -H "Content-Type: application/json" \
      --data '{
        "type": "AAAA",
        "name": "'"$RECORD_NAME"'",
        "content": "'"$IPv6_ADDRESS"'",
        "ttl": 120
      }')

    # 检查是否更新成功
    if echo "$RESPONSE" | jq -e '.success' > /dev/null; then
      echo "AAAA 记录已成功更新为：$IPv6_ADDRESS"
    else
      echo "更新 AAAA 记录失败：$RESPONSE"
    fi
  else
    echo "现有的 IPv6 地址与当前地址相同，无需更新。"
  fi
fi