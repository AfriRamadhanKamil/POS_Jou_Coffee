import json
from flask import Blueprint, request
from flask_jwt_extended import jwt_required, get_jwt, get_jwt_identity
from app.extensions import db
from app.common.response import api_response, error_response
from app.common.auth import (
    role_required, hash_password,
    ROLE_KASIR, ROLE_ADMIN, ROLE_SUPER_ADMIN
)
from app.auth.models import User, Device, AuditLog, Role, Permission, UserPermission

users_bp = Blueprint("users", __name__, url_prefix="/api/v1")


@users_bp.route("/users", methods=["GET"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def list_users():
    query = User.query_active().execution_options(include_all_outlets=True)
    users = query.all()
    result = [{
        "id": u.id,
        "username": u.username,
        "name": u.name,
        "role": u.role,
        "is_active": u.is_active,
        "outlet_id": u.outlet_id,
        "created_at": u.created_at.isoformat() if u.created_at else None
    } for u in users]

    return api_response(result)


@users_bp.route("/users", methods=["POST"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def create_user():
    claims = get_jwt()
    current_role = claims.get("role")
    data = request.get_json() or {}

    username = data.get("username", "").strip()
    password = data.get("password", "")
    pin = data.get("pin")
    name = data.get("name", "").strip()
    role = data.get("role", ROLE_KASIR).strip()

    if not username or not password or not name:
        return error_response("Username, password, dan nama wajib diisi", 400)

    if current_role != ROLE_SUPER_ADMIN:
        return error_response("Hanya Super Admin yang dapat mengelola akun", 403)

    if User.query.filter_by(username=username).first():
        return error_response("Username sudah terdaftar", 400)

    from app.common.models import Outlet

    outlet_id = data.get("outlet_id")
    if outlet_id:
        outlet = Outlet.query_active().filter_by(
            id=outlet_id,
            is_active=True,
        ).first()
        if not outlet:
            return error_response("Outlet tidak ditemukan atau tidak aktif", 404)

    user = User(
        username=username,
        password_hash=hash_password(password),
        pin_hash=hash_password(str(pin)) if pin else None,
        name=name,
        role=role,
        is_active=True,
        outlet_id=outlet_id or None,
    )
    db.session.add(user)
    db.session.commit()

    return api_response({
        "id": user.id,
        "username": user.username,
        "name": user.name,
        "role": user.role,
        "outlet_id": user.outlet_id,
    }, "User berhasil dibuat", 201)


@users_bp.route("/users/<user_id>", methods=["PATCH"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def update_user(user_id):
    claims = get_jwt()
    current_role = claims.get("role")

    user = User.query.execution_options(include_all_outlets=True).filter_by(
        id=user_id
    ).first()
    if not user or user.deleted_at is not None:
        return error_response("User tidak ditemukan", 404)

    if current_role == ROLE_ADMIN and user.role != ROLE_KASIR:
        return error_response("Admin hanya dapat mengedit akun Kasir", 403)

    data = request.get_json() or {}
    if "name" in data:
        user.name = data["name"].strip()
    if "password" in data and data["password"]:
        user.password_hash = hash_password(data["password"])
    if "pin" in data and data["pin"]:
        user.pin_hash = hash_password(str(data["pin"]))
    if "is_active" in data:
        user.is_active = bool(data["is_active"])
    if "outlet_id" in data:
        from app.common.models import Outlet

        outlet = Outlet.query_active().filter_by(
            id=data["outlet_id"],
            is_active=True,
        ).first()
        if not outlet:
            return error_response("Outlet tidak ditemukan atau tidak aktif", 404)
        user.outlet_id = outlet.id

    db.session.commit()
    return api_response({
        "id": user.id,
        "username": user.username,
        "name": user.name,
        "outlet_id": user.outlet_id,
    }, "User berhasil diperbarui")


@users_bp.route("/users/<user_id>", methods=["DELETE"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def delete_user(user_id):
    claims = get_jwt()
    current_role = claims.get("role")

    user = User.query.execution_options(include_all_outlets=True).filter_by(
        id=user_id
    ).first()
    if not user or user.deleted_at is not None:
        return error_response("User tidak ditemukan", 404)

    if current_role == ROLE_ADMIN and user.role != ROLE_KASIR:
        return error_response("Admin hanya dapat menghapus akun Kasir", 403)

    user.soft_delete()
    db.session.commit()
    return api_response(None, "User berhasil dinonaktifkan")


@users_bp.route("/devices", methods=["GET"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def list_devices():
    devices = Device.query.all()
    result = [{
        "id": d.id,
        "user_id": d.user_id,
        "user_name": d.user.name if d.user else None,
        "device_id": d.device_id,
        "device_name": d.device_name,
        "is_revoked": d.is_revoked,
        "last_login_at": d.last_login_at.isoformat() if d.last_login_at else None
    } for d in devices]
    return api_response(result)


@users_bp.route("/devices/fcm-token", methods=["POST"])
@jwt_required()
@role_required(ROLE_KASIR, ROLE_ADMIN, ROLE_SUPER_ADMIN)
def register_fcm_token():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Token FCM wajib diisi", 400)

    token = data.get("token")
    if not isinstance(token, str) or not token.strip() or len(token.strip()) > 4096:
        return error_response("Token FCM tidak valid", 400)

    claims = get_jwt()
    device = Device.query.filter_by(
        user_id=get_jwt_identity(),
        device_id=claims.get("device_id"),
        is_revoked=False
    ).first()
    if not device or device.deleted_at is not None:
        return error_response("Perangkat tidak ditemukan atau sudah dicabut", 404)

    device.fcm_token = token.strip()
    db.session.commit()
    return api_response({"registered": True}, "Token FCM berhasil didaftarkan")


@users_bp.route("/devices/<device_id>", methods=["DELETE"])
@jwt_required()
@role_required(ROLE_ADMIN, ROLE_SUPER_ADMIN)
def revoke_device(device_id):
    """Revoke a registered device (e.g. lost phone)."""
    device = Device.query.filter((Device.id == device_id) | (Device.device_id == device_id)).first()
    if not device:
        return error_response("Perangkat tidak ditemukan", 404)

    device.is_revoked = True
    db.session.commit()
    return api_response(None, f"Perangkat {device.device_name or device.device_id} berhasil dicabut")


@users_bp.route("/audit-logs", methods=["GET"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def list_audit_logs():
    logs = AuditLog.query.order_by(AuditLog.created_at.desc()).limit(100).all()
    result = [{
        "id": l.id,
        "user_id": l.user_id,
        "action": l.action,
        "entity": l.entity,
        "entity_id": l.entity_id,
        "old_values": l.old_values,
        "new_values": l.new_values,
        "ip_address": l.ip_address,
        "created_at": l.created_at.isoformat() if l.created_at else None
    } for l in logs]
    return api_response(result)


@users_bp.route("/roles", methods=["GET"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def list_roles():
    roles = Role.query_active().order_by(Role.name).all()
    if not roles:
        return api_response([
            {"name": ROLE_KASIR, "is_builtin": True},
            {"name": ROLE_ADMIN, "is_builtin": True},
            {"name": ROLE_SUPER_ADMIN, "is_builtin": True},
        ])
    return api_response([{
        "id": role.id,
        "name": role.name,
        "is_builtin": role.is_builtin,
    } for role in roles])


@users_bp.route("/roles", methods=["POST"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def create_role():
    data = request.get_json(silent=True) or {}
    name = str(data.get("name", "")).strip()
    if not name or len(name) > 50:
        return error_response("Nama role wajib diisi dan maksimal 50 karakter", 400)
    if Role.query_active().filter(db.func.lower(Role.name) == name.lower()).first():
        return error_response("Role sudah tersedia", 409)
    role = Role(name=name, is_builtin=False)
    db.session.add(role)
    db.session.commit()
    return api_response({"id": role.id, "name": role.name}, "Role berhasil dibuat", 201)


@users_bp.route("/permissions", methods=["GET"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def list_permissions():
    permissions = Permission.query_active().order_by(Permission.page, Permission.action).all()
    return api_response([{
        "id": permission.id,
        "page": permission.page,
        "action": permission.action,
        "code": permission.code,
    } for permission in permissions])


@users_bp.route("/users/<user_id>/permissions", methods=["PUT"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def set_user_permissions(user_id):
    user = User.query_active().filter_by(id=user_id).first()
    if not user:
        return error_response("Akun tidak ditemukan", 404)
    data = request.get_json(silent=True) or {}
    permission_ids = data.get("permission_ids", [])
    if not isinstance(permission_ids, list):
        return error_response("permission_ids harus berupa daftar", 400)
    permissions = Permission.query_active().filter(Permission.id.in_(permission_ids)).all()
    if len(permissions) != len(set(permission_ids)):
        return error_response("Ada hak akses yang tidak valid", 400)
    for relation in UserPermission.query.filter_by(user_id=user.id).all():
        relation.soft_delete()
    for permission in permissions:
        db.session.add(UserPermission(user_id=user.id, permission_id=permission.id))
    db.session.commit()
    return api_response({"permission_ids": [permission.id for permission in permissions]}, "Hak akses diperbarui")

