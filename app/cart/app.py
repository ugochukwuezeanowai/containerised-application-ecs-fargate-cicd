import json
import os
import urllib.error
import urllib.request

import boto3
from flask import Flask, jsonify, request

app = Flask(__name__)


@app.after_request
def add_cors_headers(response):
    # Lets the static front end (a different origin on S3) call this API from the browser.
    response.headers["Access-Control-Allow-Origin"] = "*"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, DELETE, OPTIONS"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type"
    return response
table = boto3.resource(
    "dynamodb", region_name=os.environ.get("AWS_REGION", "ca-central-1")
).Table(os.environ.get("TABLE_NAME", "shop-cart"))

# Set to the product service name from Cloud Map, for example
# http://product.shop.local:8080  (left empty, no check is done)
PRODUCT_URL = os.environ.get("PRODUCT_URL", "").rstrip("/")


def product_exists(product_id):
    if not PRODUCT_URL:
        return True
    try:
        with urllib.request.urlopen(f"{PRODUCT_URL}/product/{product_id}", timeout=3) as r:
            return r.status == 200
    except urllib.error.HTTPError as exc:
        if exc.code == 404:
            return False
        raise


def clean(item):
    return {"productId": item["productId"], "quantity": int(item["quantity"])}


@app.get("/cart/health")
def health():
    # Used by the load balancer. Does not touch DynamoDB on purpose.
    return jsonify(status="ok", service="cart")


@app.get("/cart/<cart_id>")
def get_cart(cart_id):
    res = table.query(
        KeyConditionExpression=boto3.dynamodb.conditions.Key("cartId").eq(cart_id)
    )
    return jsonify(cartId=cart_id, items=[clean(i) for i in res["Items"]])


@app.post("/cart/<cart_id>")
def add_item(cart_id):
    body = request.get_json(silent=True) or {}
    product_id = str(body.get("productId", "")).strip()
    try:
        quantity = int(body.get("quantity", 1))
    except (TypeError, ValueError):
        quantity = 0
    if not product_id or quantity < 1:
        return jsonify(error="productId and a quantity of 1 or more are required"), 400
    try:
        if not product_exists(product_id):
            return jsonify(error="unknown product"), 404
    except Exception as exc:
        return jsonify(error=f"product service unreachable: {exc}"), 502
    table.put_item(Item={"cartId": cart_id, "productId": product_id, "quantity": quantity})
    return jsonify(cartId=cart_id, productId=product_id, quantity=quantity), 201


@app.delete("/cart/<cart_id>/<product_id>")
def remove_item(cart_id, product_id):
    table.delete_item(Key={"cartId": cart_id, "productId": product_id})
    return "", 204
