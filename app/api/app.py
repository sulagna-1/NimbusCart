import os, time
from flask import Flask, jsonify, request
import pymysql

app=Flask(__name__)
def conn():
    return pymysql.connect(
        host=os.environ['DB_HOST'],
        port=int(os.getenv('DB_PORT','3306')),
        user=os.getenv('DB_USER','nimbus'),
        password=os.environ['DB_PASSWORD'],
        database=os.getenv('DB_NAME','nimbuscart'),
        cursorclass=pymysql.cursors.DictCursor,
        autocommit=True,
        connect_timeout=5,
    )

def init_db():
    last_error=None
    for _ in range(30):
        try:
            with conn().cursor() as c: c.execute('CREATE TABLE IF NOT EXISTS products(id INT AUTO_INCREMENT PRIMARY KEY,name VARCHAR(120) NOT NULL,price DECIMAL(10,2) NOT NULL,stock INT NOT NULL)')
            return
        except Exception as exc:
            last_error=exc
            time.sleep(2)
    raise RuntimeError(f'Database did not become ready: {last_error}')

@app.get('/health')
def health(): return jsonify(status='ok'),200

@app.get('/items')
def items():
    init_db()
    with conn().cursor() as c: c.execute('SELECT id,name,price,stock FROM products ORDER BY id'); rows=c.fetchall()
    for r in rows: r['price']=float(r['price'])
    return jsonify(rows)
@app.post('/items')
def add():
    b=request.get_json(silent=True) or {}
    try:
        name=str(b.get('name','')).strip()
        price=float(b.get('price',-1))
        stock=int(b.get('stock',-1))
    except (TypeError,ValueError):
        return jsonify(error='price must be numeric and stock must be an integer'),400
    if not name or price<0 or stock<0:
        return jsonify(error='name is required; price and stock must be non-negative'),400
    init_db()
    with conn().cursor() as c:
        c.execute('INSERT INTO products(name,price,stock) VALUES(%s,%s,%s)',(name,price,stock))
        pid=c.lastrowid
    return jsonify(id=pid,name=name,price=price,stock=stock),201

if __name__=='__main__': init_db(); app.run(host='0.0.0.0',port=8080)
