from flask import current_app, request, session
from flask_socketio import emit, join_room, leave_room
from flask_jwt_extended import decode_token
from flask_jwt_extended.exceptions import JWTExtendedException

from app.auth.models import Device, User
from app.common.auth import ROLE_ADMIN, ROLE_KASIR, ROLE_SUPER_ADMIN
from app.extensions import db, socketio
from app.orders.models import Order, SOURCE_QR


@socketio.on("connect", namespace="/ws")
def handle_connect(auth=None):
    """Client connects to realtime orders namespace."""
    token = auth.get("token") if isinstance(auth, dict) else None
    if not isinstance(token, str) or not token:
        return False
    try:
        claims = decode_token(token)
    except JWTExtendedException:
        return False

    user_id = claims.get("sub")
    device_id = claims.get("device_id")
    user = db.session.get(User, user_id) if user_id else None
    device = Device.query.filter_by(user_id=user_id, device_id=device_id).first()
    if (
        not user
        or not user.is_active
        or user.deleted_at is not None
        or user.role != claims.get("role")
        or user.role not in (ROLE_KASIR, ROLE_ADMIN, ROLE_SUPER_ADMIN)
        or not device
        or device.is_revoked
        or device.deleted_at is not None
    ):
        return False

    session["socket_device_id"] = device.device_id
    join_room("orders")
    emit("connected", {"message": "Terhubung ke notifikasi realtime POS Jou Coffee"})


@socketio.on("disconnect", namespace="/ws")
def handle_disconnect():
    session.pop("socket_device_id", None)


@socketio.on("join_device", namespace="/ws")
def handle_join_device(data):
    """Allow specific device to listen to targeted notifications."""
    device_id = data.get("device_id") if isinstance(data, dict) else None
    authenticated_device = session.get("socket_device_id")
    if device_id and device_id == authenticated_device:
        join_room(f"device_{device_id}")
        emit("device_joined", {"device_id": device_id})


@socketio.on("connect", namespace="/public")
def handle_public_connect():
    """Allow QR customers to receive order updates without staff credentials."""
    return True


@socketio.on("watch_order", namespace="/public")
def handle_watch_order(data):
    order_id = data.get("order_id") if isinstance(data, dict) else None
    if not isinstance(order_id, str):
        emit("watch_error", {"message": "Pesanan tidak ditemukan"})
        return
    order = Order.query.filter_by(id=order_id, source=SOURCE_QR).first()
    if not order:
        emit("watch_error", {"message": "Pesanan tidak ditemukan"})
        return

    previous_order_id = session.get("public_order_id")
    if previous_order_id:
        leave_room(f"public_order_{previous_order_id}")
    session["public_order_id"] = order.id
    join_room(f"public_order_{order.id}")


def emit_public_order_update(order_id):
    try:
        order = Order.query.filter_by(id=order_id, source=SOURCE_QR).first()
        if not order:
            return
        socketio.emit(
            "order_updated",
            {"order_id": order.id},
            namespace="/public",
            to=f"public_order_{order.id}",
        )
    except Exception:
        current_app.logger.exception(
            "Failed to emit realtime update for QR order %s", order.id
        )


def publish_api_change(response):
    if (
        request.method not in {"POST", "PUT", "PATCH", "DELETE"}
        or response.status_code < 200
        or response.status_code >= 300
        or not request.path.startswith("/api/v1/")
    ):
        return

    path_parts = request.path.strip("/").split("/")
    path_resource = path_parts[2] if len(path_parts) > 2 else None
    resource = path_resource
    if path_resource in {
        "categories",
        "menus",
        "channels",
        "variants",
        "modifier-groups",
        "modifiers",
    }:
        resource = "catalog"
    elif path_resource in {
        "units",
        "ingredients",
        "recipes",
        "stock",
        "purchases",
        "inventory",
    }:
        resource = "inventory"
    elif path_resource in {
        "expense-categories",
        "shifts",
        "cash-movements",
        "expenses",
    }:
        resource = "finance"
    if resource not in {
        "catalog",
        "finance",
        "inventory",
        "orders",
        "public",
        "sync",
        "tables",
        "users",
    }:
        return

    try:
        socketio.emit(
            "data_changed",
            {"resource": resource},
            namespace="/ws",
            to="orders",
        )
        if resource in {"catalog", "inventory", "tables"}:
            socketio.emit("menu_changed", {}, namespace="/public")

        order_id = None
        if resource == "orders" and len(path_parts) > 3:
            order_id = path_parts[3]
        elif resource == "public":
            if len(path_parts) > 4 and path_parts[3] == "orders":
                order_id = path_parts[4]
            elif len(path_parts) > 5 and path_parts[3] == "qr":
                payload = response.get_json(silent=True) or {}
                data = payload.get("data")
                if isinstance(data, dict):
                    order_id = data.get("order_id")
        if order_id:
            emit_public_order_update(order_id)
    except Exception:
        current_app.logger.exception(
            "Failed to publish realtime update for %s", request.path
        )

