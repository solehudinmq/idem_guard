# SETUP

* cd example/rails_app

* bundle install

* bin/rails db:migrate

* rails s

# HOW TO TEST

* First create request :
    
```bash
curl -i -X POST http://localhost:3000/api/v1/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 550e8400-e29b-41d4-a716-446655440000" \
        -H "X-Tenant-Id: tenant-rails-01" \
        -d '{"order_id":"ORD-RAILS-100","amount":200000,"currency":"IDR"}'
```

* Retry create request (with the same Idempotency-Key and body) : 

```bash
curl -i -X POST http://localhost:3000/api/v1/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 550e8400-e29b-41d4-a716-446655440000" \
        -H "X-Tenant-Id: tenant-rails-01" \
        -d '{"order_id":"ORD-RAILS-100","amount":200000,"currency":"IDR"}'
```

* Check all data :

```bash
curl -s "http://localhost:3000/api/v1/payments?tenant_id=tenant-rails-01&page=1&per_page=10"
```