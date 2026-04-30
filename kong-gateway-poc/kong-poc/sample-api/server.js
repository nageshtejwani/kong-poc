// -----------------------------------------------------------------
//  sample-api : minimal Express service so we have something real
//  for Kong to proxy to. Two endpoints:
//    GET  /v1/products   -> list catalogue (public route in Kong)
//    GET  /v1/orders     -> list orders   (protected route in Kong)
//    POST /v1/orders     -> create order  (protected route in Kong)
// -----------------------------------------------------------------
const express = require("express");
const app = express();
app.use(express.json());

const products = [
  { id: 1, name: "Kong T-Shirt",     price:  19.99 },
  { id: 2, name: "Gateway Sticker",  price:   2.50 },
  { id: 3, name: "API Cookbook",     price:  29.95 },
];

const orders = [
  { id: 1001, productId: 1, qty: 2, status: "shipped"  },
  { id: 1002, productId: 3, qty: 1, status: "pending"  },
];

app.get("/healthz", (_, res) => res.json({ status: "ok" }));

app.get("/v1/products", (req, res) => {
  res.json({ count: products.length, items: products });
});

app.get("/v1/orders", (req, res) => {
  res.json({
    count: orders.length,
    items: orders,
    requestId: req.header("Kong-Request-ID") || null,
  });
});

app.post("/v1/orders", (req, res) => {
  const order = { id: Date.now(), ...req.body, status: "received" };
  orders.push(order);
  res.status(201).json(order);
});

const port = process.env.PORT || 3000;
app.listen(port, () => console.log(`sample-api listening on :${port}`));
