# microservice-system

Docker Compose để chạy hệ thống microservice trên một máy.

| Thư mục | Gồm | Cổng host |
|---|---|---|
| `infrastructure/keycloak` | PostgreSQL, Keycloak | 5432, 8180, 8443 |
| `infrastructure/kafka` | Kafka, Kafka UI | 29092, 8990 |
| `infrastructure/elk` | Elasticsearch, Kibana, Logstash, APM Server | 9200, 5601, 5044, 5000, 9600, 8200 |
| `services` | api-gateway, auth-service | 8080, 7000 (chỉ localhost) |

## Thứ tự chạy

Mỗi thư mục cần một file `.env` riêng: `cp .env.example .env` rồi điền trước khi chạy.

```bash
# 1. PostgreSQL + Keycloak. Tạo luôn network microservice-local cho các stack còn lại.
(cd infrastructure/keycloak && ./deploy-keycloak.sh)

# 2. Kafka
(cd infrastructure/kafka && docker compose up -d)

# 3. ELK + APM Server (không bắt buộc, chỉ cần khi muốn xem log và trace)
(cd infrastructure/elk && docker compose up -d)

# 4. Dịch vụ, build từ source
(cd services && docker compose up -d --build)
```

Trước bước 4 cần tạo realm trong Keycloak một lần, xem `services/README.md`.

## Các giá trị phải giống nhau giữa các file `.env`

| `services/.env` | Lấy từ |
|---|---|
| `DB_NAME`, `DB_USERNAME`, `DB_PASSWORD` | `APP_DB_NAME`, `APP_DB_USER`, `APP_DB_PASSWORD` trong `infrastructure/keycloak/.env` |
| `KEYCLOAK_HOSTNAME_URL` | `KEYCLOAK_HOSTNAME_URL` trong `infrastructure/keycloak/.env` |
| `APM_SECRET_TOKEN` | `APM_SECRET_TOKEN` trong `infrastructure/elk/.env` |

## RAM

Chạy đủ cả bốn stack cần khoảng 6 GB trống cho Docker. Bỏ ELK thì còn khoảng 3 GB.
