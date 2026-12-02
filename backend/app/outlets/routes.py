from flask import Blueprint, request
from flask_jwt_extended import jwt_required

from app.common.auth import ROLE_SUPER_ADMIN, role_required
from app.common.models import Outlet
from app.common.response import api_response, error_response
from app.extensions import db

outlets_bp = Blueprint("outlets", __name__, url_prefix="/api/v1/outlets")


@outlets_bp.route("", methods=["GET"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def list_outlets():
    outlets = Outlet.query_active().order_by(
        Outlet.is_default.desc(),
        Outlet.name.asc(),
    ).all()
    return api_response([_serialize_outlet(outlet) for outlet in outlets])


@outlets_bp.route("", methods=["POST"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def create_outlet():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Data outlet tidak valid", 400)
    name = data.get("name")
    if not isinstance(name, str) or not name.strip() or len(name.strip()) > 120:
        return error_response("Nama outlet wajib diisi (maksimal 120 karakter)", 400)
    if Outlet.query_active().filter(
        db.func.lower(Outlet.name) == name.strip().lower()
    ).first():
        return error_response("Nama outlet sudah digunakan", 409)

    outlet = Outlet(name=name.strip(), is_active=True, is_default=False)
    db.session.add(outlet)
    db.session.commit()
    return api_response(_serialize_outlet(outlet), "Outlet berhasil dibuat", 201)


@outlets_bp.route("/<outlet_id>", methods=["PATCH"])
@jwt_required()
@role_required(ROLE_SUPER_ADMIN)
def update_outlet(outlet_id):
    outlet = Outlet.query_active().filter_by(id=outlet_id).first()
    if not outlet:
        return error_response("Outlet tidak ditemukan", 404)

    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        return error_response("Data outlet tidak valid", 400)
    if "name" in data:
        name = data["name"]
        if not isinstance(name, str) or not name.strip() or len(name.strip()) > 120:
            return error_response("Nama outlet tidak valid", 400)
        duplicate = Outlet.query_active().filter(
            db.func.lower(Outlet.name) == name.strip().lower(),
            Outlet.id != outlet.id,
        ).first()
        if duplicate:
            return error_response("Nama outlet sudah digunakan", 409)
        outlet.name = name.strip()
    if "is_active" in data:
        is_active = data["is_active"]
        if not isinstance(is_active, bool):
            return error_response("Status outlet tidak valid", 400)
        if outlet.is_default and not is_active:
            return error_response("Outlet utama tidak dapat dinonaktifkan", 400)
        if not is_active and Outlet.query_active().filter_by(
            is_active=True
        ).count() <= 1:
            return error_response("Minimal harus ada satu outlet aktif", 400)
        outlet.is_active = is_active

    db.session.commit()
    return api_response(_serialize_outlet(outlet), "Outlet berhasil diperbarui")


def _serialize_outlet(outlet):
    return {
        "id": outlet.id,
        "name": outlet.name,
        "is_active": outlet.is_active,
        "is_default": outlet.is_default,
    }
