# microservice-system / infrastructure / kafka

| Service | Cổng host | Ghi chú |
|---|---|---|
| Kafka 4.2.1 (KRaft, 1 broker) | 29092 | không cần ZooKeeper, không xác thực |
| Kafka UI (kafbat) | 8990 | không có đăng nhập |

## Chạy

Network `microservice-local` do `../keycloak/docker-compose.postgres.yml` tạo, nên stack đó phải
chạy **trước**.

```bash
cp .env.example .env
docker compose up -d
```

## Địa chỉ của broker

| Client ở đâu | Bootstrap server |
|---|---|
| container trong network `microservice-local` | `kafka:9092` |
| chương trình chạy ngoài Docker (IDE, máy khác) | `<KAFKA_ADVERTISED_HOST>:29092` |

Có client ở máy khác thì đặt `KAFKA_ADVERTISED_HOST` thành IP thật của máy chủ. Kafka trả địa chỉ
này về cho client sau lần kết nối đầu: để `localhost` thì client ở máy khác kết nối được lúc đầu
rồi quay sang gọi `localhost` của chính nó và lỗi.

## Topic

Topic tự tạo khi có message đầu tiên. Message xử lý lỗi hết số lần thử được thư viện
`coreMVCServer` đẩy vào topic `<topic>_dlq`.

## Kiểm tra

```bash
docker compose ps          # kafka phải là healthy
docker compose exec kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server kafka:9092 --list
```

Kafka UI: `http://<IP-máy-chủ>:8990`

## Trước khi dùng thật

1. Ai tới được cổng 29092 hoặc 8990 đều đọc và ghi được mọi topic. Không cần truy cập từ máy khác
   thì đổi `KAFKA_BIND` và `KAFKA_UI_BIND` thành `127.0.0.1`.
2. Một broker nghĩa là không có bản sao dữ liệu: mất volume `kafka-data` là mất message.
