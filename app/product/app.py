import os
import pymysql
from flask import Flask, jsonify

app = Flask(__name__)


@app.after_request
def add_cors_headers(response):
    # Lets the static front end (a different origin on S3) call this API from the browser.
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, DELETE, OPTIONS"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type"
    return response
_ready = False

SEED = [
    ("Laptop stand", 29.99),
    ("USB-C cable", 9.99),
    ("Desk lamp", 24.50),
    ("Notebook", 4.75),
]


def connect(with_db=True):
    return pymysql.connect(
        host=os.environ["DB_HOST"],
        user=os.environ.get("DB_USER", "admin"),
        password=os.environ["DB_PASSWORD"],
        database=os.environ.get("DB_NAME", "shopdb") if with_db else None,
        cursorclass=pymysql.cursors.DictCursor,
        connect_timeout=5,
    )


def ensure_schema():
    """Create the products table and add sample rows the first time it is needed."""
    global _ready
    if _ready:
        return
    # Create the database itself if RDS was set up without an initial one.
    admin = connect(with_db=False)
    try:
        with admin.cursor() as cur:
            name = os.environ.get("DB_NAME", "shopdb").replace("`", "")
            cur.execute("CREATE DATABASE IF NOT EXISTS `" + name + "`")
        admin.commit()
    finally:
        admin.close()
    db = connect()
    try:
        with db.cursor() as cur:
            cur.execute(
                "CREATE TABLE IF NOT EXISTS products ("
                "id INT AUTO_INCREMENT PRIMARY KEY,"
                "name VARCHAR(100) NOT NULL,"
                "price DECIMAL(8,2) NOT NULL)"
            )
            cur.execute("SELECT COUNT(*) AS n FROM products")
            if cur.fetchone()["n"] == 0:
                cur.executemany("INSERT INTO products (name, price) VALUES (%s, %s)", SEED)
        db.commit()
    finally:
        db.close()
    _ready = True


def clean(row):
    return {"id": row["id"], "name": row["name"], "price": float(row["price"])}


@app.get("/product/health")
def health():
    # Used by the load balancer. Does not touch the database on purpose.
    return jsonify(status="ok", service="product", version="2")


@app.get("/product/health/db")
def health_db():
    try:
        ensure_schema()
        return jsonify(status="ok", database="reachable")
    except Exception as exc:
        return jsonify(status="error", database=str(exc)), 503


@app.get("/product")
def list_products():
    ensure_schema()
    db = connect()
    try:
        with db.cursor() as cur:
            cur.execute("SELECT id, name, price FROM products ORDER BY id")
            return jsonify([clean(r) for r in cur.fetchall()])
    finally:
        db.close()


@app.get("/product/<int:product_id>")
def get_product(product_id):
    ensure_schema()
    db = connect()
    try:
        with db.cursor() as cur:
            cur.execute("SELECT id, name, price FROM products WHERE id = %s", (product_id,))
            row = cur.fetchone()
    finally:
        db.close()
    if not row:
        return jsonify(error="product not found"), 404
    return jsonify(clean(row))
