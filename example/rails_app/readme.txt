1. setup :
    - cd example/rails_app
    - bundle install
    - bin/rails db:migrate
    - rails s

2. how to test : 
    - Request pertama : 
        curl -i -X POST http://localhost:3000/api/v1/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 550e8400-e29b-41d4-a716-446655440000" \
        -H "X-Tenant-Id: tenant-rails-01" \
        -d '{"order_id":"ORD-RAILS-100","amount":200000,"currency":"IDR"}'

    - Kirim retry dengan Idempotency-Key dan body yang sama : 
        curl -i -X POST http://localhost:3000/api/v1/payments \
        -H "Content-Type: application/json" \
        -H "Idempotency-Key: 550e8400-e29b-41d4-a716-446655440000" \
        -H "X-Tenant-Id: tenant-rails-01" \
        -d '{"order_id":"ORD-RAILS-100","amount":200000,"currency":"IDR"}'

    - Cek data di database : 
        curl -s "http://localhost:3000/api/v1/payments?tenant_id=tenant-rails-01&page=1&per_page=10"