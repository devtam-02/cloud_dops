# ELK — Elasticsearch + Logstash + Kibana + APM Server

| Thành phần | Cổng host | Ghi chú |
|---|---|---|
| Elasticsearch 8.15.2 | 9200 | bảo mật BẬT, user `elastic` |
| Kibana | 5601 | đăng nhập bằng `elastic` |
| Logstash | 5044 (Beats), 5000 (TCP JSON), 9600 (API) | |
| APM Server | 8200 | nhận trace OTLP/HTTP, cần `APM_SECRET_TOKEN` |

Tất cả bind `0.0.0.0` nên gọi được từ máy khác trong mạng.

## Chạy

```bash
cp .env.example .env
# Sinh khoá mã hoá cho Kibana:
sed -i "s|^KIBANA_ENCRYPTION_KEY=.*|KIBANA_ENCRYPTION_KEY=$(openssl rand -hex 32)|" .env
# Đổi ELASTIC_PASSWORD, KIBANA_SYSTEM_PASSWORD, APM_WRITER_PASSWORD, APM_SECRET_TOKEN trong .env

docker compose up -d
docker compose logs -f elasticsearch
```

Network `microservice-local` khai `external`. Chạy ELK một mình (chưa chạy `../keycloak`) thì
tạo trước:

```bash
docker network create microservice-local
```

**Nâng từ bản chưa có APM Server:** thêm bốn biến `APM_*` của `.env.example` vào `.env` rồi
`docker compose up -d`.

Kibana: `http://<IP-máy-chủ>:5601`, user `elastic`, mật khẩu là `ELASTIC_PASSWORD`.

## `es-setup` làm gì

Container chạy một lần rồi thoát, đặt mật khẩu cho user hệ thống `kibana_system` và tạo user
`apm_writer` cho APM Server (chỉ ghi được vào data stream của APM, không phải superuser).

Từ Elasticsearch 8.x, Kibana **không được** kết nối bằng user `elastic` (superuser) — Elastic
chặn. Phải dùng `kibana_system`, mà mật khẩu user này **không** đặt được bằng biến môi trường
như `ELASTIC_PASSWORD`; bắt buộc gọi API sau khi ES đã chạy. Kibana `depends_on` bước này với
`condition: service_completed_successfully` nên thứ tự luôn đúng.

## Gửi log vào

**Từ app Spring Boot** (`logstash-logback-encoder`), qua cổng TCP 5000:

```xml
<appender name="LOGSTASH" class="net.logstash.logback.appender.LogstashTcpSocketAppender">
    <destination>logstash:5000</destination>
    <encoder class="net.logstash.logback.encoder.LogstashEncoder"/>
</appender>
```

App chạy trong Docker thì dùng `logstash:5000` (cùng network `microservice-local`); chạy ngoài
thì dùng `<IP-máy-chủ>:5000`.

**Thử nhanh không cần app:**

```bash
echo '{"message":"hello elk","level":"INFO","service":"test"}' | nc <IP> 5000
curl -s -u elastic:'<mật khẩu>' "http://<IP>:9200/logs-*/_search?size=1&pretty"
```

**Từ Filebeat / Elastic Agent:** trỏ output về `<IP>:5044`.

Pipeline nằm ở `logstash/pipeline/logstash.conf`, sửa xong chỉ cần
`docker compose restart logstash`. Index mặc định là `logs-%{+YYYY.MM.dd}`.

## Gửi trace vào

APM Server nhận OpenTelemetry qua HTTP ở `/v1/traces`. Service dùng thư viện `coreMVCServer` chỉ
cần đặt biến môi trường:

```
MANAGEMENT_OPENTELEMETRY_TRACING_EXPORT_OTLP_ENDPOINT=http://apm-server:8200/v1/traces
MANAGEMENT_OPENTELEMETRY_TRACING_EXPORT_OTLP_HEADERS_AUTHORIZATION=Bearer <APM_SECRET_TOKEN>
```

`../../services` đã khai sẵn hai biến này. Service chạy ngoài Docker thì dùng `<IP-máy-chủ>:8200`.
Xem trong Kibana: Observability → APM. Kiểm tra trace đã vào chưa:

```bash
curl -s -u elastic:'<mật khẩu>' "http://<IP>:9200/traces-apm*/_count?pretty"
```

## Yêu cầu của máy chủ

**`vm.max_map_count` ≥ 262144.** Thiếu là Elasticsearch chết ngay lúc khởi động với
`max virtual memory areas vm.max_map_count [65530] is too low`:

```bash
sudo sysctl -w vm.max_map_count=262144
echo 'vm.max_map_count=262144' | sudo tee /etc/sysctl.d/99-elasticsearch.conf
```

**RAM.** Mặc định ES 512m + Logstash 256m heap, cộng Kibana khoảng 1GB — cần tối thiểu ~3GB
trống. Chỉnh `ES_JAVA_OPTS` / `LS_JAVA_OPTS` trong `.env`.

**Dung lượng đĩa.** Elasticsearch từ chối ghi khi đĩa đầy quá ngưỡng (mặc định 85% chuyển
index sang read-only). Đĩa đầy còn làm ES chết ngay lúc khởi động với
`FileSystemException: /tmp/elasticsearch-...: No space left on device`.

## Lưu ý về cổng

Cổng 9200 có thể đụng với Elasticsearch của stack khác (ví dụ `promotion/infrastructure`).
Chạy đồng thời thì đổi `ELASTIC_PORT` trong `.env`.

## Trước khi dùng thật

1. Đổi `ELASTIC_PASSWORD`, `KIBANA_SYSTEM_PASSWORD`, sinh lại `KIBANA_ENCRYPTION_KEY`.
   Khoá mã hoá mà đổi sau khi đã dùng thì các saved object đã mã hoá (alert, connector)
   không đọc lại được.
2. Bật TLS (`xpack.security.http.ssl.enabled`) hoặc đặt sau reverse proxy. Hiện tại mật khẩu
   `elastic` đi qua HTTP ở dạng rõ — chỉ chấp nhận được trong mạng nội bộ tin cậy.
3. Đổi `ELASTIC_BIND` thành `127.0.0.1` nếu không cần truy cập ES từ máy khác; Kibana vẫn
   gọi được vì nó đi qua network nội bộ của Docker.
4. Đặt ILM policy để log cũ tự xoá, nếu không index sẽ phình tới khi đầy đĩa.
5. Trace và `APM_SECRET_TOKEN` cũng đi qua HTTP ở dạng rõ. Mọi service đều ở trong Docker thì đổi
   `APM_BIND` thành `127.0.0.1`.

## Đã kiểm chứng

Chạy thử với Docker Desktop trên Windows:

- cả bốn service lên `healthy`, `es-setup` thoát mã 0 và chạy lại nhiều lần được;
- một dòng JSON gửi vào cổng 5000 nằm trong `logs-<ngày>`;
- trace của `auth-service` nằm trong data stream `traces-apm-default`;
- APM Server trả 401 khi thiếu token hoặc sai token.
