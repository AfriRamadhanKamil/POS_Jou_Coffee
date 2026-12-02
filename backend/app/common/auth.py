from functools import wraps
from flask import g, jsonify, request
from flask_jwt_extended import get_jwt, get_jwt_identity, verify_jwt_in_request
from werkzeug.security import generate_password_hash, check_password_hash

try:
    from argon2 import PasswordHasher
    from argon2.exceptions import VerifyMismatchError
    _hasher = PasswordHasher()
    def hash_password(password: str) -> str:
        return _hasher.hash(password)
    def verify_password(hashed: str, password: str) -> bool:
        try:
            return _hasher.verify(hashed, password)
        except VerifyMismatchError:
            return False
        except Exception:
            # Fallback to werkzeug in case it was hashed with werkzeug
            return check_password_hash(hashed, password)
except ImportError:
    def hash_password(password: str) -> str:
        return generate_password_hash(password)
    def verify_password(hashed: str, password: str) -> bool:
        return check_password_hash(hashed, password)


# Roles definition
ROLE_KASIR = "kasir"
ROLE_ADMIN = "admin"
ROLE_SUPER_ADMIN = "super_admin"
ALL_ROLES = [ROLE_KASIR, ROLE_ADMIN, ROLE_SUPER_ADMIN]


def default_permissions_for_role(role):
    if role == ROLE_SUPER_ADMIN:
        return {"*"}
    if role == ROLE_ADMIN:
        return {
            "pos.view", "pos.approve", "orders.view", "orders.edit", "orders.delete",
            "reports.view", "expenses.view", "expenses.manage",
            "cash.view", "cash.manage", "management.view",
            "menu.manage", "inventory.manage", "channel.manage", "table.manage",
        }
    return {
        "pos.view", "pos.approve", "orders.view", "reports.view",
        "expenses.view", "cash.view",
    }


def role_required(*allowed_roles):
    """Decorator to enforce role-based access control (RBAC)."""
    def wrapper(fn):
        @wraps(fn)
        def decorator(*args, **kwargs):
            verify_jwt_in_request()
            claims = get_jwt()
            user_role = claims.get("role")
            if user_role not in allowed_roles:
                return jsonify({
                    "success": False,
                    "message": f"Forbidden: requires role '{', '.join(allowed_roles)}'",
                    "data": None
                }), 403
            outlet_error = _bind_request_outlet(claims)
            if outlet_error:
                return outlet_error
            return fn(*args, **kwargs)
        return decorator
    return wrapper


def _bind_request_outlet(claims):
    from app.auth.models import User
    from app.common.models import DEFAULT_OUTLET_ID, Outlet
    from app.common.response import error_response
    from app.extensions import db

    user = db.session.get(User, get_jwt_identity())
    if not user or user.deleted_at is not None or not user.is_active:
        return error_response("Akun tidak aktif atau tidak ditemukan", 401)

    requested_outlet_id = request.headers.get("X-Outlet-ID")
    if user.role == ROLE_SUPER_ADMIN:
        outlet_id = (
            requested_outlet_id
            or claims.get("outlet_id")
            or user.outlet_id
            or DEFAULT_OUTLET_ID
        )
    else:
        outlet_id = user.outlet_id
        if requested_outlet_id and requested_outlet_id != outlet_id:
            return error_response("Akun tidak memiliki akses ke outlet tersebut", 403)

    outlet = Outlet.query_active().filter_by(
        id=outlet_id,
        is_active=True,
    ).first()
    if not outlet:
        return error_response("Outlet tidak ditemukan atau tidak aktif", 403)

    g.outlet_id = outlet.id
    g.outlet_name = outlet.name
    return None

