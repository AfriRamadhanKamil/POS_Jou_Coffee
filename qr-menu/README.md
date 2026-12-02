# Jou Coffee QR Menu

QR menu web app for customers. It is built with React, TypeScript, Vite, and a
PWA service worker. It opens from a QR token at `/qr/<token>`, `/<token>`, or
`/?token=<token>`. Customers can browse the menu and send an order to the
cashier; payment is completed at the cashier. The QR form collects a customer
name, an optional phone number, and an order type. Dine In and Take Away orders
are sent to the cashier. Delivery choices redirect to the configured channel
links.

Admins configure channel links from **Manajemen > Manajemen QR**. Only active
channels with a valid HTTP(S) delivery URL appear in the customer web app. The
menu itself is loaded from the active menu catalog, so newly added active menu
items are included automatically.

## Run locally

1. Start the Flask API on the development computer at port `5000`.
2. Run `npm.cmd install`.
3. Run `npm.cmd run dev -- --host 0.0.0.0` to make the menu reachable from a
   phone on the same private Wi-Fi network. Open the Vite URL shown in the
   terminal using the computer's IPv4 address.

The Vite development server proxies `/api/v1` to the Flask API on the computer,
and `/socket.io` to the Flask Socket.IO server, so the phone's browser does not
need a separate API URL. Menu changes and watched QR-order status updates are
pushed over Socket.IO while connected; the order status also has a slower API
polling fallback. For a deployed app, set `VITE_API_BASE_URL` to the API base
URL ending in `/api/v1` and allow Socket.IO traffic to the same server.

The PWA caches the application shell only. The menu and order status always
require a live API response. Customer orders remain unpaid until a cashier
records payment and prints the receipt.
