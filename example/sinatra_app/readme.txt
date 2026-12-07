1. setup :
    - cd example/sinatra_app
    - bundle install
    - bundle exec rackup -p 4567

2. how to test : 
    - Request pertama : 
        curl -i -X POST http://localhost:4567/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d" \
        -H "X-Tenant-Id: tenant-01" \
        -d '{"order_id":"INV-2026-001","amount":125000,"currency":"IDR"}'

    - Kirim retry dengan Idempotency-Key dan body yang sama : 
        curl -i -X POST http://localhost:4567/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 9b1deb4d-3b7d-4bad-9bdd-2b0d7b3dcb6d" \
        -H "X-Tenant-Id: tenant-01" \
        -d '{"order_id":"INV-2026-001","amount":125000,"currency":"IDR"}'

    - Cek data di database : 
        curl -s http://localhost:4567/payments