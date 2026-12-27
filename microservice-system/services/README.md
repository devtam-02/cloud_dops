# microservice-system / services

| Service | Cổng host | Ghi chú |
|---|---|---|
| `api-gateway` | 8080 | cổng vào của client, chuyển `/auth-service/**` sang `auth-service` |
| `auth-service` | 7000, chỉ `127.0.0.1` | API, Swagger, metrics; mở ra host để gỡ lỗi |

Image build từ source của repo `microservice`, mặc định nằm cạnh `cloud_dops`. Để chỗ khác thì đổi
`MICROSERVICE_SRC` trong `.env`. Build lấy **đúng những gì đang có trong thư mục đó**, kể cả thay
đổi chưa commit.

Không nằm ở đây: `devTMessengerWorker`, `devTTestModule`, `demo` (module mẫu).

## Chuẩn bị

1. Chạy `../infrastructure/keycloak` và `../infrastructure/kafka` trước. `../infrastructure/elk`
   chỉ cần khi muốn xem trace.
2. Tạo realm và client trong Keycloak, làm một lần:

   ```bash
   cd ../infrastructure/keycloak
   docker compose -f docker-compose.keycloak.yml exec keycloak bash
   ```

   Trong container:

   ```bash
   export PATH=$PATH:/opt/keycloak/bin
   kcadm.sh config credentials --server http://localhost:8080 --realm master \
     --user "$KC_BOOTSTRAP_ADMIN_USERNAME" --password "$KC_BOOTSTRAP_ADMIN_PASSWORD"
   kcadm.sh create realms -s realm=microservice -s enabled=true
   ID=$(kcadm.sh create clients -r microservice -s clientId=auth-service \
     -s publicClient=false -s directAccessGrantsEnabled=true -s standardFlowEnabled=false -i)
   kcadm.sh get clients/$ID/client-secret -r microservice --fields value --format csv --noquotes
   ```

   Dòng cuối in ra client secret, điền vào `KEYCLOAK_CLIENT_SECRET`.
   `directAccessGrantsEnabled=true` để thử lấy token bằng user/mật khẩu; môi trường thật thì tắt.
3. `cp .env.example .env` rồi điền. `DB_*` và `KEYCLOAK_HOSTNAME_URL` phải giống file `.env` của
   `../infrastructure/keycloak`.

## Chạy

```bash
docker compose up -d --build
docker compose ps          # cả hai phải là healthy
```

Lần build đầu mất vài phút vì Maven tải thư viện. `auth-service` tự tạo và cập nhật bảng trong
database khi khởi động (`ddl-auto=update`), nên đừng trỏ `DB_*` vào database dùng chung.

Bật trace: đặt `OTLP_TRACES_ENDPOINT=http://apm-server:8200/v1/traces`, `APM_SECRET_TOKEN` giống
bên `../infrastructure/elk/.env`, rồi `docker compose up -d`. Xem trong Kibana, mục
Observability → APM.

## Kiểm tra

```bash
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8080/actuator/health               # 200
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:7000/actuator/health/readiness     # 200
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8080/auth-service/api/me           # 401
```

Swagger UI: `http://localhost:8080/auth-service/swagger-ui.html`

Có token hợp lệ của realm `microservice` thì `/auth-service/api/me` trả 200.

## Token hợp lệ mà vẫn 401

`auth-service` so `iss` trong token với `KEYCLOAK_HOSTNAME_URL` + `/realms/` + `KEYCLOAK_REALM`,
khác một ký tự là từ chối. Hay gặp nhất: hai file `.env` ghi khác nhau, hoặc thừa dấu `/` ở cuối.
Khóa công khai thì `auth-service` đọc qua mạng nội bộ (`KEYCLOAK_INTERNAL_URL`), nên chứng chỉ tự
ký không ảnh hưởng.

## Trước khi dùng thật

1. Đừng đẩy image lên registry công khai: jar chứa các file cấu hình của repo `microservice`,
   kể cả giá trị mặc định viết sẵn trong đó. `resources/keys`, `firebase-*` và `*.bak` đã được
   loại khỏi image.
2. `/actuator/prometheus`, Swagger UI và `/v3/api-docs` mở không cần đăng nhập.
3. Đặt gateway sau reverse proxy có TLS và đổi `GATEWAY_URL` thành địa chỉ thật.
