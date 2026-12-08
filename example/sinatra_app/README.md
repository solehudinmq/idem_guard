# SETUP

* cd example/sinatra_app

* bundle install

* bundle exec rackup -p 4567

# HOW TO TEST

* First create request :
    
```bash
curl -i -X POST http://localhost:4567/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d" \
        -H "X-Tenant-Id: tenant-01" \
        -d '{"order_id":"INV-2026-001","amount":125000,"currency":"IDR"}'
```

* Retry create request (with the same Idempotency-Key and body) : 

```bash
curl -i -X POST http://localhost:4567/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d" \
        -H "X-Tenant-Id: tenant-01" \
        -d '{"order_id":"INV-2026-001","amount":125000,"currency":"IDR"}'
```

* Check all data :

```bash
curl -s http://localhost:4567/payments
```